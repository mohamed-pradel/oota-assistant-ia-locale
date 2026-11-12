# -*- coding: utf-8 -*-
"""Surveillance de la machine et gestion des modèles chargés dans Ollama.

Règle d'or : un seul gros modèle chargé à la fois. Avant chaque appel, oOTA décharge
les autres modèles (keep_alive 0), mesure la RAM, la VRAM et le processeur.
Bibliothèque standard uniquement.
"""
import ctypes, json, os, subprocess, time, urllib.request, urllib.error

OLLAMA = "http://127.0.0.1:11434"
PETITS = ("nomic-embed-text",)          # modèles minuscules qu'on laisse tranquilles
SANS_FENETRE = 0x08000000              # CREATE_NO_WINDOW

_cache_tags = {"t": 0, "modeles": {}}
_cache_caps = {}


# ---------------------------------------------------------------- Ollama
def requete(chemin, corps=None, delai=60):
    data = None if corps is None else json.dumps(corps).encode("utf-8")
    req = urllib.request.Request(OLLAMA + chemin, data=data, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=delai) as r:
        return json.loads(r.read().decode("utf-8") or "{}")


def ollama_ok():
    try:
        requete("/api/version", delai=5)
        return True
    except Exception:
        return False


def installes(rafraichir=False):
    """{nom: taille en octets} des modèles installés."""
    if rafraichir or time.time() - _cache_tags["t"] > 60:
        try:
            _cache_tags["modeles"] = {m["name"]: m.get("size", 0) for m in requete("/api/tags").get("models", [])}
            _cache_tags["t"] = time.time()
        except Exception:
            pass
    return _cache_tags["modeles"]


def est_installe(modele):
    m = installes()
    return modele in m or (modele + ":latest") in m


def taille(modele):
    m = installes()
    return m.get(modele) or m.get(modele + ":latest") or 0


def capacites(modele):
    """Liste des capacités (« thinking », « tools »…) annoncées par Ollama pour ce modèle."""
    if modele not in _cache_caps:
        try:
            _cache_caps[modele] = requete("/api/show", {"model": modele}).get("capabilities", []) or []
        except Exception:
            _cache_caps[modele] = []
    return _cache_caps[modele]


def charges():
    """Modèles actuellement chargés : [{nom, taille, vram, pct_gpu}]."""
    try:
        res = []
        for m in requete("/api/ps", delai=10).get("models", []):
            t, v = m.get("size", 0) or 0, m.get("size_vram", 0) or 0
            disque = taille(m.get("name") or "")
            pct = round(100 * v / t) if t else 0
            # Ollama 0.40.15 annonce parfois une taille absurde (gemma4:12b : 0,8 Go « 100 % GPU » pour 7,5 Go) :
            # la taille retenue est le maximum avec celle du disque, et le placement devient « inconnu »
            if disque and t < 0.6 * disque:
                pct = None
            res.append({"nom": m.get("name"), "taille_go": round(max(t, disque) / 1e9, 1), "vram_go": round(v / 1e9, 1),
                        "pct_gpu": pct, "taille_annoncee_go": round(t / 1e9, 1)})
        return res
    except Exception:
        return []


def decharger(modele):
    try:
        requete("/api/generate", {"model": modele, "keep_alive": 0}, delai=60)
    except Exception:
        pass


def decharger_autres(garder=None):
    """Décharge tous les modèles sauf `garder` et les tout petits. Renvoie la liste déchargée."""
    partis = []
    for m in charges():
        n = m["nom"] or ""
        if n == garder or (garder and n == garder + ":latest") or n.startswith(PETITS):
            continue
        decharger(n)
        partis.append(n)
    if partis:   # attendre que la mémoire soit vraiment libérée
        for _ in range(20):
            if not [m for m in charges() if m["nom"] in partis]:
                break
            time.sleep(0.5)
    return partis


def decharger_tous():
    for m in charges():
        if not (m["nom"] or "").startswith(PETITS):
            decharger(m["nom"])


# ---------------------------------------------------------------- Machine
class _Memoire(ctypes.Structure):
    _fields_ = [("dwLength", ctypes.c_ulong), ("dwMemoryLoad", ctypes.c_ulong),
                ("ullTotalPhys", ctypes.c_ulonglong), ("ullAvailPhys", ctypes.c_ulonglong),
                ("ullTotalPageFile", ctypes.c_ulonglong), ("ullAvailPageFile", ctypes.c_ulonglong),
                ("ullTotalVirtual", ctypes.c_ulonglong), ("ullAvailVirtual", ctypes.c_ulonglong),
                ("ullAvailExtendedVirtual", ctypes.c_ulonglong)]


def ram():
    """(libre Go, total Go)"""
    m = _Memoire()
    m.dwLength = ctypes.sizeof(_Memoire)
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
    return round(m.ullAvailPhys / 2**30, 1), round(m.ullTotalPhys / 2**30, 1)


def vram():
    """(utilisée Go, totale Go) via nvidia-smi (lecture seule)."""
    try:
        s = subprocess.run(["nvidia-smi", "--query-gpu=memory.used,memory.total", "--format=csv,noheader,nounits"],
                           capture_output=True, text=True, timeout=15, creationflags=SANS_FENETRE).stdout
        u, t = [float(x) for x in s.strip().splitlines()[0].split(",")]
        return round(u / 1024, 1), round(t / 1024, 1)
    except Exception:
        return None, None


class _FT(ctypes.Structure):
    _fields_ = [("lo", ctypes.c_ulong), ("hi", ctypes.c_ulong)]


def _temps():
    i, k, u = _FT(), _FT(), _FT()
    ctypes.windll.kernel32.GetSystemTimes(ctypes.byref(i), ctypes.byref(k), ctypes.byref(u))
    f = lambda x: (x.hi << 32) | x.lo
    return f(i), f(k), f(u)


def cpu(echantillon=0.5):
    """Charge du processeur en % sur un court échantillon."""
    i1, k1, u1 = _temps()
    time.sleep(echantillon)
    i2, k2, u2 = _temps()
    total = (k2 - k1) + (u2 - u1)
    return round(100 * (1 - (i2 - i1) / total)) if total else 0


def mesures():
    libre, total = ram()
    vu, vt = vram()
    return {"ram_libre_go": libre, "ram_totale_go": total, "vram_utilisee_go": vu, "vram_totale_go": vt,
            "cpu_pct": cpu(0.3), "charges": charges()}


def processus_actif(nom_exe):
    try:
        s = subprocess.run(["tasklist", "/FI", "IMAGENAME eq " + nom_exe, "/NH"], capture_output=True, text=True,
                           timeout=15, creationflags=SANS_FENETRE).stdout
        return nom_exe.lower() in s.lower()
    except Exception:
        return False


def pid_vivant(pid):
    try:
        s = subprocess.run(["tasklist", "/FI", "PID eq %d" % int(pid), "/NH"], capture_output=True, text=True,
                           timeout=15, creationflags=SANS_FENETRE).stdout
        return str(int(pid)) in s
    except Exception:
        return False


class PCEveille:
    """Empêche la mise en veille tant que le bloc `with` dure (comme conseil.ps1)."""
    def __enter__(self):
        try:
            ctypes.windll.kernel32.SetThreadExecutionState(0x80000001)
        except Exception:
            pass
        return self

    def __exit__(self, *a):
        try:
            ctypes.windll.kernel32.SetThreadExecutionState(0x80000000)
        except Exception:
            pass


if __name__ == "__main__":
    import sys
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    print(json.dumps(mesures(), ensure_ascii=False, indent=1))
