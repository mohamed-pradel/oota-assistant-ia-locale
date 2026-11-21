# -*- coding: utf-8 -*-
"""Tests unitaires des scripts Python d'oOTA (sans IA, sans micro, sans sessions.db réelle).
Lancer : python -E -P -m unittest discover -s tests -p "test_*.py"   (ou tests\\lancer-tests.ps1)
"""
import importlib.util, json, os, sys, unittest

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)


def charger(nom, chemin):
    spec = importlib.util.spec_from_file_location(nom, os.path.join(PROJET, chemin))
    m = importlib.util.module_from_spec(spec)
    sys.modules[nom] = m
    spec.loader.exec_module(m)
    return m


uf = charger("usage_fiches", r"amelioration\usage-fiches.py")
eb = charger("echecs_vers_banc", r"amelioration\echecs-vers-banc.py")
voix = charger("oota_voix", r"voix\oota_voix.py")
FICHES = ["lister-jeux-installes", "localiser", "installer-un-projet", "sante-disque"]


def msg(role, *contenu, visible=True):
    return (role, json.dumps(list(contenu)), json.dumps({} if visible else {"userVisible": False}))


def appel(id_, nom, **args):
    return {"type": "toolRequest", "id": id_, "toolCall": {"status": "success", "value": {"name": nom, "arguments": args}}}


def resultat(id_, texte, erreur=False):
    return {"type": "toolResponse", "id": id_, "toolResult": {"status": "success", "value": {"content": [{"type": "text", "text": texte}], "isError": erreur}}}


def texte(t):
    return {"type": "text", "text": t}


class UsageFiches(unittest.TestCase):
    def test_load_skill_compte_comme_fiche_lue(self):
        r = uf.analyser([msg("user", texte("combien de jeux ?")), msg("assistant", appel("1", "load_skill", name="lister-jeux-installes")),
                         msg("user", resultat("1", "contenu de la fiche")), msg("assistant", texte("Tu as 2 jeux."))], FICHES)
        self.assertEqual(r["lues"], {"lister-jeux-installes"})
        self.assertEqual(r["graves"], [])

    def test_fiche_appelee_comme_outil_meme_avec_une_faute(self):
        r = uf.analyser([msg("user", texte("jeux ?")), msg("assistant", appel("1", "listier-jeux-installes")),
                         msg("user", resultat("1", "Tool 'listier-jeux-installes' is not available")), msg("assistant", texte("2 jeux"))], FICHES)
        self.assertIn("lister-jeux-installes", r["comme_outil"])
        self.assertIn("outil inexistant", r["graves"])

    def test_vrai_outil_pc_localiser_n_est_pas_une_erreur(self):
        r = uf.analyser([msg("user", texte("où est X ?")), msg("assistant", appel("1", "pc__localiser", quoi="X")),
                         msg("user", resultat("1", "C:\\X")), msg("assistant", texte("Dans C:\\X"))], FICHES)
        self.assertEqual(r["comme_outil"], set())

    def test_fiche_imposee_par_oota(self):
        r = uf.analyser([msg("user", texte('Commence par lire la fiche : Get-Content "C:\\Users\\x\\.agents\\skills\\installer-un-projet\\SKILL.md"')),
                         msg("assistant", texte("ok"))], FICHES)
        self.assertEqual(r["imposees"], {"installer-un-projet"})

    def test_session_qui_finit_sur_un_outil_et_boucle(self):
        m = [msg("user", texte("x"))]
        for i in range(3):
            m += [msg("assistant", appel(str(i), "shell", command="Get-Volume")), msg("user", resultat(str(i), "rien"))]
        r = uf.analyser(m, FICHES)
        self.assertIn("boucle", r["graves"])
        self.assertIn("pas de réponse finale", r["graves"])


class EchecsVersBanc(unittest.TestCase):
    def test_demande_extraite_sans_le_rappel_d_oota(self):
        d, ecrit, fiche = eb.demande_et_ecrit([msg("user", texte(
            "Demande de l'utilisateur : combien de jeux j'ai ?\nRéponds UNIQUEMENT à cette demande de l'utilisateur, pas aux anciennes."))])
        self.assertEqual(d, "combien de jeux j'ai ?")
        self.assertFalse(ecrit)

    def test_session_qui_ecrit_n_est_pas_en_lecture_seule(self):
        _, ecrit, _ = eb.demande_et_ecrit([msg("user", texte("x ?")), msg("assistant", appel("1", "shell", command="Set-Content a.txt 1"))])
        self.assertTrue(ecrit)

    def test_droits_admin_comptent_comme_ecriture(self):
        _, ecrit, _ = eb.demande_et_ecrit([msg("user", texte("x ?")), msg("assistant", appel("1", "shell", command="Start-Process x -Verb RunAs"))])
        self.assertTrue(ecrit)

    def test_lecture_2_vers_null_n_est_pas_une_ecriture(self):
        _, ecrit, _ = eb.demande_et_ecrit([msg("user", texte("x ?")), msg("assistant", appel("1", "shell", command="Get-Content a.txt 2>$null"))])
        self.assertFalse(ecrit)

    def test_question_et_action(self):
        self.assertTrue(eb.RE_QUESTION.search("combien de fichiers .ps1 ?"))
        self.assertTrue(eb.RE_ACTION.search("installe VLC sur mon PC"))
        self.assertFalse(eb.RE_ACTION.search("ou sont mes jeux du serpent dans programation ?"))


class Voix(unittest.TestCase):
    def test_mot_de_reveil(self):
        for t in ["OOTA, quelle heure est-il ?", "Oota quelle heure", "Ota, la météo", "Hota, ça va ?", "O.T.A. quelle heure"]:
            self.assertTrue(voix.RE_REVEIL.match(t), t)
        for t in ["Bonjour, il fait beau.", "On parle d'autre chose", "Autant dire non"]:
            self.assertFalse(voix.RE_REVEIL.match(t), t)

    def test_demande_apres_le_reveil(self):
        t = "OOTA, quelle heure est-il ?"
        self.assertEqual(t[voix.RE_REVEIL.match(t).end():], "quelle heure est-il ?")

    def test_fin(self):
        self.assertTrue(voix.RE_FIN.match("au revoir oOTA"))
        self.assertFalse(voix.RE_FIN.match("arrête le serveur du site"))

    def test_texte_pour_la_voix_sans_mise_en_forme(self):
        t = voix.pour_la_voix("**Mon capitaine** 🚀, voir https://exemple.fr\n| a | b |\n# Titre")
        for interdit in ["*", "#", "|", "http", "🚀"]:
            self.assertNotIn(interdit, t)
        self.assertIn("Mon capitaine", t)

    def test_oreille_sans_mot_de_reveil(self):
        # 17/11 : micro ouvert dans la conversation -> la phrase entière est la demande ; « oOTA » dit en tête est enlevé
        self.assertEqual(voix.nettoyer_entendu("Quelle heure est-il ?"), "Quelle heure est-il ?")
        self.assertEqual(voix.nettoyer_entendu("Oota, quelle heure est-il ?"), "quelle heure est-il ?")

    def test_commande_sans_bom(self):
        # 20/11 : PowerShell écrit un BOM avant sa 1re ligne : « ﻿ENREGISTRE » était ignoré (1re commande perdue)
        self.assertEqual(voix.nettoyer_commande("﻿ENREGISTRE\r\n"), "ENREGISTRE")
        self.assertEqual(voix.nettoyer_commande("ï»¿ECOUTE"), "ECOUTE")
        self.assertEqual(voix.nettoyer_commande(" STOP \n"), "STOP")

    def test_voix_d_homme_par_defaut(self):
        # 20/11 (l'utilisateur : « remets la voix, mais un homme ») : tom si elle est installée, siwis seulement en secours
        self.assertTrue(voix.VOIX_HOMME.endswith("fr_FR-tom-medium.onnx"))
        if os.path.exists(voix.VOIX_HOMME):
            self.assertEqual(voix.VOIX, voix.VOIX_HOMME)

    def test_oreille_ignore_le_bruit(self):
        for t in ["", "  ", "Merci.", "Sous-titres réalisés par la communauté d'Amara.org", "Merci d'avoir regardé cette vidéo !",
                  "Euh...", "Musique", "Oota.", "Merci beaucoup d'avoir regardé cette vidéo."]:
            self.assertEqual(voix.nettoyer_entendu(t), "", t)
        self.assertEqual(voix.nettoyer_entendu("Merci beaucoup pour ton aide"), "Merci beaucoup pour ton aide")

    def test_texte_long_coupe(self):
        t = voix.pour_la_voix("Une phrase assez longue pour remplir. " * 60)
        self.assertLessEqual(len(t), 760)
        self.assertTrue(t.endswith("La suite est à l'écran."))


if __name__ == "__main__":
    unittest.main()
