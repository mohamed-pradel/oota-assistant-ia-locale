# -*- coding: utf-8 -*-
"""Quelles tâches oOTA confie le plus souvent à Goose SANS outil sûr ? (idée n°2 / n°17, 17/11/2026)

Pourquoi : un outil sûr (outils.json) réussit en 10 à 40 s ; Goose qui improvise peut tourner 17 min et faire des dégâts
(17/11 : rangement de photos -> dossier d'origine supprimé). Les tâches fréquentes faites par Goose sont les prochains outils à écrire.

Lecture seule : sessions de Goose lancées par oOTA (sessions.db, noms « oota_… », sans le banc) + parcours.jsonl.
Une « tâche » = la demande de l'utilisateur, débarrassée de ce qu'oOTA ajoute (TÂCHE EN COURS, contexte, mémoire…) ;
plusieurs sessions pour la même demande (étapes, relances) comptent comme une tâche, avec leur nombre de sessions.

    python taches-goose.py              -> 30 derniers jours
    python taches-goose.py --jours 7
Rapport : amelioration\\rapports\\taches-goose-AAAA-MM-JJ.md
"""
import argparse, collections, datetime, json, os, re, sqlite3, sys

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)
BASE = os.path.join(os.environ.get("APPDATA", ""), "Block", "goose", "data", "sessions", "sessions.db")

# familles de tâches : (nom, motif dans la demande, outil qui la couvre déjà ou '')
FAMILLES = [
    ("site ou projet web local (lancer, relancer, état, réparer)", r"\bsite\b|oota-v2|symfony|serveur local|localhost", ""),
    ("installer un projet ou un logiciel", r"install|t[eé]l[eé]charg", "installer_logiciel / fiche installer-un-projet"),
    ("ranger, trier, nettoyer des fichiers", r"\brange|\btri[es]?\b|organis|nettoi|fichiers d.essai|doublon", "ranger_photos (photos seulement)"),
    ("supprimer des fichiers ou dossiers", r"supprim|efface", ""),
    ("réglage Windows (Wi-Fi, point d'accès, son…)", r"point d.acc|wi-?fi|bluetooth|luminosit|volume|r[eé]glage|param[eè]tre", "parametres_windows"),
    ("fermer un programme", r"\bferm|quitt", "fermer_programme"),
    ("ouvrir ou lancer un programme", r"\bouvr|\blance\b|d[eé]marr", "ouvrir_sur_pc"),
    ("jeu ou page faite par oOTA", r"\bjeu\b|serpent|page", ""),
    ("téléphone Android", r"t[eé]l[eé]phone|android|adb", ""),
    ("fichiers : chercher, compter, mesurer", r"cherch|trouv|combien|taille|plus gros", "chercher_sur_pc / mesurer_fichiers"),
]


def demande_propre(texte):
    """Message de départ d'une session Goose -> la demande de l'utilisateur seule."""
    t = texte
    m = re.search(r"Demande de l'utilisateur : (.*)", t, re.S)
    if m:
        t = m.group(1)
    t = re.sub(r"(?s)^CONTEXTE :.*?---\n", "", t)
    m = re.match(r"(?s)T[ÂA]CHE EN COURS, demand[ée]e par l'utilisateur [àa] [\d:]+ : (.*)", t)
    if m:
        t = m.group(1)
    t = re.split(r"\n\(|\s\((oOTA a|Message d'origine|l'utilisateur a r[ée]pondu|M[ée]moire)|\nR[ée]ponds UNIQUEMENT|\nO[ùu] on en est| Commandes d[ée]j[àa] lanc|Rep[ée]rage du projet", t)[0]
    return re.sub(r"\s+", " ", t).strip()


def famille(demande):
    for nom, motif, outil in FAMILLES:
        if re.search(motif, demande, re.I):
            return nom, outil
    return "autre", ""


def sessions_oota(jours, base=BASE):
    if not os.path.exists(base):
        return []
    depuis = (datetime.datetime.now() - datetime.timedelta(days=jours)).strftime("%Y-%m-%d")
    c = sqlite3.connect(f"file:{base}?mode=ro", uri=True)
    res = []
    for sid, cree in c.execute("select id, created_at from sessions where name like 'oota_%' and created_at >= ? order by created_at", (depuis,)):
        row = c.execute("select content_json from messages where session_id=? and role='user' order by id limit 1", (sid,)).fetchone()
        if not row:
            continue
        try:
            texte = " ".join(x.get("text", "") for x in json.loads(row[0]) if x.get("type") == "text")
        except ValueError:
            continue
        res.append((cree, demande_propre(texte)))
    return res


def regrouper(sessions):
    """[(date, demande)] -> {demande: {'sessions': n, 'premiere': date, 'famille': f, 'outil': o}}"""
    taches = collections.OrderedDict()
    for cree, d in sessions:
        if not d or d.startswith("/"):
            continue
        cle = d[:120].lower()
        if cle not in taches:
            f, o = famille(d)
            taches[cle] = {"demande": d[:200], "sessions": 0, "premiere": cree, "famille": f, "outil": o}
        taches[cle]["sessions"] += 1
    return list(taches.values())


def rapport(taches, jours):
    par_famille = collections.defaultdict(list)
    for t in taches:
        par_famille[t["famille"]].append(t)
    lignes = [f"# Tâches confiées à Goose (sans outil sûr) — {len(taches)} tâches, {jours} derniers jours", "",
              "Les familles les plus coûteuses (en sessions de Goose) sans outil sont les prochains outils à écrire.", "",
              "| Famille | Tâches | Sessions Goose | Outil existant |", "|---|---|---|---|"]
    tri = sorted(par_famille.items(), key=lambda kv: -sum(t["sessions"] for t in kv[1]))
    for f, ts in tri:
        lignes.append(f"| {f} | {len(ts)} | {sum(t['sessions'] for t in ts)} | {ts[0]['outil'] or '**aucun**'} |")
    for f, ts in tri:
        lignes += ["", f"## {f}"]
        for t in sorted(ts, key=lambda t: -t["sessions"])[:8]:
            lignes.append(f"- ({t['sessions']} session(s), {str(t['premiere'])[:16]}) {t['demande']}")
    return "\n".join(lignes) + "\n"


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    a = argparse.ArgumentParser()
    a.add_argument("--jours", type=int, default=30)
    jours = a.parse_args().jours
    texte = rapport(regrouper(sessions_oota(jours)), jours)
    dossier = os.path.join(ICI, "rapports")
    os.makedirs(dossier, exist_ok=True)
    chemin = os.path.join(dossier, f"taches-goose-{datetime.date.today()}.md")
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(texte)
    print(texte.split("\n## ")[0])
    print(f"Rapport : {chemin}")
