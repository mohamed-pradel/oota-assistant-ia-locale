# -*- coding: utf-8 -*-
"""Teste le code Python d'une réponse d'expert d'oOTA dans le bac à sable de l'équipe (11/11/2026).

Usage : python -I tester_code.py <reponse.md> <essai>
Affiche une seule ligne JSON : {"statut": "ok|echec|erreur|risque|sans_tests|sans_code", "resume": ..., "details": [...]}
Mêmes règles que l'équipe : seul le Python est lancé, seulement s'il a des tests, jamais s'il touche aux fichiers,
au réseau, aux commandes ou attend une saisie (bac_a_sable.risque).
"""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bac_a_sable as bac  # noqa: E402

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

texte = open(sys.argv[1], encoding="utf-8").read()
essai = int(sys.argv[2]) if len(sys.argv) > 2 else 1


def tester_web(texte):
    """12/11/2026 (jeu du serpent) : une réponse HTML/JavaScript était « testée » avec des tests Python sans rapport.
    Le bloc ```html (ou ```javascript) est maintenant lancé dans un faux navigateur par tester_web.js (Node)."""
    import re, shutil, subprocess, tempfile
    blocs = re.findall(r"```[ \t]*(html|htm|javascript|js)[^\n]*\n(.*?)(?:```|\Z)", texte, re.S | re.I)
    if not blocs:
        return None
    node = shutil.which("node")
    if not node:
        return {"statut": "sans_code", "resume": "page web non testée : Node.js n'est pas installé", "details": []}
    langue, code = max(blocs, key=lambda b: len(b[1]))   # le plus gros bloc = la page complète
    ext = ".html" if langue.lower() in ("html", "htm") else ".js"
    with tempfile.NamedTemporaryFile("w", suffix=ext, delete=False, encoding="utf-8") as f:
        f.write(code)
    try:
        p = subprocess.run([node, os.path.join(os.path.dirname(os.path.abspath(__file__)), "tester_web.js"), f.name],
                           capture_output=True, text=True, encoding="utf-8", timeout=30)
        r = json.loads(p.stdout.strip().splitlines()[-1])
        r["langue"] = "web"
        return r
    except subprocess.TimeoutExpired:
        # nuit du 13/11 (essai 2) : « test impossible » ne disait rien à l'expert. Une page qui bloque le test 30 s se bloque
        # aussi dans le navigateur : c'est un échec, avec ses causes habituelles.
        return {"statut": "echec", "langue": "web", "details": [],
                "resume": "la page se BLOQUE (le test a dû l'arrêter après 30 s) : boucle sans fin (while qui ne s'arrête jamais), "
                          "ou addEventListener / setInterval rappelés à chaque touche ou à chaque tour, qui s'accumulent. "
                          "Les écouteurs se mettent UNE seule fois, au chargement de la page."}
    except Exception as e:
        return {"statut": "erreur", "resume": "test de la page web impossible : %s" % e, "details": [], "langue": "web"}
    finally:
        os.unlink(f.name)


def tester_powershell(texte):
    """14/11/2026 (Aider : vérification automatique après chaque modification) : le PowerShell de l'expert n'était jamais
    vérifié (« PowerShell non exécuté »). Sa SYNTAXE est maintenant contrôlée par outils\\verifier-code.ps1, sans l'exécuter."""
    import re, shutil, subprocess, tempfile
    blocs = re.findall(r"```[ \t]*(?:powershell|ps1|pwsh|ps)[ \t]*\n(.*?)(?:```|\Z)", texte, re.S | re.I)
    if not blocs:
        return None
    ps = shutil.which("powershell")
    script = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "outils", "verifier-code.ps1")
    if not ps or not os.path.exists(script):
        return None
    code = max(blocs, key=len)   # le plus gros bloc = le script complet
    with tempfile.NamedTemporaryFile("w", suffix=".ps1", delete=False, encoding="utf-8-sig") as f:
        f.write(code)
    try:
        p = subprocess.run([ps, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Fichier", f.name],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60)
        sortie = p.stdout.strip()
    except Exception as e:
        return {"statut": "erreur", "resume": "vérification du PowerShell impossible : %s" % e, "details": [], "langue": "powershell"}
    finally:
        os.unlink(f.name)
    if sortie.startswith("VALIDE"):
        return {"statut": "syntaxe_ok", "langue": "powershell", "details": [],
                "resume": "syntaxe PowerShell vérifiée : aucune faute (script non exécuté)"}
    if sortie.startswith("SYNTAXE INCORRECTE"):
        details = [l.strip()[2:] for l in sortie.splitlines() if l.strip().startswith("- ")]
        return {"statut": "echec", "langue": "powershell", "details": details[:6],
                "resume": "erreur de syntaxe PowerShell : " + " | ".join(details[:3])}
    return None


# 16/11/2026 (banc « grosses tâches ») : un code juste était rendu inutilisable par son emballage (phrase de fin DANS le bloc,
# guillemets ’). oOTA le remet en forme ici, dans le fichier même : l'assistant relit le fichier et donne la version réparée.
texte, reparations = bac.reparer(texte)
if reparations:
    with open(sys.argv[1], "w", encoding="utf-8") as f:
        f.write(texte)

web = tester_web(texte)
code, autres = bac.extraire(texte)
ps1 = tester_powershell(texte) if not web and not code else None
if web:
    r = web
elif ps1:
    r = ps1
elif not code:
    r = {"statut": "sans_code", "resume": "pas de code Python à tester" + (" (%s non exécuté)" % ", ".join(autres) if autres else ""), "details": []}
elif bac.risque(code):
    # 16/11/2026 : le gestionnaire de budget (os.remove dans ses tests) n'était pas lancé, et sa faute de syntaxe partait
    # telle quelle chez l'utilisateur. Le code n'est toujours pas EXÉCUTÉ, mais sa syntaxe est vérifiée (sans risque).
    try:
        import ast
        ast.parse(code)
        r = {"statut": "risque", "resume": "code non lancé : " + bac.risque(code) + " (syntaxe vérifiée : correcte)", "details": []}
    except SyntaxError as e:
        r = {"statut": "erreur", "resume": "erreur de syntaxe ligne %s : %s (code non lancé : %s)" % (e.lineno, e.msg, bac.risque(code)),
             "details": ["SyntaxError ligne %s : %s" % (e.lineno, e.msg)], "sortie": ""}
else:
    # sans assert : on le lance quand même pour vérifier qu'il tourne sans planter (statut « lance » si tout va bien)
    e = bac.executer(code, "expert", essai)
    r = {"statut": e["statut"], "resume": bac.resume(e), "details": e.get("details", [])[:6], "sortie": e.get("sortie", "")[-600:]}
    if not bac.a_des_tests(code) and e["statut"] == "ok":
        r["statut"], r["resume"] = "lance", "code lancé sans erreur, mais sans assert : résultats non vérifiés"
if reparations:
    r["repare"] = reparations
print(json.dumps(r, ensure_ascii=False))
