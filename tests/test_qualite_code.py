# -*- coding: utf-8 -*-
"""Contrôles de qualité du code Python d'oOTA, sans IA (20/11/2026, revue complète du projet).

Pourquoi : outils/carnet-commandes.py avait la clé 'partage' deux fois dans son dictionnaire de traduction ;
Python garde la DERNIÈRE sans rien dire, la première était du code mort qu'on croyait actif.
"""
import ast, os, unittest

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)
EXCLUS = {'sauvegardes', 'reconstruction', '__pycache__', 'bac_a_sable', 'tests_web', 'donnees', 'rapports'}


def fichiers_python():
    for racine, dossiers, fichiers in os.walk(PROJET):
        dossiers[:] = [d for d in dossiers if d not in EXCLUS and not d.startswith('.')]
        for f in fichiers:
            if f.endswith('.py'):
                yield os.path.join(racine, f)


class QualiteCode(unittest.TestCase):
    def test_pas_de_cle_en_double_dans_un_dictionnaire(self):
        doubles = []
        for chemin in fichiers_python():
            with open(chemin, encoding='utf-8-sig') as f:
                arbre = ast.parse(f.read(), chemin)
            for noeud in ast.walk(arbre):
                if isinstance(noeud, ast.Dict):
                    vues = set()
                    for cle in noeud.keys:
                        if isinstance(cle, ast.Constant):
                            if cle.value in vues:
                                doubles.append('%s l.%d : %r' % (os.path.relpath(chemin, PROJET), cle.lineno, cle.value))
                            vues.add(cle.value)
        self.assertEqual(doubles, [])


if __name__ == '__main__':
    unittest.main()
