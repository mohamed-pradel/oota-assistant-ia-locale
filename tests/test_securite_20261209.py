# -*- coding: utf-8 -*-
"""Défauts de la passe sécurité du 09/12/2026 (memoire.py, oota_voix.py). Sans IA : le modèle est simulé."""
import ast, base64, json, os, sys, tempfile, unittest
from unittest import mock

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)
TMP = tempfile.mkdtemp(prefix="oota_tests_secu_")
os.environ["OOTA_EQUIPE_DB"] = os.path.join(TMP, "memoire-secu.db")   # AVANT d'importer memoire
sys.path.insert(0, os.path.join(PROJET, "equipe"))
import memoire  # noqa: E402


def _lire(chemin, mode="rb"):
    with open(chemin, mode) as f:
        return f.read()


def _profil(contenu):
    p = os.path.join(TMP, "profil_%d.md" % len(os.listdir(TMP)))
    with open(p, "w", encoding="utf-8-sig", newline="\r\n") as f:
        f.write(contenu)
    return p


class ProfilAtomique(unittest.TestCase):
    def test_ajout_ecrit_le_profil_sans_fichier_temporaire(self):
        p = _profil("- J'aime le café.\n")
        with mock.patch.object(memoire, "decider", return_value={"action": "ajouter", "id": 0, "texte": "x", "raison": ""}):
            memoire.trier_profil(p, "Ma sœur s'appelle Inès.")
        with open(p, encoding="utf-8-sig") as f:
            self.assertIn("Inès", f.read())
        self.assertFalse(os.path.exists(p + ".tmp"))

    def test_coupure_pendant_l_ecriture_garde_l_ancien_profil(self):
        p = _profil("- J'aime le café.\n")
        avant = _lire(p)
        with mock.patch.object(memoire, "decider", return_value={"action": "ajouter", "id": 0, "texte": "x", "raison": ""}), \
             mock.patch.object(memoire.os, "replace", side_effect=OSError("coupure")):
            with self.assertRaises(OSError):
                memoire.trier_profil(p, "Ma sœur s'appelle Inès.")
        self.assertEqual(_lire(p), avant)


class TriModeleMalForme(unittest.TestCase):
    def _reponse(self, contenu):
        corps = json.dumps({"message": {"content": contenu}}).encode("utf-8")
        r = mock.MagicMock()
        r.__enter__.return_value.read.return_value = corps
        return r

    def test_id_non_numerique_ou_json_pas_un_objet_ne_plante_pas(self):
        for contenu in ('{"action": "mettre_a_jour", "id": "abc", "texte": "t", "raison": "r"}', '[1, 2]', '"texte"'):
            with mock.patch.object(memoire.urllib.request, "urlopen", return_value=self._reponse(contenu)):
                d = memoire.decider("Je préfère le thé.", [(1, "J'aime le café.")])
            self.assertEqual(d["action"], "ajouter", contenu)


class VoixCommandeDire(unittest.TestCase):
    def _fonction(self):
        with open(os.path.join(PROJET, "voix", "oota_voix.py"), encoding="utf-8") as f:
            src = f.read()
        noeud = next(n for n in ast.parse(src).body if isinstance(n, ast.FunctionDef) and n.name == "decoder_dire")
        ns = {"base64": base64}
        exec(compile(ast.Module(body=[noeud], type_ignores=[]), "oota_voix", "exec"), ns)
        return ns["decoder_dire"]

    def test_base64_valide(self):
        dire = self._fonction()
        self.assertEqual(dire("DIRE " + base64.b64encode("Bonjour, Inès.".encode("utf-8")).decode()), "Bonjour, Inès.")

    def test_base64_mal_forme_ou_pas_utf8_est_ignore(self):
        dire = self._fonction()
        self.assertEqual(dire("DIRE ###pas-du-base64"), "")
        self.assertEqual(dire("DIRE " + base64.b64encode(b"\xff\xfe\xfa").decode()), "")


if __name__ == "__main__":
    unittest.main()
