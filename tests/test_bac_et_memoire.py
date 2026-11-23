# -*- coding: utf-8 -*-
"""Tests unitaires, SANS IA, du bac à sable du code, de son testeur et de la mémoire (equipe\\*.py) (16/11/2026).
(L'équipe d'IA a été retirée le 16/11 ; le dossier equipe\\ garde les outils qu'oOTA utilise : bac à sable, testeurs, mémoire.)
Base SQLite et bac à sable de TEST (dossier temporaire) : la vraie mémoire n'est pas touchée.
"""
import json, os, subprocess, sys, tempfile, unittest

ICI = os.path.dirname(os.path.abspath(__file__))
EQUIPE = os.path.join(os.path.dirname(ICI), "equipe")
TMP = tempfile.mkdtemp(prefix="oota_tests_bac_")
os.environ["OOTA_EQUIPE_DB"] = os.path.join(TMP, "memoire-test.db")   # AVANT d'importer memoire
sys.path.insert(0, EQUIPE)
import bac_a_sable, memoire   # noqa: E402

bac_a_sable.D_BAC = os.path.join(TMP, "bac")


class BacASable(unittest.TestCase):
    def test_extraire_le_python_et_noter_les_autres_langues(self):
        code, autres = bac_a_sable.extraire("Voici :\n```python\ndef f():\n    return 1\n```\n```powershell\nGet-Date\n```")
        self.assertIn("def f()", code)
        self.assertEqual(autres, ["PowerShell"])

    def test_bloc_non_ferme_lu_quand_meme(self):
        code, _ = bac_a_sable.extraire("```python\nx = 1\n")
        self.assertIn("x = 1", code)

    def test_code_risque_refuse(self):
        self.assertIn("modifie des fichiers", bac_a_sable.risque("import shutil\nshutil.rmtree('C:/')"))
        self.assertIn("commandes", bac_a_sable.risque("import subprocess"))
        self.assertIn("réseau", bac_a_sable.risque("import requests"))
        self.assertIn("en dehors", bac_a_sable.risque("open('C:/Windows/x.txt')"))
        self.assertIn("clavier", bac_a_sable.risque("n = input()"))

    def test_code_sans_risque_et_replace_de_texte(self):
        self.assertEqual(bac_a_sable.risque("n = '06 12'.replace(' ', '')\nprint(n)"), "")

    def test_compter_les_asserts(self):
        self.assertEqual(bac_a_sable.compter_asserts("assert 1 == 1\nassert True"), 2)
        self.assertEqual(bac_a_sable.compter_asserts("def ("), 0)
        self.assertTrue(bac_a_sable.a_des_tests("def test_x():\n    pass"))

    def test_executer_des_tests_qui_passent_et_qui_ratent(self):
        r = bac_a_sable.executer("def double(x):\n    return 2 * x\n\nassert double(2) == 4\nassert double(3) == 7\n", "test", 1)
        self.assertEqual(r["total"], 2)
        self.assertEqual(r["reussis"], 1)
        self.assertNotEqual(r["statut"], "ok")
        self.assertIn("1 test(s) sur 2", bac_a_sable.resume(r))

    def test_executer_une_erreur_de_syntaxe(self):
        r = bac_a_sable.executer("def (", "test", 2)
        self.assertEqual(r["statut"], "erreur")
        self.assertIn("SyntaxError", r["details"][0])


class RemiseEnForme(unittest.TestCase):
    """Banc « grosses tâches » du 16/11/2026 : 4 codes justes sur 4 rendus inutilisables par leur emballage."""

    def test_phrase_de_fin_ecrite_dans_le_bloc_sortie_du_bloc(self):
        # cas réel (budget, phi4) : la phrase « mon capitaine… » avant le ``` fermant
        t = ("Mon capitaine :\n```python\ndef f(x):\n    return x + 1\n\nassert f(1) == 2\n\n"
             "mon capitaine, la fonction est prête à être utilisée. Tu peux maintenant l'appeler partout.\n```")
        r, corr = bac_a_sable.reparer(t)
        self.assertIn("texte d'explication sorti du bloc de code", corr)
        code, _ = bac_a_sable.extraire(r)
        self.assertNotIn("capitaine", code)
        self.assertIn("la fonction est prête", r.split("```")[-1])
        compile(code, "x", "exec")

    def test_guillemets_typographiques_dans_le_code(self):
        r, corr = bac_a_sable.reparer("```python\nx = \u2019abc\u2019\nassert x == \u201cabc\u201d\n```")
        self.assertTrue(corr)
        compile(bac_a_sable.extraire(r)[0], "x", "exec")

    def test_apostrophe_dans_une_chaine_pas_touchee(self):
        t = "```python\nmsg = \"la date n\u2019est pas valide\"\nassert msg\n```"
        self.assertEqual(bac_a_sable.reparer(t), (t, []))

    def test_code_correct_jamais_modifie(self):
        t = "Voici :\n```python\ndef f():\n    return 1\n```\nFin."
        self.assertEqual(bac_a_sable.reparer(t), (t, []))

    def test_vraie_erreur_laissee_au_test(self):
        t = "```python\ndef f(:\n    return 1\n```"
        self.assertEqual(bac_a_sable.reparer(t), (t, []))


class TesteurDeCode(unittest.TestCase):
    def lancer(self, texte):
        f = os.path.join(TMP, "reponse.md")
        with open(f, "w", encoding="utf-8") as h:
            h.write(texte)
        p = subprocess.run([sys.executable, "-I", os.path.join(EQUIPE, "tester_code.py"), f, "1"], capture_output=True,
                           text=True, encoding="utf-8", timeout=60)
        with open(f, encoding="utf-8") as h:
            return json.loads(p.stdout.strip().splitlines()[-1]), h.read()

    def test_code_risque_avec_faute_de_syntaxe_signale(self):
        # avant : « code non lancé » et la faute partait telle quelle chez l'utilisateur
        r, _ = self.lancer("```python\nimport os\ndef f(:\n    os.remove('x.csv')\n```")
        self.assertEqual(r["statut"], "erreur")
        self.assertIn("erreur de syntaxe", r["resume"])

    def test_code_risque_correct_non_lance(self):
        r, _ = self.lancer("```python\nimport os\ndef f():\n    os.remove('x.csv')\n```")
        self.assertEqual(r["statut"], "risque")

    def test_reponse_reparee_reecrite_et_testee(self):
        r, texte = self.lancer("```python\ndef f(x):\n    return 2 * x\n\nassert f(2) == 4\n\n"
                               "mon capitaine, voici la fonction demandée, elle double le nombre donné.\n```")
        self.assertEqual(r["statut"], "ok")
        self.assertTrue(r.get("repare"))
        self.assertNotIn("capitaine", bac_a_sable.extraire(texte)[0])


class Memoire(unittest.TestCase):
    def test_base_de_test_utilisee(self):
        self.assertTrue(memoire.BASE.startswith(TMP))

    def test_mission_echanges_decision(self):
        mid = memoire.nouvelle_mission("écrire une fonction de tri", "leger")
        self.assertEqual(memoire.demande_de(mid), "écrire une fonction de tri")
        memoire.ajouter_echange(mid, "plan", "chef", "qwen3:14b", "consigne", "réponse")
        memoire.ajouter_decision(mid, "garder le tri rapide", "plus simple")
        self.assertTrue(memoire.mission_complete(mid))

    def test_projet_lister_modifier_supprimer(self):
        memoire.ajouter_projet("projet-test", "essai", "en cours")
        lignes = [l for l in memoire.lister("projets") if l.get("nom") == "projet-test"]
        self.assertEqual(len(lignes), 1)
        ident = lignes[0]["id"]
        memoire.modifier("projets", ident, {"etat": "fini"})
        self.assertEqual([l for l in memoire.lister("projets") if l["id"] == ident][0]["etat"], "fini")
        memoire.supprimer("projets", ident)
        self.assertEqual([l for l in memoire.lister("projets") if l["id"] == ident], [])

    def test_mise_a_jour_identique_est_deja_connu(self):
        # 22/11/2026 : « Mis à jour : » avec la ligne déjà écrite mot pour mot -> « rien » (modèle simulé)
        import io, json as _json, unittest.mock as _mock
        ligne = "L'utilisateur préfère des réponses courtes et que ses commandes soient enregistrées."
        rep = {"message": {"content": _json.dumps({"action": "mettre_a_jour", "id": 1, "texte": ligne, "raison": "x"})}}
        with _mock.patch("urllib.request.urlopen", return_value=io.BytesIO(_json.dumps(rep).encode("utf-8"))):
            d = memoire.decider("L'utilisateur préfère des réponses courtes.", [(1, ligne)])
        self.assertEqual(d["action"], "rien")


if __name__ == "__main__":
    unittest.main()
