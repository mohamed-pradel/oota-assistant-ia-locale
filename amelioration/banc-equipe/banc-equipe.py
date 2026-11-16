# -*- coding: utf-8 -*-
"""Banc « grosses tâches » d'oOTA (16/11/2026). Mesures objectives, sans juge IA : tests cachés pour le code (taches.py),
grille de points pour le texte, temps.

1er banc (16/11, 12 h – 14 h 36) : l'ÉQUIPE d'IA contre un expert seul -> l'équipe faisait moins bien sur le code et à peine
mieux sur un conseil, en 4 à 8 fois plus de temps : elle a été RETIRÉE (rapport banc-equipe-20261116_1436.md).
2e banc : « seule » (un expert, OOTA_SANS_RELECTURE=1) contre « relu » (expert + DEUXIÈME AVIS d'un autre modèle, ce qui
remplace l'équipe). Le code n'a pas de deuxième avis : il est mesuré en « seule », avec la remise en forme du code.

Usage : python -E -P banc-equipe.py                    (toutes les tâches ; ~1 h 15)
        python -E -P banc-equipe.py --taches pc --qui relu
Rapport : amelioration\\rapports\\banc-equipe-AAAAMMJJ_HHMM.md (+ .json)
"""
import argparse, json, os, re, subprocess, sys, tempfile, time

ICI = os.path.dirname(os.path.abspath(__file__))
AMELIO = os.path.dirname(ICI)
PROJET = os.path.dirname(AMELIO)
sys.path.insert(0, ICI)
import taches as T   # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")
PY = sys.executable

EXECUTEUR = r'''
import importlib.util, io, contextlib, json, sys, traceback
res = {"charge": False, "tests": {}}
try:
    spec = importlib.util.spec_from_file_location("sol", sys.argv[1]); sol = importlib.util.module_from_spec(spec)
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        try: spec.loader.exec_module(sol)
        except SystemExit: pass          # un unittest.main() sans « if __name__ » ne doit pas tout arrêter
    res["charge"] = True
except BaseException as e:
    res["erreur"] = "%s : %s" % (type(e).__name__, e)
if res["charge"]:
    g = {"sol": sol}; exec(open(sys.argv[2], encoding="utf-8").read(), g)
    for nom in sorted(k for k in g if k.startswith("t_")):
        try:
            with contextlib.redirect_stdout(io.StringIO()): g[nom]()
            res["tests"][nom] = "ok"
        except BaseException as e:
            res["tests"][nom] = "%s : %s" % (type(e).__name__, str(e)[:160])
print(json.dumps(res, ensure_ascii=False))
'''


def tester_code(code, tache_id):
    """Exécute le code rendu contre les tests cachés. Renvoie (réussis, total, détails)."""
    total = len(re.findall(r"^def t_", T.TESTS_CACHES[tache_id], re.M))
    if not code.strip():
        return 0, total, {"(pas de code Python dans la réponse)": ""}
    d = tempfile.mkdtemp(prefix="banc_equipe_")
    sol, tests, exe = (os.path.join(d, n) for n in ("sol.py", "tests_caches.py", "executeur.py"))
    for f, t in ((sol, code), (tests, T.TESTS_CACHES[tache_id]), (exe, EXECUTEUR)):
        open(f, "w", encoding="utf-8").write(t)
    try:
        p = subprocess.run([PY, "-I", exe, sol, tests], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60, cwd=d, stdin=subprocess.DEVNULL)
        r = json.loads(p.stdout.strip().splitlines()[-1])
    except Exception as e:
        return 0, total, {"exécution": str(e)[:200]}
    if not r.get("charge"):
        return 0, total, {"chargement": r.get("erreur", "?")}
    ok = sum(1 for v in r["tests"].values() if v == "ok")
    return ok, total, {k: v for k, v in r["tests"].items() if v != "ok"}


def oota_seule(demande, relecture=False):
    """oOTA comme d'habitude pour une grosse question : un expert (« !expert »), avec ses tests et ses corrections ;
    relecture=True : avec le deuxième avis (sinon OOTA_SANS_RELECTURE=1 le coupe)."""
    conv = os.path.join(tempfile.mkdtemp(prefix="banc_equipe_conv_"), "conv.json")
    env = dict(os.environ, OOTA_CONVERSATION=conv, OOTA_SANS_WT="1", OOTA_SANS_TABLEAU="1")
    env.pop("OOTA_SANS_RELECTURE", None)
    if not relecture:
        env["OOTA_SANS_RELECTURE"] = "1"
    debut = time.time()
    p = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(PROJET, "assistant.ps1"),
                        "-Question", "!expert " + demande], env=env, capture_output=True, text=True, encoding="utf-8", errors="replace",
                       timeout=3600, stdin=subprocess.DEVNULL)
    duree = round(time.time() - debut)
    finale = ""
    try:
        for m in reversed(json.load(open(conv, encoding="utf-8-sig")).get("messages", [])):
            if m.get("role") == "assistant":
                finale = m.get("content", "")
                break
    except Exception:
        pass
    sortie = re.sub(r"\x1b\[[0-9;]*m", "", p.stdout or "")
    modele = (re.search(r"Expert unique : [^(\n]*\(([^)]+)\)", sortie) or [None, "?"])[1].strip()
    relu = "corrigé" if "le relecteur signale" in sortie else "rien à corriger" if "deuxième avis : rien" in sortie else "aucune"
    return {"duree_s": duree, "finale": finale or sortie[-4000:], "sortie": sortie, "modele": modele, "relecture": relu}


def evaluer(t, res, qui):
    e = {"qui": qui, "tache": t["id"], "duree_s": res["duree_s"], "erreur": res.get("erreur", ""),
         "modele": res.get("modele", ""), "relecture": res.get("relecture", "")}
    if t["genre"] == "code":
        code_livre = T.extraire_code(res["finale"])
        e["code_dans_la_reponse"] = bool(code_livre.strip())
        e["reussis"], e["total"], e["echecs"] = tester_code(code_livre, t["id"])
        e["remis_en_forme"] = "remis le code en forme" in res.get("sortie", "")
    else:
        e["points"] = T.noter_texte(res["finale"], t["id"])
        e["total"] = len(T.GRILLES[t["id"]])
        e["reussis"] = len(e["points"])
        e["manque"] = [n for n, _ in T.GRILLES[t["id"]] if n not in e["points"]]
        e["vouvoie"] = bool(re.search(r"(?i)\b(vous|votre|vos)\b", re.sub(r"«[^»]*»|\"[^\"]*\"", "", res["finale"])))
    e["longueur"] = len(res["finale"])
    e["finale"] = res["finale"]
    return e


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--taches", default="")
    ap.add_argument("--qui", default="seule,relu")
    a = ap.parse_args()
    choix = [x for x in a.taches.split(",") if x]
    resultats = []
    stamp = time.strftime("%Y%m%d_%H%M")
    for t in T.TACHES:
        if choix and t["id"] not in choix:
            continue
        for qui in a.qui.split(","):
            if qui == "relu" and t["genre"] == "code":
                continue      # pas de deuxième avis pour le code (il a ses tests)
            print("[%s] %s : %s…" % (time.strftime("%H:%M"), t["id"], "expert seul" if qui == "seule" else "expert + deuxième avis"), flush=True)
            res = oota_seule(t["demande"], relecture=(qui == "relu"))
            e = evaluer(t, res, qui)
            resultats.append(e)
            print("    -> %s/%s en %s s (%s%s)%s" % (e["reussis"], e["total"], e["duree_s"], e["modele"],
                  (", relecture : " + e["relecture"]) if qui == "relu" else "", (" (%s)" % e["erreur"]) if e["erreur"] else ""), flush=True)
            # écrit au fur et à mesure (un long banc peut être coupé)
            json.dump(resultats, open(os.path.join(AMELIO, "rapports", "banc-equipe-%s.json" % stamp), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    rapport(resultats)


def rapport(res):
    nom = {"seule": "expert seul", "relu": "expert + deuxième avis"}
    L = ["# Banc « grosses tâches » : expert seul contre expert + deuxième avis — %s" % time.strftime("%d/%m/%Y %H:%M"), "",
         "| Tâche | Qui | Score | Temps | Remarques |", "|---|---|---|---|---|"]
    for e in res:
        rq = [e.get("modele", "")]
        if e["qui"] == "relu":
            rq.append("relecture : " + e.get("relecture", "?"))
        if e.get("erreur"):
            rq.append("ERREUR : " + e["erreur"])
        if "code_dans_la_reponse" in e and not e["code_dans_la_reponse"]:
            rq.append("pas de code dans la réponse finale")
        if e.get("remis_en_forme"):
            rq.append("code remis en forme par oOTA")
        if e.get("echecs"):
            rq.append("ratés : " + " ; ".join("%s %s" % (k, v) for k, v in list(e["echecs"].items())[:4]))
        if e.get("manque"):
            rq.append("manque : " + ", ".join(e["manque"]))
        if e.get("vouvoie"):
            rq.append("vouvoie")
        L.append("| %s | %s | **%s/%s** | %d min %02d s | %s |" % (e["tache"], nom.get(e["qui"], e["qui"]), e["reussis"], e["total"],
                                                                 e["duree_s"] // 60, e["duree_s"] % 60, " ; ".join(r for r in rq if r).replace("|", "/")))
    L += ["", "## Réponses finales", ""]
    for e in res:
        L += ["### %s — %s" % (e["tache"], nom.get(e["qui"], e["qui"])), "", e["finale"][:6000], ""]
    f = os.path.join(AMELIO, "rapports", "banc-equipe-%s.md" % time.strftime("%Y%m%d_%H%M"))
    open(f, "w", encoding="utf-8").write("\n".join(L))
    print("Rapport : " + f)


if __name__ == "__main__":
    main()
