# -*- coding: utf-8 -*-
"""Interface de pilotage d'oOTA : http://127.0.0.1:8765 (jamais accessible depuis le réseau).

  python -I interface.py            démarre le serveur (demarrer.ps1 le fait pour toi)
Bibliothèque standard uniquement. Une seule page (interface.html), aucune ressource Internet.
"""
import json, os, shutil, subprocess, sys, threading, time, uuid
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, parse_qs

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
import ressources as R
import memoire as M
import oota_equipe as E

ADRESSE, PORT = "127.0.0.1", 8765
HOTES = {"127.0.0.1:%d" % PORT, "localhost:%d" % PORT}
ASSISTANT = os.path.join(os.path.dirname(ICI), "assistant.ps1")
PS = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "System32", "WindowsPowerShell", "v1.0", "powershell.exe")
TRAVAUX = {}          # discussions en cours : id -> {sortie, fini, debut}
VERROU = threading.Lock()


def lancer_discussion(message):
    """Même aiguillage que le terminal : la demande passe par assistant.ps1 -Question."""
    ident = uuid.uuid4().hex[:10]
    TRAVAUX[ident] = {"sortie": "", "fini": False, "debut": time.time(), "message": message}
    env = dict(os.environ, OOTA_QUESTION=message, PYTHONIOENCODING="utf-8")
    cmd = [PS, "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command",
           "[Console]::OutputEncoding=[Text.Encoding]::UTF8; & '%s' -Question $env:OOTA_QUESTION" % ASSISTANT.replace("'", "''")]

    def travail():
        try:
            p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, cwd=os.environ.get("USERPROFILE"),
                                 creationflags=R.SANS_FENETRE)
            for ligne in iter(p.stdout.readline, b""):
                TRAVAUX[ident]["sortie"] += ligne.decode("utf-8", "replace")
            p.wait()
        except Exception as e:
            TRAVAUX[ident]["sortie"] += "\n(erreur : %s)" % e
        TRAVAUX[ident]["fini"] = True

    threading.Thread(target=travail, daemon=True).start()
    return ident


def lancer_mission_fond(demande, leger, sans_goose):
    args = [sys.executable, "-I", os.path.join(ICI, "oota_equipe.py"), "--mission", demande, "--muet"]
    if leger:
        args.append("--leger")
    if sans_goose:
        args.append("--sans-goose")
    subprocess.Popen(args, cwd=ICI, creationflags=R.SANS_FENETRE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class Gestion(BaseHTTPRequestHandler):
    server_version = "oOTA"

    def log_message(self, *a):
        pass

    def envoyer(self, code, obj=None, type_="application/json; charset=utf-8", brut=None):
        corps = brut if brut is not None else json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", type_)
        self.send_header("Content-Length", str(len(corps)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(corps)

    def hote_ok(self):
        # protège contre les sites web qui essaieraient de parler à l'interface (DNS rebinding)
        return self.headers.get("Host", "") in HOTES

    def corps(self):
        n = int(self.headers.get("Content-Length") or 0)
        if n > 2_000_000:
            raise ValueError("requête trop grosse")
        return json.loads(self.rfile.read(n).decode("utf-8") or "{}") if n else {}

    # ------------------------------------------------------------------ GET
    def do_GET(self):
        if not self.hote_ok():
            return self.envoyer(403, {"erreur": "accès refusé"})
        u = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        try:
            if u.path in ("/", "/index.html"):
                with open(os.path.join(ICI, "interface.html"), "rb") as f:
                    return self.envoyer(200, brut=f.read(), type_="text/html; charset=utf-8")
            if u.path == "/api/etat":
                etat = E.lire_json(E.F_ETAT, {}) or {}
                en_cours = False
                if etat and not etat.get("termine") and etat.get("pid"):
                    en_cours = R.pid_vivant(etat["pid"])
                    if not en_cours:
                        etat["erreur"] = etat.get("erreur") or "mission interrompue (le programme s'est arrêté)"
                return self.envoyer(200, {"mission": etat, "en_cours": en_cours, "machine": R.mesures(),
                                          "ollama": R.ollama_ok(), "installes": sorted(R.installes())})
            if u.path == "/api/missions":
                return self.envoyer(200, [{k: m.get(k) for k in ("id", "date", "demande", "etat", "duree_s", "profil")} for m in M.lister("missions", 100)])
            if u.path == "/api/mission":
                return self.envoyer(200, M.mission_complete(int(q.get("id", 0))) or {})
            if u.path == "/api/memoire":
                if q.get("q"):
                    return self.envoyer(200, M.chercher(q["q"], n=20, seuil=0.3))
                return self.envoyer(200, M.lister(q.get("table", "souvenirs"), 300))
            if u.path == "/api/roles":
                with open(E.F_ROLES, encoding="utf-8-sig") as f:
                    return self.envoyer(200, {"texte": f.read()})
            if u.path == "/api/discussion":
                t = TRAVAUX.get(q.get("id", ""))
                return self.envoyer(200, t or {"fini": True, "sortie": "(discussion inconnue)"})
            return self.envoyer(404, {"erreur": "introuvable"})
        except Exception as e:
            return self.envoyer(500, {"erreur": "%s : %s" % (type(e).__name__, e)})

    # ------------------------------------------------------------------ POST
    def do_POST(self):
        # en-tête obligatoire : un autre site ne peut pas l'envoyer sans autorisation (CORS)
        if not self.hote_ok() or self.headers.get("X-OOTA") != "1":
            return self.envoyer(403, {"erreur": "accès refusé"})
        u = urlparse(self.path)
        try:
            d = self.corps()
            if u.path == "/api/discussion":
                msg = (d.get("message") or "").strip()
                if not msg:
                    return self.envoyer(400, {"erreur": "message vide"})
                if d.get("modele"):
                    msg = "!modele %s %s" % (d["modele"], msg)
                return self.envoyer(200, {"id": lancer_discussion(msg)})
            if u.path == "/api/mission":
                dem = (d.get("demande") or "").strip()
                if not dem:
                    return self.envoyer(400, {"erreur": "demande vide"})
                etat = E.lire_json(E.F_ETAT, {}) or {}
                if etat and not etat.get("termine") and etat.get("pid") and R.pid_vivant(etat["pid"]):
                    return self.envoyer(409, {"erreur": "une mission est déjà en cours"})
                lancer_mission_fond(dem, bool(d.get("leger")), bool(d.get("sans_goose")))
                return self.envoyer(200, {"ok": True})
            if u.path == "/api/memoire":
                a, table = d.get("action"), d.get("table", "souvenirs")
                if a == "ajouter":
                    if table == "projets":
                        return self.envoyer(200, {"id": M.ajouter_projet(d.get("nom", ""), d.get("texte", ""))})
                    t = M.trier_souvenir(d.get("texte", ""), "interface")   # idée n°7 : tri avant d'enregistrer
                    return self.envoyer(200, {"id": t["id"], "action": t["action"], "texte": t["texte"]})
                if a == "modifier":
                    return self.envoyer(200, {"n": M.modifier(table, d["id"], d.get("champs") or {})})
                if a == "supprimer":
                    return self.envoyer(200, {"n": M.supprimer(table, d["id"])})
                return self.envoyer(400, {"erreur": "action inconnue"})
            if u.path == "/api/roles":
                texte = d.get("texte", "")
                conf = json.loads(texte)
                for p in ("complet", "leger"):
                    for r in ("cerveau", "raisonnement", "technique", "critique", "secours"):   # rôle « documents » retiré le 11/11/2026
                        if not (conf.get(p, {}).get(r, {}).get("modele")):
                            return self.envoyer(400, {"erreur": "rôle « %s » du profil « %s » sans modèle" % (r, p)})
                with VERROU:
                    shutil.copyfile(E.F_ROLES, E.F_ROLES + ".bak")      # copie de l'ancienne version
                    with open(E.F_ROLES, "w", encoding="utf-8") as f:
                        f.write(texte)
                return self.envoyer(200, {"ok": True})
            if u.path == "/api/arreter":
                self.envoyer(200, {"ok": True})
                threading.Thread(target=self.server.shutdown, daemon=True).start()
                return
            return self.envoyer(404, {"erreur": "introuvable"})
        except (ValueError, KeyError) as e:
            return self.envoyer(400, {"erreur": str(e)})
        except Exception as e:
            return self.envoyer(500, {"erreur": "%s : %s" % (type(e).__name__, e)})


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    serveur = ThreadingHTTPServer((ADRESSE, PORT), Gestion)
    print("Interface d'oOTA : http://%s:%d  (Ctrl+C pour arrêter)" % (ADRESSE, PORT), flush=True)
    try:
        serveur.serve_forever()
    except KeyboardInterrupt:
        pass
