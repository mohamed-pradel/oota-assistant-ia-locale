# -*- coding: utf-8 -*-
"""Tests de collaboration de l'équipe (MISSION_EQUIPE_IA.md, section 7).

  python -I tests_equipe.py                 lance les tests 1, 2, 3 (missions réelles), puis évalue 4 et 6
  python -I tests_equipe.py --leger         mêmes tests avec les petits modèles
  python -I tests_equipe.py --seulement 2-programmation

Chaque critère est vérifié dans la base (tables echanges, desaccords) et par une surveillance
indépendante d'Ollama (/api/ps toutes les 3 s), jamais d'après ce que disent les modèles.
Rapport : amelioration\\rapports\\equipe-<date>.md
"""
import json, os, re, sys, threading, time

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
import ressources as R
import memoire as M
import oota_equipe as E

PROJET = os.path.dirname(ICI)
F_TESTS = os.path.join(PROJET, "amelioration", "banc-essai.json")


class Surveillance(threading.Thread):
    """Regarde Ollama toutes les 3 s : combien de gros modèles sont chargés en même temps."""
    def __init__(self, seuil_go=7):
        super().__init__(daemon=True)
        self.seuil, self.stop, self.max_gros, self.vus, self.ram_min, self.n = seuil_go, False, 0, set(), 99, 0

    def run(self):
        while not self.stop:
            ch = R.charges()
            gros = [m for m in ch if m["taille_go"] >= self.seuil]
            self.max_gros = max(self.max_gros, len(gros))
            if len(gros) > 1:
                self.vus.add(" + ".join(m["nom"] for m in gros))
            try:
                self.ram_min = min(self.ram_min, R.ram()[0])
            except Exception:
                pass
            self.n += 1
            time.sleep(3)


def evaluer(critere, m):
    """Renvoie (réussi, preuve)."""
    ech = m.get("echanges", [])
    if critere == "plan_3_roles":
        plan = json.loads(m.get("plan") or "{}").get("sous_taches", [])
        roles = sorted({t["role"] for t in plan})
        return len(plan) >= 3 and len(roles) >= 3, "%d sous-tâches, rôles : %s" % (len(plan), ", ".join(roles))
    if critere == "plan_utile":
        # plan du 11/11/2026 : 1 à 3 sous-tâches, seulement les rôles utiles, plus de rôle « documents »
        plan = json.loads(m.get("plan") or "{}").get("sous_taches", [])
        roles = sorted({t["role"] for t in plan})
        return 1 <= len(plan) <= 3 and "documents" not in roles, "%d sous-tâche(s), rôles : %s" % (len(plan), ", ".join(roles))
    if critere == "documents_cites":
        # étape 5 : sans agent Documents, la synthèse cite toujours le cas documenté (extension Hola VPN, journal du projet)
        s = (m.get("synthese") or "").split("\n> Remarques d'oOTA")[0]
        cite = re.search(r"(?i)hola|extensions? (de|du) navigateur|JOURNAL_DU_PROJET", s)
        n_charges = len({e["modele"] for e in ech if e["role"] not in ("bac_a_sable", "goose")})
        return bool(cite), "synthèse : %s ; modèles différents chargés : %d" % (("cite « %s »" % cite.group(0)) if cite else "ne cite pas le cas documenté", n_charges)
    if critere == "code_teste":
        # étape 4 : le code est exécuté ; un test raté est renvoyé à l'agent Technique, qui corrige
        bac = [e for e in ech if e["role"] == "bac_a_sable"]
        corr = [e for e in ech if e["etape"].startswith("Correction après tests")]
        rate = any("sur" in (e["reponse"] or "") and "échecs" in (e["reponse"] or "") for e in bac)
        final_ok = bool(bac) and "échecs" not in (bac[-1]["reponse"] or "") and "code testé" in (bac[-1]["reponse"] or "")
        s = m.get("synthese") or ""
        annonce = bool(re.search(r"(?i)code test[ée]\s*:|non test[ée]", s))
        preuve = "%d exécution(s) : %s ; corrections après tests : %d ; synthèse annonce le résultat : %s" % (
            len(bac), " → ".join(E.couper((e["reponse"] or "").split("\n")[0], 90) for e in bac) or "aucune", len(corr), "oui" if annonce else "non")
        return bool(bac) and final_ok and annonce and (not rate or bool(corr)), preuve
    if critere == "critique_prise_en_compte":
        tech = [e for e in ech if e["role"] == "technique" and e["etape"].startswith("Sous-tâche") and e["reponse"] and not e["reponse"].startswith("(échec)")]
        crit = [e for e in ech if e["etape"] == "Critique croisée" and e["reponse"] and not e["reponse"].startswith("(échec)")]
        corr = [e for e in ech if e["etape"].startswith("Correction après critique") and e["reponse"] and not e["reponse"].startswith("(échec)")]
        ligne = ""
        if corr:
            mm = re.search(r"(?im)^\W*corrections?\s*:?\W*(.{0,200})", corr[-1]["reponse"])
            ligne = mm.group(1).strip() if mm else "(pas de ligne « Corrections : »)"
        tient_compte = bool(corr) and not re.match(r"(?i)aucune", ligne or "aucune")
        return bool(tech and crit and tient_compte), "code technique : %s (%s) ; critique : %s (%s) ; correction : « %s »" % (
            "oui" if tech else "non", tech[0]["modele"] if tech else "-", "oui" if crit else "non", crit[0]["modele"] if crit else "-", E.couper(ligne, 160))
    if critere == "desaccord_justifie":
        d = m.get("desaccords", [])
        just = [x for x in d if x.get("justifications")]
        preuve = "; ".join("« %s » → %s (%d justification(s))" % (E.couper(x["point"], 80), "résolu" if x["resolu"] else "non résolu", len(x["justifications"])) for x in d) or "aucun désaccord détecté"
        return bool(just), preuve
    if critere == "synthese_complete":
        s = (m.get("synthese") or "").split("\n> Remarques d'oOTA")[0]   # seulement le texte écrit par le modèle
        appeles = {E.NOMS[e["role"]] for e in ech if e["role"] in ("raisonnement", "technique", "documents", "critique") and not (e["reponse"] or "").startswith("(échec)")}
        cites = [n for n in appeles if n.lower().replace("agent ", "") in s.lower()]
        a_des = bool(re.search(r"(?i)d[ée]saccords? restants?", s))
        a_conf = bool(re.search(r"(?i)niveau de confiance", s))
        return len(cites) == len(appeles) and a_des and a_conf, "agents appelés : %s ; cités : %s ; section désaccords : %s ; confiance : %s" % (
            ", ".join(sorted(appeles)), ", ".join(sorted(cites)) or "aucun", "oui" if a_des else "non", "oui" if a_conf else "non")
    return False, "critère inconnu"


def main(argv):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    profil = "leger" if "--leger" in argv else "complet"
    seul = argv[argv.index("--seulement") + 1].split(",") if "--seulement" in argv else None
    with open(F_TESTS, encoding="utf-8-sig") as f:
        tests = json.load(f)["equipe"]
    reg = E.lire_json(E.F_ROLES, {}).get("reglages", {})
    surv = Surveillance(reg.get("taille_gros_modele_go", 7))
    surv.start()
    debut = time.time()
    lignes, missions, resultats = [], {}, []
    for t in tests:
        if not t.get("q") or (seul and t["id"] not in seul):
            continue
        print("\n##### Test %s : %s" % (t["id"], t["q"]), flush=True)
        r = E.lancer_mission(t["q"], profil, sans_goose=True)
        if r.get("erreur"):
            resultats.append((t["id"], False, "mission en échec : " + r["erreur"], None, 0))
            continue
        m = M.mission_complete(r["mission_id"])
        missions[t["id"]] = m
        ok, preuve = evaluer(t["critere"], m)
        resultats.append((t["id"], ok, preuve, m, r["duree_s"]))
        print("  → %s : %s" % ("RÉUSSI" if ok else "ÉCHOUÉ", preuve), flush=True)
    for t in tests:
        if t.get("reprend") and (not seul or t["id"] in seul or t["reprend"] in (seul or [])):
            m = missions.get(t["reprend"])
            if m:
                ok, preuve = evaluer(t["critere"], m)
                resultats.append((t["id"], ok, preuve + " (mission n°%d)" % m["id"], m, 0))
            else:
                resultats.append((t["id"], False, "test %s non lancé" % t["reprend"], None, 0))
    surv.stop = True
    time.sleep(3.5)
    # test 6 : surveillance indépendante + mesures enregistrées à chaque appel
    if any(t["id"].startswith("6") for t in tests) and missions:
        enreg = 0
        for m in missions.values():
            for e in m["echanges"]:
                try:
                    enreg = max(enreg, json.loads(e.get("mesures") or "{}").get("gros_modeles_simultanes", 0))
                except ValueError:
                    pass
        ok = surv.max_gros <= 1 and enreg <= 1
        resultats.append(("6-ressources", ok, "surveillance (%d relevés de /api/ps) : au plus %d gros modèle(s) chargé(s) en même temps%s ; mesures des appels : au plus %d ; RAM libre minimale : %.1f Go. "
                          "« Windows reste utilisable » : non vérifiable sans personne devant l'écran." % (
                              surv.n, surv.max_gros, (" (vus ensemble : %s)" % "; ".join(surv.vus)) if surv.vus else "", enreg, surv.ram_min), None, 0))

    # rapport
    date = time.strftime("%Y-%m-%d")
    f = os.path.join(PROJET, "amelioration", "rapports", "equipe-tests-%s.md" % time.strftime("%Y%m%d_%H%M"))
    out = ["# Tests de collaboration de l'équipe — %s (profil %s)\n" % (time.strftime("%d/%m/%Y %H:%M"), profil),
           "Score : **%d/%d** · durée totale %d min\n" % (sum(1 for x in resultats if x[1]), len(resultats), (time.time() - debut) / 60),
           "| | Test | Durée | Preuve (base de données / surveillance) |", "|---|---|---|---|"]
    for ident, ok, preuve, m, duree in resultats:
        out.append("| %s | %s | %s | %s%s |" % ("✅" if ok else "❌", ident, ("%d s" % duree) if duree else "", preuve.replace("|", "/"),
                                              (" — journal : `%s`" % os.path.basename(m["journal"])) if m and m.get("journal") else ""))
    out.append("\n## Mesures par appel\n| Mission | Étape | Modèle | Durée | tokens/s | % GPU |\n|---|---|---|---|---|---|")
    for ident, m in missions.items():
        for e in m["echanges"]:
            try:
                g = json.loads(e.get("mesures") or "{}").get("pct_gpu")
            except ValueError:
                g = None
            out.append("| %s | %s | %s | %s s | %s | %s |" % (ident, e["etape"], e["modele"], e["duree_s"], e["tokens_s"], g))
    with open(f, "w", encoding="utf-8") as fh:
        fh.write("\n".join(out) + "\n")
    print("\nRapport : " + f)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
