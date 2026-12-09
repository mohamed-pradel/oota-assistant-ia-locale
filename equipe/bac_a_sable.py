# -*- coding: utf-8 -*-
"""Bac à sable de l'équipe (plan du 11/11/2026, étape 4) : exécute le code Python écrit par l'agent Technique.

- Le code est enregistré dans un dossier temporaire à part : equipe\\bac_a_sable\\mission_<n>\\essai_<k>\\code.py
- Il est lancé avec « python -I » (mode isolé : ni variables PYTHON*, ni dossier utilisateur, ni dossier du projet
  dans les imports), dans ce dossier, avec un environnement minimal et 30 s maximum.
- Limite honnête : ce n'est pas une prison de sécurité (Python peut toujours lire des fichiers du PC). C'est pour ça
  que seul le code Python est lancé, jamais le PowerShell (qui peut modifier le PC très facilement).

Tests reconnus : fonctions test_*(), classes unittest.TestCase, ou à défaut les assert du programme principal.
Le code n'est lancé QUE s'il a des tests, et jamais s'il touche aux fichiers hors du bac à sable, lance des commandes,
utilise le réseau ou attend une saisie (fonction risque()) : la mission du 11/11 a montré qu'un simple exemple
« shutil.copy("C:/source/…") » aurait sinon été exécuté.
"""
import ast, os, re, subprocess, sys

ICI = os.path.dirname(os.path.abspath(__file__))
D_BAC = os.path.join(ICI, "bac_a_sable")
DELAI_S = 30

# Programme lanceur : charge code.py, lance les tests un par un, affiche « OOTA_RESULTAT réussis ratés »
LANCEUR = r'''
import ast, builtins, sys, traceback, unittest
ok, ko, details = 0, 0, []
builtins._oota_res = []          # un résultat par assert exécuté : (ligne, réussi, message)
SOURCE = open("code.py", encoding="utf-8").read()
LIGNES = SOURCE.splitlines()

class Asserts(ast.NodeTransformer):
    """Chaque assert du programme principal ou d'une fonction test_* devient indépendant :
    un assert raté est noté et les suivants sont quand même vérifiés (avant : le 1er échec arrêtait tout)."""
    pile = []
    def _fonction(self, n):
        self.pile.append(n.name.lower().startswith("test"))
        self.generic_visit(n)
        self.pile.pop()
        return n
    visit_FunctionDef = visit_AsyncFunctionDef = _fonction
    def visit_ClassDef(self, n):
        self.pile.append(False)
        self.generic_visit(n)
        self.pile.pop()
        return n
    def visit_Assert(self, n):
        if self.pile and not self.pile[-1]:
            return n             # assert à l'intérieur de la fonction testée : on n'y touche pas
        t = ast.parse("try:\n    pass\n    _oota_res.append((%d, True, ''))\n"
                      "except AssertionError as _e:\n    _oota_res.append((%d, False, 'AssertionError: ' + str(_e)))\n"
                      "except Exception as _e:\n    _oota_res.append((%d, False, type(_e).__name__ + ': ' + str(_e)))\n"
                      % (n.lineno, n.lineno, n.lineno)).body[0]
        t.body[0] = n
        for x in ast.walk(t):    # mêmes numéros de ligne que le code d'origine
            if x is not n and not isinstance(x, ast.expr_context) and hasattr(x, "lineno") and x not in ast.walk(n):
                x.lineno = x.end_lineno = n.lineno; x.col_offset = x.end_col_offset = 0
        return t

def charger(nom):
    arbre = Asserts().visit(ast.parse(SOURCE, "code.py"))
    ast.fix_missing_locations(arbre)
    ns = {"__name__": nom, "__file__": "code.py", "__builtins__": builtins}
    exec(compile(arbre, "code.py", "exec"), ns)
    return ns

def derniere_ligne(e):
    tb = traceback.extract_tb(e.__traceback__)
    lieu = [f for f in tb if f.filename.endswith("code.py")]
    f = lieu[-1] if lieu else (tb[-1] if tb else None)
    src = (LIGNES[f.lineno - 1].strip() if f and 0 < f.lineno <= len(LIGNES) else (f.line or "").strip() if f else "")
    ou = (" (ligne %d : %s)" % (f.lineno, src)) if f else ""
    return "%s: %s%s" % (type(e).__name__, e, ou)
try:
    ns = charger("oota_bac_a_sable")
except SystemExit:
    ns = {}
except Exception as e:
    print("OOTA_ERREUR_CHARGEMENT " + derniere_ligne(e))
    print("OOTA_RESULTAT 0 1")
    sys.exit(0)
fonctions = [(n, f) for n, f in ns.items() if n.lower().startswith("test") and callable(f) and not isinstance(f, type)
             and getattr(f, "__module__", "") == "oota_bac_a_sable"]
classes = [c for c in ns.values() if isinstance(c, type) and issubclass(c, unittest.TestCase) and c is not unittest.TestCase]
for n, f in fonctions:
    avant = len(builtins._oota_res)
    try:
        f()
        if len(builtins._oota_res) == avant:
            ok += 1              # fonction de test sans assert : réussie si elle ne plante pas
    except Exception as e:
        ko += 1; details.append("%s -> %s" % (n, derniere_ligne(e)))
if classes:
    suite = unittest.TestSuite([unittest.defaultTestLoader.loadTestsFromTestCase(c) for c in classes])
    r = unittest.TextTestRunner(stream=sys.stdout, verbosity=0).run(suite)
    rates = r.failures + r.errors
    ok += r.testsRun - len(rates); ko += len(rates)
    import re as _re
    for t, tb in rates:
        lignes = _re.findall(r'File ".*?code\.py", line (\d+), in \w+\n\s*(.+)', tb)
        ou = (" (ligne %s : %s)" % (lignes[-1][0], lignes[-1][1].strip())) if lignes else ""
        details.append("%s -> %s%s" % (t.id().split(".")[-1], tb.strip().splitlines()[-1], ou))
if not fonctions and not classes:
    builtins._oota_res = []      # le programme est relancé en entier (bloc __main__ compris) : on recompte depuis zéro
    try:
        charger("__main__")
        print("OOTA_PRINCIPAL_OK")
    except SystemExit as e:
        if e.code not in (0, None):
            ko += 1; details.append("le programme s'arrête avec le code %s" % e.code)
        else:
            print("OOTA_PRINCIPAL_OK")
    except Exception as e:
        ko += 1; details.append("programme principal -> " + derniere_ligne(e))
for ligne, reussi, message in builtins._oota_res:
    if reussi:
        ok += 1
    else:
        ko += 1
        src = LIGNES[ligne - 1].strip() if 0 < ligne <= len(LIGNES) else ""
        details.append("test raté : %s (ligne %d : %s)" % (message.strip() or "AssertionError", ligne, src))
print("OOTA_RESULTAT %d %d" % (ok, ko))
for d in details:
    print("OOTA_DETAIL " + d)
'''


def extraire(texte):
    """Renvoie (code_python, langues_non_executees). Plusieurs blocs Python sont mis bout à bout."""
    # (?:```|\Z) : un dernier bloc NON fermé (réponse coupée par la longueur maximale) est lu quand même
    blocs = re.findall(r"```[ \t]*([\w+-]*)[^\n]*\n(.*?)(?:```|\Z)", texte or "", re.S)
    py, autres = [], set()
    for lang, code in blocs:
        l = lang.lower()
        if l in ("python", "py", "python3") or (not l and re.search(r"^\s*(def |import |from \w+ import|class )", code, re.M)):
            py.append(code.strip("\n"))
        elif l in ("powershell", "ps1", "pwsh", "bat", "cmd", "batch", "sh", "bash"):
            autres.add("PowerShell" if l in ("powershell", "ps1", "pwsh") else l)
    return "\n\n".join(py), sorted(autres)


GUILLEMETS = str.maketrans({"‘": "'", "’": "'", "“": '"', "”": '"'})


def _se_compile(code):
    try:
        ast.parse(code)
        return True
    except SyntaxError:
        return False


def reparer(texte):
    """Remet en forme les blocs Python d'une réponse (banc « grosses tâches » du 16/11/2026 : 4 codes justes sur 4 rendus
    inutilisables par leur emballage). Renvoie (texte, [corrections]). Ne touche qu'à un bloc qui ne se compile PAS :
    - guillemets typographiques (’ “ ”) mis par le modèle dans le code -> guillemets normaux ;
    - phrase de fin (« mon capitaine, le code est prêt… ») écrite DANS le bloc, avant le ``` -> sortie du bloc.
    Un bloc qui reste faux après ça n'est pas modifié : le test le signalera à l'expert, qui corrigera."""
    corrections = []

    def un_bloc(m):
        entete, code = m.group(1), m.group(2)
        if _se_compile(code):
            return m.group(0)
        candidats = [(code, [])]
        if code.translate(GUILLEMETS) != code:   # (’ dans une chaîne 'n’est' casserait la chaîne : essayé seulement en second)
            candidats.append((code.translate(GUILLEMETS), ["guillemets typographiques remplacés dans le code"]))
        for essai, faits in candidats:
            if faits and _se_compile(essai):
                corrections.extend(faits)
                return entete + essai + "```"
            lignes = essai.rstrip("\n").split("\n")
            for n in range(len(lignes) - 1, 0, -1):
                reste = "\n".join(lignes[n:]).strip()
                if not reste or not lignes[n].strip() or lignes[n][:1] in " \t#":
                    continue                      # la prose commence en début de ligne, après le code
                if len(re.findall(r"[A-Za-zÀ-ÿ]{2,}", reste)) >= 5 and not _se_compile(reste) and _se_compile("\n".join(lignes[:n])):
                    corrections.extend(faits + ["texte d'explication sorti du bloc de code"])
                    return entete + "\n".join(lignes[:n]).rstrip() + "\n```\n\n" + reste
        return m.group(0)

    nouveau = re.sub(r"(```[ \t]*(?:python|py|python3)[^\n]*\n)(.*?)```", un_bloc, texte or "", flags=re.S | re.I)
    return nouveau, corrections


def compter_asserts(code):
    try:
        return sum(isinstance(n, ast.Assert) for n in ast.walk(ast.parse(code)))
    except SyntaxError:
        return 0


def risque(code):
    """Raison de ne PAS exécuter le code (il pourrait modifier le PC ou sortir du bac à sable), ou "" si rien."""
    regles = [
        (r"\bshutil\.(rmtree|move|copy\w*|chown)\b|\bos\.(remove|unlink|rmdir|removedirs|rename|replace|chmod|makedirs|mkdir)\b|\.(unlink|rmdir|rename|write_text|write_bytes|mkdir|touch)\(", "il modifie des fichiers ou des dossiers"),
        # (pas « .replace( » : c'est presque toujours du texte, ex. numero.replace(" ", "") ; os.replace est couvert plus haut)
        (r"\bsubprocess\b|\bos\.(system|popen|startfile|exec\w*|spawn\w*|kill)\b|\bctypes\b|\bwinreg\b", "il lance des commandes ou touche au système"),
        (r"\bfrom\s+(os|shutil)\s+import\s+(?!path\b)|\b__import__\b|\bimportlib\b|(?<![\w.])(eval|exec)\(", "il contourne le contrôle (import ou exécution indirecte)"),
        (r"\b(socket|urllib|requests|http\.client|ftplib|smtplib)\b", "il utilise le réseau"),
        (r"""open\([^)]*['"][a-zA-Z]:[\\/]|open\([^)]*['"](\.\.|~)[\\/]""", "il ouvre un fichier en dehors du bac à sable"),
        (r"\binput\(", "il attend une saisie au clavier"),
    ]
    for motif, raison in regles:
        if re.search(motif, code):
            return raison
    return ""


def a_des_tests(code):
    return bool(re.search(r"^\s*def test\w*\s*\(|unittest\.TestCase|^\s*assert\b", code, re.M | re.I))


def executer(code, mission_id, essai):
    """Lance le code dans le bac à sable. Renvoie un dict : statut, reussis, total, details, sortie, dossier."""
    dossier = os.path.join(D_BAC, "mission_%s" % mission_id, "essai_%d" % essai)
    os.makedirs(dossier, exist_ok=True)
    with open(os.path.join(dossier, "code.py"), "w", encoding="utf-8") as f:
        f.write(code)
    with open(os.path.join(dossier, "_lanceur_oota.py"), "w", encoding="utf-8") as f:
        f.write(LANCEUR)
    try:
        ast.parse(code)
    except SyntaxError as e:
        return {"statut": "erreur", "reussis": 0, "total": 1, "dossier": dossier, "sortie": "",
                "details": ["SyntaxError ligne %s : %s" % (e.lineno, e.msg)]}
    env = {k: os.environ[k] for k in ("SYSTEMROOT", "WINDIR", "COMSPEC", "PATHEXT", "NUMBER_OF_PROCESSORS") if k in os.environ}
    env.update({"TEMP": dossier, "TMP": dossier, "PYTHONIOENCODING": "utf-8", "PYTHONDONTWRITEBYTECODE": "1"})
    # -X utf8 : python -I ignore PYTHONIOENCODING, les accents des messages de test étaient cassés (nuit du 11/11/2026)
    try:
        p = subprocess.run([sys.executable, "-I", "-X", "utf8", "_lanceur_oota.py"], cwd=dossier, env=env, capture_output=True,
                           text=True, encoding="utf-8", errors="replace", timeout=DELAI_S,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        sortie = (p.stdout or "") + (p.stderr or "")
    except subprocess.TimeoutExpired as e:
        sortie = (e.stdout or "") if isinstance(e.stdout, str) else ""
        return {"statut": "erreur", "reussis": 0, "total": 1, "dossier": dossier, "sortie": sortie[-1500:],
                "details": ["le code a dépassé %d s (boucle infinie ou attente d'une saisie ?)" % DELAI_S]}
    m = re.search(r"OOTA_RESULTAT (\d+) (\d+)", sortie)
    details = list(dict.fromkeys(re.findall(r"OOTA_DETAIL (.*)", sortie)))   # sans doublons
    charge = re.search(r"OOTA_ERREUR_CHARGEMENT (.*)", sortie)
    if charge:
        details.insert(0, ("test raté : " if charge.group(1).startswith("AssertionError") else "erreur à l'exécution du code : ") + charge.group(1))
    if not m:
        return {"statut": "erreur", "reussis": 0, "total": 1, "dossier": dossier, "sortie": sortie[-1500:],
                "details": details or ["le lanceur n'a rien renvoyé : " + sortie[-300:]]}
    ok, ko = int(m.group(1)), int(m.group(2))   # chaque assert est compté séparément par le lanceur
    if ok + ko == 0 and "OOTA_PRINCIPAL_OK" in sortie:
        ok = 1                                    # le programme tourne sans erreur mais ne vérifie rien
    total = ok + ko
    propre = re.sub(r"OOTA_\w+.*\n?", "", sortie).strip()
    return {"statut": "ok" if ko == 0 else "echec", "reussis": ok, "total": total, "details": details,
            "sortie": propre[-1500:], "dossier": dossier}


def resume(r):
    if not r:
        return "code non testé"
    if r["statut"] == "ok":
        return "code testé : %d test(s) sur %d réussi(s)" % (r["reussis"], r["total"])
    return "code testé : %d test(s) sur %d réussi(s) — échecs : %s" % (r["reussis"], r["total"], " ; ".join(r["details"][:4]) or "erreur")


if __name__ == "__main__":   # essai manuel : python -I bac_a_sable.py fichier.md
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    code, autres = extraire(open(sys.argv[1], encoding="utf-8").read())
    print(resume(executer(code, "manuel", 1)) if code else "pas de code Python", autres)
