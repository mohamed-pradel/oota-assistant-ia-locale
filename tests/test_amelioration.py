# -*- coding: utf-8 -*-
"""Tests des scripts d'amélioration (17/11/2026) : tâches confiées à Goose (idée n°2) et exemples de ré-entraînement.
Sans IA, sans réseau, sur des sessions et des parcours fabriqués."""
import importlib.util, json, os, sqlite3, sys, tempfile, unittest

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)


def charger(nom, chemin):
    spec = importlib.util.spec_from_file_location(nom, os.path.join(PROJET, chemin))
    m = importlib.util.module_from_spec(spec)
    sys.modules[nom] = m
    spec.loader.exec_module(m)
    return m


tg = charger('taches_goose', r'amelioration\taches-goose.py')


class TachesGoose(unittest.TestCase):
    def test_demande_debarrassee_de_ce_qu_oota_ajoute(self):
        brut = ("CONTEXTE : derniers échanges, DÉJÀ traités.\nx\n---\nCommence par lire la fiche… Demande de l'utilisateur : "
                "TÂCHE EN COURS, demandée par l'utilisateur à 03:42 : lance mon site oota-v2, je veux le voir Repérage du projet déjà fait (…)\n"
                "Réponds UNIQUEMENT à cette demande")
        self.assertEqual(tg.demande_propre(brut), 'lance mon site oota-v2, je veux le voir')
        self.assertEqual(tg.demande_propre("ferme firefox (oOTA a d'abord essayé l'outil ouvrir_sur_pc)"), 'ferme firefox')

    def test_familles_et_outil_existant(self):
        self.assertEqual(tg.famille('le site oota-v2 ne répond plus, relance-le')[0][:4], 'site')
        self.assertEqual(tg.famille('ferme firefox')[1], 'fermer_programme')
        self.assertEqual(tg.famille('raconte une blague')[0], 'autre')

    def test_plusieurs_sessions_d_une_meme_tache_comptent_ensemble(self):
        t = tg.regrouper([('2026-11-16 01:00', 'lance mon site'), ('2026-11-16 01:05', 'lance mon site'), ('2026-11-16 02:00', 'ferme firefox'), ('x', '/voix')])
        self.assertEqual([(x['demande'], x['sessions']) for x in t], [('lance mon site', 2), ('ferme firefox', 1)])

    def test_lecture_de_sessions_db_sans_le_banc(self):
        d = tempfile.mkdtemp()
        base = os.path.join(d, 'sessions.db')
        c = sqlite3.connect(base)
        c.execute("create table sessions (id text, name text, created_at text)")
        c.execute("create table messages (id integer primary key, session_id text, role text, content_json text)")
        for sid, nom in (('a', 'oota_20261117_1'), ('b', 'banc_disque_1')):
            c.execute("insert into sessions values (?, ?, datetime('now'))", (sid, nom))
            c.execute("insert into messages (session_id, role, content_json) values (?, 'user', ?)", (sid, json.dumps([{'type': 'text', 'text': f'Demande de l\'utilisateur : demande {sid}'}])))
        c.commit(); c.close()
        self.assertEqual([x[1] for x in tg.sessions_oota(30, base)], ['demande a'])


er = charger('exemples_reussis', r'amelioration\exemples-reussis.py')


def parcours(demande, ok=True, incidents=0, juge=True, date='2026-11-17T10:00:00', banc=False):
    return {'date': date, 'demande': demande, 'incidents': incidents, 'banc': banc, 'etapes': [
        {'quoi': 'decision', 'type': 'action', 'fiche': 'mesurer-fichiers'},
        {'quoi': 'outil', 'nom': 'mesurer_fichiers', 'ok': ok, 'params': {'dossier': 'Téléchargements', 'operation': 'compter'}},
        {'quoi': 'juge', 'ok': juge}]}


class ExemplesReussis(unittest.TestCase):
    def test_seules_les_reussites_sures(self):
        p = [parcours('combien de fichiers ?'), parcours('a', ok=False), parcours('b', incidents=1), parcours('c', juge=False),
             parcours('d', date='2026-11-17T11:00:00'), {'date': '2026-11-17T11:02:00', 'demande': "non c'est faux", 'etapes': []}]
        self.assertEqual([x['demande'] for x in er.reussites(p)], ['combien de fichiers ?'])   # « d » suivi d'un reproche 2 min après

    def test_banc_ignore_a_la_lecture(self):
        d = tempfile.mkdtemp(); f = os.path.join(d, 'p.jsonl')
        with open(f, 'w', encoding='utf-8') as h:
            h.write(json.dumps(parcours('x', banc=True)) + '\n' + json.dumps(parcours('y')) + '\n')
        self.assertEqual([x['demande'] for x in er.lire(f)], ['y'])

    def test_format_standard_messages_avec_appel_d_outil(self):
        ex = er.exemples([parcours('combien de fichiers ?')], [{'nom': 'mesurer_fichiers', 'description': 'compte les fichiers'}])
        self.assertEqual([e['sorte'] for e in ex], ['aiguillage', 'outil'])
        o = ex[1]['messages']
        self.assertIn('compte les fichiers', o[0]['content'])
        self.assertEqual(o[1], {'role': 'user', 'content': 'combien de fichiers ?'})
        self.assertEqual(o[2]['tool_calls'][0]['function'], {'name': 'mesurer_fichiers', 'arguments': {'dossier': 'Téléchargements', 'operation': 'compter'}})
        self.assertEqual(json.loads(ex[0]['messages'][2]['content']), {'type': 'action', 'fiche': 'mesurer-fichiers'})


if __name__ == '__main__':
    unittest.main()
