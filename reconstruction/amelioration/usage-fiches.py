# -*- coding: utf-8 -*-
"""Usage des fiches de procédure (skills) d'oOTA, lu dans les sessions de Goose (idée n°44, 16/11/2026).

Pourquoi : une fiche inutile prend de la place dans la mémoire du 4B, et une fiche trompeuse fait rater des tâches
sans qu'on le voie (ex. 15/11 : la fiche sante-disque attirait la question « espace libre sur C: »).
Pour chaque fiche : combien de sessions l'ont lue (ou l'ont reçue d'oOTA), combien ont fini sans incident grave,
combien de fois Goose l'a appelée comme un OUTIL (erreur connue), et les fiches jamais servies.

Lecture seule de sessions.db. Usage :
    python usage-fiches.py              -> 14 derniers jours, sans le banc d'essai
    python usage-fiches.py --jours 30
    python usage-fiches.py --banc       -> compte aussi les sessions du banc d'essai
Rapport : amelioration\\rapports\\usage-fiches-AAAA-MM-JJ.md
"""
import argparse, collections, datetime, difflib, json, os, re, sqlite3, sys

ICI = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(os.environ["APPDATA"], "Block", "goose", "data", "sessions", "sessions.db")
FICHES = os.path.join(os.environ["USERPROFILE"], ".agents", "skills")
RE_FICHE = re.compile(r"skills[\\/]+([\w.-]+)[\\/]+SKILL\.md", re.I)
RE_ERREUR = re.compile(r"n'est pas reconnu|is not recognized|CommandNotFoundException|ParserError|ParameterBindingException|"
                       r"Impossible de trouver|Cannot find path|Accès refusé|Access is denied|REFUSÉ par oOTA", re.I)
RE_REFUS = re.compile(r"\bje ne peux pas\b|je n'ai pas (accès|la possibilité)|je ne suis pas en mesure|\bI can(not|'t)\b", re.I)


def textes(contenu, genre):
    for c in contenu:
        if c.get("type") == genre:
            yield c


def analyser(messages, fiches_connues):
    """Une session -> fiches lues / imposées / appelées comme outil + incidents graves."""
    lues, imposees, comme_outil = set(), set(), set()
    appels, erreurs, graves = 0, 0, []
    vus = collections.Counter()
    dernier_role, premier_user = None, True
    for role, cj, mj in messages:
        try:
            contenu = json.loads(cj)
            meta = json.loads(mj) if mj else {}
        except ValueError:
            continue
        if meta.get("userVisible") is False:
            continue
        for c in contenu:
            t = c.get("type")
            if t == "text" and c.get("text", "").strip():
                dernier_role = role
                if role == "user" and premier_user:
                    imposees.update(f for f in RE_FICHE.findall(c["text"]) if f in fiches_connues)
                    premier_user = False
                elif role == "assistant" and RE_REFUS.search(c["text"]):
                    graves.append("refus")
            elif t == "toolRequest":
                dernier_role = "outil"
                appels += 1
                tc = c.get("toolCall", {})
                if tc.get("status") != "success":
                    graves.append("appel mal formé")
                    continue
                v = tc.get("value", {})
                nom = v.get("name") or ""
                arg = v.get("arguments") or {}
                args = json.dumps(arg, ensure_ascii=False)
                lues.update(f for f in RE_FICHE.findall(args) if f in fiches_connues)
                if nom == "load_skill" and arg.get("name") in fiches_connues:   # la façon normale de Goose de lire une fiche
                    lues.add(arg["name"])
                # une fiche appelée comme un outil (même avec une faute : « listier-jeux-installes »). Les vrais outils ont un
                # préfixe d'extension (pc__localiser, documents__chercher_documents) : ceux-là ne comptent pas.
                elif "__" not in nom and nom not in ("shell", "load_skill"):
                    proche = difflib.get_close_matches(nom, fiches_connues, n=1, cutoff=0.85)
                    if proche:
                        comme_outil.add(proche[0])
                vus[nom + args] += 1
                if vus[nom + args] == 3:
                    graves.append("boucle")
            elif t == "toolResponse":
                tr = c.get("toolResult", {})
                val = tr.get("value") or {}
                txt = " ".join(x.get("text", "") for x in (val.get("content") or []) if isinstance(x, dict))
                if tr.get("status") != "success" or val.get("isError") or RE_ERREUR.search(txt[:600]):
                    erreurs += 1
                if re.match(r"^Tool '.*' is not available", txt) or (c.get("metadata") or {}).get("goose.unclaimed_tool"):
                    graves.append("outil inexistant")
    if dernier_role != "assistant" and appels:
        graves.append("pas de réponse finale")
    return dict(lues=lues, imposees=imposees, comme_outil=comme_outil, appels=appels, erreurs=erreurs, graves=graves)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--jours", type=int, default=14)
    ap.add_argument("--banc", action="store_true")
    a = ap.parse_args()
    fiches_connues = sorted(d for d in os.listdir(FICHES) if os.path.isfile(os.path.join(FICHES, d, "SKILL.md")))
    limite = (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=a.jours)).strftime("%Y-%m-%d %H:%M:%S")
    db = sqlite3.connect("file:" + BASE + "?mode=ro", uri=True)
    sessions = db.execute("select id, name, created_at from sessions where session_type='user' and created_at >= ? order by created_at",
                          (limite,)).fetchall()
    stats = {f: collections.Counter() for f in fiches_connues}
    exemples = collections.defaultdict(list)
    ensemble = collections.Counter()
    total = sans_fiche = 0
    for sid, nom, cree in sessions:
        if nom.startswith("banc_") and not a.banc:
            continue
        msgs = db.execute("select role, content_json, metadata_json from messages where session_id=? order by id", (sid,)).fetchall()
        if not msgs:
            continue
        total += 1
        r = analyser(msgs, fiches_connues)
        servies = r["lues"] | r["imposees"]
        if not servies and not r["comme_outil"]:
            sans_fiche += 1
        for f in servies | r["comme_outil"]:
            s = stats[f]
            s["sessions"] += 1
            s["lue"] += f in r["lues"]
            s["imposee"] += f in r["imposees"]
            s["imposee_pas_lue"] += (f in r["imposees"]) and (f not in r["lues"])
            s["comme_outil"] += f in r["comme_outil"]
            s["erreurs"] += r["erreurs"]
            s["appels"] += r["appels"]
            if r["graves"]:
                s["ratees"] += 1
                if len(exemples[f]) < 3:
                    exemples[f].append("%s (%s) : %s" % (nom, cree[:16], ", ".join(sorted(set(r["graves"])))))
        if len(servies) > 1:
            ensemble[tuple(sorted(servies))] += 1

    # ---- rapport
    j = datetime.date.today().isoformat()
    L = ["# Usage des fiches — %s" % datetime.datetime.now().strftime("%d/%m/%Y %H:%M"), "",
         "Période : %d derniers jours · sessions Goose : %d (dont %d sans aucune fiche)%s" %
         (a.jours, total, sans_fiche, " · banc compris" if a.banc else " · banc d'essai exclu"), "",
         "« ratée » = la session a eu un incident grave (outil inexistant, boucle, refus, pas de réponse finale, appel mal formé).",
         "« imposée pas lue » = oOTA a demandé de lire la fiche, Goose ne l'a pas lue.", "",
         "| Fiche | Sessions | Lue | Imposée | Imposée pas lue | Appelée comme outil | Ratées | Erreurs / session |",
         "|---|---|---|---|---|---|---|---|"]
    for f in sorted(fiches_connues, key=lambda f: -stats[f]["sessions"]):
        s = stats[f]
        if not s["sessions"]:
            continue
        L.append("| %s | %d | %d | %d | %d | %d | %d (%d %%) | %.1f |" % (
            f, s["sessions"], s["lue"], s["imposee"], s["imposee_pas_lue"], s["comme_outil"], s["ratees"],
            round(100 * s["ratees"] / s["sessions"]), s["erreurs"] / s["sessions"]))
    jamais = [f for f in fiches_connues if not stats[f]["sessions"]]
    L += ["", "## Pistes", ""]
    pistes = 0
    for f in fiches_connues:
        s = stats[f]
        if s["sessions"] >= 2 and s["ratees"] / s["sessions"] >= 0.5:
            pistes += 1
            L.append("- **%s** : %d sessions sur %d ratées. À relire (consigne trompeuse ou trop longue ?). Exemples : %s" %
                     (f, s["ratees"], s["sessions"], " ; ".join(exemples[f])))
        if s["comme_outil"]:
            pistes += 1
            L.append("- **%s** appelée comme un outil %d fois : son nom ressemble à un outil ; rappeler « Get-Content … SKILL.md » dans sa description ou dans .goosehints." % (f, s["comme_outil"]))
        if s["imposee_pas_lue"] >= 2:
            pistes += 1
            L.append("- **%s** imposée par oOTA mais pas lue %d fois : Goose répond sans la lire." % (f, s["imposee_pas_lue"]))
    if jamais:
        pistes += 1
        L.append("- Jamais servies en %d jours (%d) : %s. Inutiles, ou mal décrites pour être choisies ? Ne pas supprimer sans regarder : certaines servent rarement (téléphone, installation)." %
                 (a.jours, len(jamais), ", ".join(jamais)))
    for paire, n in ensemble.most_common(5):
        if n >= 2:
            pistes += 1
            L.append("- Lues ensemble %d fois : %s (à fusionner, ou à séparer plus nettement ?)" % (n, " + ".join(paire)))
    if not pistes:
        L.append("- Rien à signaler.")
    L += ["", "---", "Calculé par `amelioration\\usage-fiches.py` (lecture seule de sessions.db)."]
    os.makedirs(os.path.join(ICI, "rapports"), exist_ok=True)
    rapport = os.path.join(ICI, "rapports", "usage-fiches-%s.md" % j)
    with open(rapport, "w", encoding="utf-8") as fh:
        fh.write("\n".join(L) + "\n")
    sys.stdout.reconfigure(encoding="utf-8")
    print("\n".join(L))
    print("\nRapport : " + rapport)


if __name__ == "__main__":
    main()
