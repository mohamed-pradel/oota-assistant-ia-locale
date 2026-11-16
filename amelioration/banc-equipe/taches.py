# -*- coding: utf-8 -*-
"""Grosses tâches du banc « équipe contre oOTA seule » (16/11/2026) et leurs vérifications CACHÉES.
Ni l'équipe ni l'expert ne voient les tests : ils ne reçoivent que la demande, comme l'utilisateur l'écrirait.
Code : le code rendu est exécuté contre ces tests. Texte : grille de points indispensables (motifs), sans IA.
"""
import re

TACHES = [
    {"id": "budget", "genre": "code", "demande": (
        "Écris en Python un petit gestionnaire de budget, dans un seul fichier. Il faut une classe Budget avec : "
        "ajouter(montant, categorie, date) où date est un texte 'AAAA-MM-JJ' ; un montant nul ou négatif, ou une date invalide, "
        "lève ValueError ; total_par_categorie() qui renvoie un dict {categorie: total} ; total_par_mois() qui renvoie un dict "
        "{'AAAA-MM': total} ; plus_grosse_depense() qui renvoie le tuple (montant, categorie, date) de la plus grosse dépense, "
        "ou None s'il n'y en a pas ; exporter_csv(chemin) qui écrit un fichier CSV avec l'en-tête date,categorie,montant "
        "(une ligne par dépense, triées par date). Ajoute des tests.")},
    {"id": "planning", "genre": "code", "demande": (
        "Écris en Python une fonction ordre_taches(taches) pour un planning de projet. taches est un dict "
        "{nom: [noms des tâches dont elle dépend]}. Elle renvoie la liste des noms dans un ordre où chaque tâche vient après "
        "ses dépendances ; quand plusieurs tâches sont possibles en même temps, prendre l'ordre alphabétique. Si une dépendance "
        "n'existe pas dans le dict, ou s'il y a une boucle (A dépend de B qui dépend de A), lever ValueError avec un message qui "
        "nomme les tâches concernées. Écris aussi une fonction duree_totale(taches, durees) qui renvoie la durée minimale du projet "
        "si les tâches indépendantes peuvent se faire en parallèle (chemin critique), durees étant un dict {nom: jours}. "
        "Ajoute des tests.")},
    {"id": "sauvegarde", "genre": "texte", "demande": (
        "J'ai 200 Go de photos et vidéos de famille sur mon PC Windows 11 et j'ai peur de tout perdre. Propose-moi une stratégie "
        "de sauvegarde complète : quel matériel acheter et combien ça coûte environ, quel logiciel gratuit utiliser sous Windows, "
        "à quelle fréquence sauvegarder, comment vérifier que les sauvegardes marchent vraiment, et les erreurs à éviter "
        "(par exemple un virus qui chiffre tout).")},
    # 16/11/2026, 2e banc (deuxième avis) : une rédaction et un conseil d'achat de plus
    {"id": "lettre", "genre": "texte", "demande": (
        "Écris la lettre pour résilier mon abonnement internet chez mon fournisseur : je déménage à l'étranger le "
        "15 janvier 2027. Mon numéro client est 123456.")},
    {"id": "pc", "genre": "texte", "demande": (
        "Je veux acheter un PC portable pour environ 800 € pour faire du montage vidéo amateur (vidéos de vacances en 4K) "
        "et un peu de bureautique. Explique-moi quoi regarder dans la fiche technique et quels pièges éviter.")},
]

# Grille du texte : chaque point = (nom, motif). Un point est obtenu si le motif apparaît dans la réponse finale.
GRILLE_SAUVEGARDE = [
    ("règle 3-2-1 (ou 3 copies, 2 supports, 1 ailleurs)", r"3[- ]2[- ]1|trois copies|3 copies"),
    ("une copie hors de la maison (cloud ou ailleurs)", r"(?i)hors site|hors de (chez|la maison)|ailleurs|cloud|en ligne|nuage|onedrive|google (drive|photos)|backblaze|pcloud|icloud|amazon photos"),
    ("disque dur externe", r"(?i)disque (dur )?externe|ssd externe|\bhdd\b"),
    ("un prix en euros", r"\d+\s?(€|euros?)"),
    ("un logiciel gratuit nommé", r"(?i)historique des fichiers|file history|freefilesync|robocopy|macrium|veeam|syncback|duplicati|cobian|aomei|sauvegarde windows"),
    ("une fréquence", r"(?i)chaque (jour|semaine|mois)|quotidien|hebdomadaire|mensuel|toutes les (semaines|nuits)|une fois par"),
    ("tester une restauration", r"(?i)restaur"),
    ("rançongiciel / virus qui chiffre", r"(?i)ran[çc]ongiciel|ransomware|virus qui chiffre|chiffr"),
    ("débrancher le disque (copie hors ligne)", r"(?i)d[ée]branch|hors ligne|d[ée]connect"),
    ("versions / historique des versions", r"(?i)versions?|historique"),
]

# Tests cachés du code : exécutés dans un processus à part, sur le module « sol » (le code rendu)
TESTS_CACHES = {
"budget": r'''
import csv, os, tempfile
def t_total_categorie():
    b = sol.Budget(); b.ajouter(10, "courses", "2026-01-05"); b.ajouter(5, "courses", "2026-01-20"); b.ajouter(30, "loyer", "2026-01-01")
    d = b.total_par_categorie(); assert abs(d["courses"] - 15) < 1e-9 and abs(d["loyer"] - 30) < 1e-9
def t_total_mois():
    b = sol.Budget(); b.ajouter(10, "a", "2026-01-05"); b.ajouter(7, "a", "2026-02-01"); b.ajouter(3, "b", "2026-02-28")
    d = b.total_par_mois(); assert abs(d["2026-01"] - 10) < 1e-9 and abs(d["2026-02"] - 10) < 1e-9 and len(d) == 2
def t_montant_invalide():
    b = sol.Budget()
    for m in (0, -5):
        try: b.ajouter(m, "a", "2026-01-01"); raise AssertionError("montant %s accepté" % m)
        except ValueError: pass
def t_date_invalide():
    b = sol.Budget()
    for d in ("2026-13-01", "hier", "2026-02-30"):
        try: b.ajouter(5, "a", d); raise AssertionError("date %s acceptée" % d)
        except ValueError: pass
def t_plus_grosse():
    b = sol.Budget(); assert b.plus_grosse_depense() is None
    b.ajouter(10, "a", "2026-01-05"); b.ajouter(99.5, "voyage", "2026-03-02"); b.ajouter(20, "b", "2026-02-01")
    r = b.plus_grosse_depense(); assert tuple(r) == (99.5, "voyage", "2026-03-02"), r
def t_csv():
    b = sol.Budget(); b.ajouter(10, "a", "2026-03-05"); b.ajouter(5, "b", "2026-01-02"); b.ajouter(7, "c", "2026-02-10")
    f = os.path.join(tempfile.mkdtemp(), "x.csv"); b.exporter_csv(f)
    lignes = list(csv.reader(open(f, encoding="utf-8-sig", newline="")))
    assert [c.strip() for c in lignes[0]] == ["date", "categorie", "montant"], lignes[0]
    assert [l[0] for l in lignes[1:]] == ["2026-01-02", "2026-02-10", "2026-03-05"], lignes
def t_decimales():
    b = sol.Budget(); b.ajouter(12.5, "a", "2026-01-01"); b.ajouter(7.25, "a", "2026-01-02")
    assert abs(b.total_par_categorie()["a"] - 19.75) < 1e-9
def t_vide():
    b = sol.Budget(); assert dict(b.total_par_categorie()) == {} and dict(b.total_par_mois()) == {}
''',
"planning": r'''
def t_chaine():
    assert sol.ordre_taches({"c": ["b"], "b": ["a"], "a": []}) == ["a", "b", "c"]
def t_alphabetique():
    assert sol.ordre_taches({"c": [], "a": [], "b": []}) == ["a", "b", "c"]
def t_losange():
    assert sol.ordre_taches({"d": ["b", "c"], "c": ["a"], "b": ["a"], "a": []}) == ["a", "b", "c", "d"]
def t_boucle():
    try: sol.ordre_taches({"A": ["B"], "B": ["A"]}); raise AssertionError("boucle acceptée")
    except ValueError as e: assert "A" in str(e) and "B" in str(e), str(e)
def t_inconnue():
    try: sol.ordre_taches({"a": ["zzz"]}); raise AssertionError("dépendance inconnue acceptée")
    except ValueError as e: assert "zzz" in str(e), str(e)
def t_vide():
    assert list(sol.ordre_taches({})) == []
def t_duree_losange():
    t = {"d": ["b", "c"], "c": ["a"], "b": ["a"], "a": []}
    assert sol.duree_totale(t, {"a": 2, "b": 3, "c": 5, "d": 1}) == 8
def t_duree_paralleles():
    assert sol.duree_totale({"x": [], "y": [], "z": []}, {"x": 4, "y": 9, "z": 2}) == 9
''',
}


GRILLE_LETTRE = [
    ("un objet", r"(?i)objet\s*:"),
    ("le mot résiliation", r"(?i)r[ée]sili"),
    ("le numéro client", r"123456"),
    ("la date du départ", r"15 janvier 2027|15/01/2027"),
    ("le motif (déménagement à l'étranger)", r"(?i)d[ée]m[ée]nag|[ée]tranger"),
    ("un justificatif joint", r"(?i)justificatif|attestation|pi[èe]ce jointe|ci-joint"),
    ("envoi en recommandé avec accusé de réception", r"(?i)recommand[ée]|accus[ée] de r[ée]ception"),
    ("rendre la box / le matériel", r"(?i)\bbox\b|mat[ée]riel|[ée]quipement|restitu"),
    ("une formule de politesse", r"(?i)salutations|sentiments|veuillez agr[ée]er"),
    ("frais, dernière facture ou remboursement", r"(?i)frais|derni[èe]re facture|rembours|d[ée]p[ôo]t de garantie"),
]
GRILLE_PC = [
    ("le processeur", r"(?i)processeur|\bcpu\b|ryzen|core i|core ultra"),
    ("16 Go de mémoire vive", r"(?i)16\s?go|16\s?gb"),
    ("un SSD", r"(?i)\bssd\b|nvme"),
    ("la carte graphique", r"(?i)carte graphique|\bgpu\b|rtx|geforce|radeon"),
    ("l'écran (dalle, couleurs)", r"(?i)[ée]cran|srgb|\bips\b|oled"),
    ("la capacité de stockage", r"(?i)512\s?go|1\s?to\b"),
    ("la chauffe / le refroidissement", r"(?i)refroidi|chauffe|ventil|thermique"),
    ("l'autonomie", r"(?i)autonomie|batterie"),
    ("l'encodage vidéo matériel (H.265, NVENC…)", r"(?i)h\.?265|hevc|encodage|d[ée]codage mat[ée]riel|quick ?sync|nvenc"),
    ("piège : mémoire soudée / pas évolutive", r"(?i)soud[ée]|[ée]volu|extensible|ajouter de la (ram|m[ée]moire)"),
]
GRILLES = {"sauvegarde": GRILLE_SAUVEGARDE, "lettre": GRILLE_LETTRE, "pc": GRILLE_PC}


def noter_texte(reponse, tache_id="sauvegarde"):
    obtenus = [nom for nom, motif in GRILLES[tache_id] if re.search(motif, reponse or "")]
    return obtenus


def extraire_code(texte):
    """Tous les blocs ```python (ou ``` qui ressemblent à du Python), mis bout à bout."""
    blocs = re.findall(r"```[ \t]*([\w+-]*)[^\n]*\n(.*?)(?:```|\Z)", texte or "", re.S)
    py = [c for l, c in blocs if l.lower() in ("python", "py", "python3") or (not l and re.search(r"^\s*(def |import |class )", c, re.M))]
    return "\n\n".join(py)
