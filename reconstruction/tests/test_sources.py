# -*- coding: utf-8 -*-
"""Tests des sources en plus du carnet de commandes (17/11/2026, idée n°49) : sans réseau, sans IA.
Les fonctions lire_* reçoivent un petit morceau de la vraie page et doivent en tirer les bonnes pages du carnet."""
import importlib.util, json, os, sys, tempfile, unittest

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)


def charger(nom, chemin):
    spec = importlib.util.spec_from_file_location(nom, os.path.join(PROJET, chemin))
    m = importlib.util.module_from_spec(spec)
    sys.modules[nom] = m
    spec.loader.exec_module(m)
    return m


src = charger('sources_carnet', r'outils\sources-carnet.py')
cc = charger('carnet_commandes', r'outils\carnet-commandes.py')

PARAMETRES_MD = """## ms-settings: URI scheme reference
### Network and internet

|Settings page| URI |
|-------------|-----|
| Mobile hotspot | `ms-settings:network-mobilehotspot` |
| Wi-Fi | `ms-settings:network-wifi` (only available if the device has a Wi-Fi adapter)<br>`ms-settings:network-wifisettings` |

### Accounts
| Sign-in options | `ms-settings:signinoptions` |
| Sign-in options | `ms-settings:signinoptions` |
"""

ARTICLE_MAISON = """---
title: Can't play audio in a system with DisplayPort
description: Resolves an issue that occurs when you play audio through HDMI.
---
# Symptoms
Run this command:
```powershell
PS C:\\> Get-PnpDevice -Class AudioEndpoint
# un commentaire
Restart-Service Audiosrv
```
"""

ARTICLE_ENTREPRISE = """---
title: Group Policy fails on domain controller
description: Active Directory replication and group policy issue.
---
Check the domain controller and the group policy objects.
"""

ADB_HTML = """<h2 id="screencap">Take a screenshot</h2><p>The <code>screencap</code> command is a shell utility.</p>
<pre class="devsite-click-to-copy">adb shell screencap /sdcard/screen.png</pre>
<h2 id="stopping">Stop the adb server</h2><p>In some cases, you might need to stop the server.</p>
<pre>adb kill-server
$ adb start-server</pre>
<h2>Section sans commande</h2><p>Rien ici.</p>"""


class Parametres(unittest.TestCase):
    def test_une_page_par_adresse_sans_doublon(self):
        p = src.lire_parametres(PARAMETRES_MD)
        cles = [x['cle'] for x in p]
        self.assertEqual(cles, ['ms-settings:network-mobilehotspot', 'ms-settings:network-wifi', 'ms-settings:network-wifisettings', 'ms-settings:signinoptions'])

    def test_nom_francais_et_commande_qui_ouvre_la_page(self):
        p = src.lire_parametres(PARAMETRES_MD)[0]
        self.assertIn("point d'accès", p['desc'])
        self.assertIn('Réseau et Internet', p['desc'])
        self.assertEqual(p['ex'][0][1], "Start-Process 'ms-settings:network-mobilehotspot'")
        self.assertEqual(p['plateforme'], 'parametres')


class Depannage(unittest.TestCase):
    def test_article_utile_garde_avec_ses_commandes(self):
        p = src.lire_article(ARTICLE_MAISON, 'support/windows-client/shell-experience/errors-play-audio-displayport-hdmi-monitor.md')
        self.assertEqual(p['cle'], 'depannage:errors-play-audio-displayport-hdmi-monitor')
        self.assertEqual(p['etapes'], ['Get-PnpDevice -Class AudioEndpoint', 'Restart-Service Audiosrv'])   # invite « PS C:\\> » et commentaire retirés
        self.assertIn('learn.microsoft.com/troubleshoot/windows-client/shell-experience/', p['ex'][0][1])

    def test_article_pour_administrateurs_ecarte(self):
        self.assertIsNone(src.lire_article(ARTICLE_ENTREPRISE, 'support/windows-client/group-policy/x.md'))

    def test_article_sans_titre_ecarte(self):
        self.assertIsNone(src.lire_article('pas de frontmatter', 'support/windows-client/networking/x.md'))


class Adb(unittest.TestCase):
    def test_sections_avec_commandes_seulement(self):
        p = src.lire_adb(ADB_HTML)
        self.assertEqual([x['cle'] for x in p], ['adb:take-a-screenshot', 'adb:stop-the-adb-server'])
        self.assertEqual(p[0]['ex'][0][1], 'adb shell screencap /sdcard/screen.png')
        self.assertEqual([e[1] for e in p[1]['ex']], ['adb kill-server', 'adb start-server'])   # « $ » retiré


COMMANDE_MD = """---
title: Robocopy
description: Reference article for the robocopy command.
---

# robocopy

Copies file data from one location to another.

## Syntax

```cmd
robocopy <source> <destination> [<file>[ ...]] [<options>]
```

## Examples

To mirror the **Records** folder to the "Backup" folder on drive "D", type:

```cmd
robocopy C:\\Records D:\\Backup /MIR /R:2
```
"""


class CommandesWindows(unittest.TestCase):
    def test_role_et_exemples_sans_la_syntaxe(self):
        p = src.lire_commande_windows(COMMANDE_MD, 'WindowsServerDocs/administration/windows-commands/robocopy.md')
        self.assertEqual(p['cle'], 'robocopy')
        self.assertEqual(p['desc'], 'Copies file data from one location to another.')
        self.assertEqual(p['ex'], [['To mirror the Records folder to the "Backup" folder on drive "D"', 'robocopy C:\\Records D:\\Backup /MIR /R:2']])
        self.assertEqual(p['plateforme'], 'cmd')

    def test_mots_ordinaires_pas_pris_pour_entreprise(self):
        self.assertEqual(src.MOTS_ENTREPRISE.findall('Records keyboards cards'), [])   # « rds\b » les attrapait
        self.assertEqual(len(src.MOTS_ENTREPRISE.findall('RDS and the GPO')), 2)

    def test_commande_de_serveur_ecartee(self):
        md = COMMANDE_MD.replace('Copies file data from one location to another.', 'Manages the DHCP server role.')
        self.assertIsNone(src.lire_commande_windows(md, 'x/dhcp.md'))

    def test_page_sans_exemple_ecartee(self):
        self.assertIsNone(src.lire_commande_windows(COMMANDE_MD.split('## Examples')[0], 'x/robocopy.md'))


class AidePowershell(unittest.TestCase):
    def test_exemples_vides_ignores(self):
        p = src.lire_aide_powershell([{'cle': 'stop-process', 'desc': 'Stops processes.', 'module': 'Microsoft.PowerShell.Management',
                                       'ex': [['Stop notepad', 'Stop-Process -Name notepad'], ['vide', '']]},
                                      {'cle': 'get-rien', 'desc': 'x', 'ex': [['t', '']]}])
        self.assertEqual(len(p), 1)
        self.assertEqual(p[0]['ex'], [['Stop notepad', 'Stop-Process -Name notepad']])
        self.assertEqual(p[0]['plateforme'], 'powershell')


class CarnetPlusieursSources(unittest.TestCase):
    def test_panne_ou_action(self):
        for q in ("le son ne marche plus", "windows update échoue", "mon wifi se déconnecte", "le pc est lent", "écran bleu au démarrage"):
            self.assertTrue(cc.est_probleme(q), q)
        for q in ("éteindre l'ordinateur dans une heure", "ouvrir les réglages du son", "voir mon adresse ip", "installer vlc"):
            self.assertFalse(cc.est_probleme(q), q)

    def test_expressions_et_pluriels(self):
        # 17/11 (n°49) : « droits d'accès » = permissions, « point d'accès » = hotspot ; « accès » seul n'est plus « hotspot »
        self.assertEqual(cc.mots(cc.expressions("changer les droits d'accès d'un dossier")), ['changer', 'droits', 'dossier'])
        self.assertIn('hotspot', cc.mots(cc.expressions("ouvrir le point d'accès mobile")))
        self.assertNotIn('hotspot', cc.SYNONYMES['acces'])
        # « Displays » dans la page répond à « display » de la question ; « access » et « class » gardés tels quels
        self.assertEqual(cc.avec_singuliers({'displays', 'access', 'os'}), {'displays', 'display', 'access', 'os'})

    def test_ecriture_sms_et_fautes_remises_au_propre(self):
        # 20/11 (idée n°53) : « c koi mon adress ip » -> 10/36 seulement en 1er ; la question est remise au propre avant la recherche
        n = cc.normaliser
        self.assertEqual(n('c koi mon adress ip'), "c'est quoi mon adresse ip")
        self.assertEqual(n("redemare l'ordi"), "redemarrer l'ordinateur")              # faute de frappe + mot familier
        self.assertEqual(n('comment je vire une appli de mon tel'), 'comment je supprime une application de mon telephone')
        self.assertEqual(n('eteint le pc ds 1h'), 'eteint le pc dans 1h')               # forme conjuguée gardée telle quelle…
        self.assertIn('shutdown', cc.SYNONYMES[cc.FORMES['eteint']])                    # …mais elle a le sens du verbe
        self.assertEqual(n('lister les fichier dun dossier'), "lister les fichier d'un dossier")   # apostrophe oubliée
        self.assertEqual(n('instaler vlc'), 'installer vlc')

    def test_vocabulaire_du_metier(self):
        # 20/11 (idée n°55) : mots techniques absents (formater, arborescence, veille prolongée…) ; banc vocabulaire top 1 11 -> 22/30
        e = lambda q: cc.mots(cc.expressions(cc.normaliser(q)))
        for mot in ('formater', 'arborescence', 'defragmenter', 'chiffrer', 'fuseau', 'routage', 'hibernation', 'corrompu'):
            self.assertIn(mot, cc.SYNONYMES)
        self.assertIn('hibernation', e('mettre le pc en veille prolongé'))        # accord oublié accepté
        self.assertNotIn('branche', e('voir les périphériques branchés'))          # pas une branche git
        self.assertIn('key', e('exporter une clé du registre'))                    # pas une clé USB
        self.assertIn('mount', e('monter un lecteur réseau'))                      # pas monter le son
        self.assertIn('scheduled', e('voir les tache planifié'))                   # pas un programme

    def test_normalisation_ne_casse_pas_une_question_propre(self):
        n = cc.normaliser
        self.assertEqual(n('voir les cartes réseau'), 'voir les cartes réseau')         # accents gardés (recherche par le sens)
        self.assertEqual(n('quels programmes tournent'), 'quels programmes tournent')   # un pluriel n'est pas une faute
        self.assertEqual(n('liberer de la place sur le disque c'), 'liberer de la place sur le disque c')   # « c » = le disque
        self.assertEqual(n('voir les applications du store installées'), 'voir les applications du store installées')
        self.assertEqual(n('ouvrir chrome'), 'ouvrir chrome')                          # nom inconnu sans mot proche : pas touché
        self.assertNotIn('installees', cc.FORMES)                                       # un participe-adjectif n'est pas le verbe

    def test_tldr_prioritaire_et_source_ajoutee(self):
        dossier = tempfile.mkdtemp()
        ancien_carnet, anciennes_sources = cc.CARNET, cc.SOURCES
        try:
            cc.CARNET = os.path.join(dossier, 'carnet.json')
            cc.SOURCES = os.path.join(dossier, 'sources')
            with open(cc.CARNET, 'w', encoding='utf-8') as f:
                json.dump({'source': 'tldr-pages, CC-BY 4.0', 'pages': [{'cle': 'shutdown', 'desc': 'Éteint le PC', 'ex': [], 'plateforme': 'windows'}]}, f)
            cc.ecrire_source('essai', 'Essai, MIT', [{'cle': 'Shutdown', 'desc': 'doublon', 'ex': [], 'plateforme': 'powershell'},
                                                     {'cle': 'stop-computer', 'desc': 'Stops the computer', 'ex': [], 'plateforme': 'powershell'}], sens=False)
            pages, sens = cc.charger_tout()
            self.assertEqual([p['cle'] for p in pages], ['shutdown', 'stop-computer'])
            self.assertEqual(pages[0]['desc'], 'Éteint le PC')   # le doublon de la source n'écrase pas tldr
            self.assertTrue(pages[1]['_source'].startswith('Essai'))
            self.assertEqual(len(sens), 2)
        finally:
            cc.CARNET, cc.SOURCES = ancien_carnet, anciennes_sources


cw = charger('catalogue_winget', r'outils\catalogue-winget.py')
CATALOGUE = [
    {'id': 'VideoLAN.VLC', 'nom': 'VLC media player', 'moniker': 'vlc', 'tags': ['media-player', 'video', 'video-player'], 'versions': 15},
    {'id': 'Truc.Lecteur', 'nom': 'Truc', 'moniker': '', 'tags': ['player', 'video', 'vlc'], 'versions': 2},
    {'id': 'Brave.Brave.Nightly', 'nom': 'Brave Nightly', 'moniker': 'brave-nightly', 'tags': ['browser', 'web'], 'versions': 900},
    {'id': 'Brave.Brave', 'nom': 'Brave', 'moniker': '', 'tags': ['browser', 'web'], 'versions': 170},
    {'id': '7zip.7zip', 'nom': '7-Zip', 'moniker': '7zip', 'tags': ['archive', 'compress', 'zip'], 'versions': 24},
]


class CatalogueWinget(unittest.TestCase):
    def ids(self, q, sens=None):
        return [p['id'] for p in cw.chercher(q, 5, CATALOGUE, sens or {})]

    def test_nom_exact_passe_devant_ceux_qui_le_citent(self):
        self.assertEqual(self.ids('vlc')[0], 'VideoLAN.VLC')

    def test_usage_en_francais(self):
        self.assertEqual(self.ids('lecteur vidéo')[:2], ['VideoLAN.VLC', 'Truc.Lecteur'])
        self.assertEqual(self.ids('compresser en zip')[0], '7zip.7zip')

    def test_versions_de_test_ecartees_sauf_si_demandees(self):
        self.assertEqual(self.ids('navigateur internet'), ['Brave.Brave'])
        self.assertIn('Brave.Brave.Nightly', self.ids('navigateur nightly'))

    def test_popularite_rapprochee_par_le_nom(self):
        cat = [dict(p) for p in CATALOGUE] + [{'id': 'clsid2.mpc-hc', 'nom': 'MPC-HC', 'moniker': 'mpc-hc', 'tags': ['player', 'video'], 'versions': 80}]
        pop = [{'id': 'vlc', 'titre': 'VLC media player', 'telechargements': 22000000},
               {'id': 'mpc-hc', 'titre': 'MPC-HC', 'telechargements': 140000},
               {'id': '7zip.install', 'titre': '7-Zip (Install)', 'telechargements': 45000000}]
        self.assertEqual(cw.ajouter_popularite(cat, pop), 3)
        par_id = {p['id']: p.get('telechargements') for p in cat}
        self.assertEqual(par_id['VideoLAN.VLC'], 22000000)
        self.assertEqual(par_id['7zip.7zip'], 45000000)   # « 7zip.install » -> 7zip
        self.assertIsNone(par_id['Truc.Lecteur'])

    def test_logiciel_tres_telecharge_passe_devant(self):
        # 17/11 : « lecteur vidéo » donnait MPC-HC (80 versions publiées) avant VLC ; avec les téléchargements, VLC d'abord
        cat = [dict(p) for p in CATALOGUE if p['id'] != 'Truc.Lecteur'] + [
            {'id': 'clsid2.mpc-hc', 'nom': 'MPC-HC', 'moniker': 'mpc-hc', 'tags': ['media-player', 'video', 'video-player'], 'versions': 80}]
        cat[0]['versions'] = 15
        sans = [p['id'] for p in cw.chercher('lecteur vidéo', 2, cat, {})]
        self.assertEqual(sans[0], 'clsid2.mpc-hc')
        cw.ajouter_popularite(cat, [{'id': 'vlc', 'titre': 'VLC media player', 'telechargements': 22000000},
                                    {'id': 'mpc-hc', 'titre': 'MPC-HC', 'telechargements': 140000}])
        self.assertEqual(cw.chercher('lecteur vidéo', 2, cat, {})[0]['id'], 'VideoLAN.VLC')

    def test_mots_inutiles_seuls_rien(self):
        self.assertEqual(self.ids('installer un logiciel'), [])
        self.assertIn('Rien dans le catalogue', cw.formater('installer un logiciel', []))

    def test_vecteur_compacte_garde_le_sens(self):
        v = [0.1, -0.25, 0.5, 0.0]
        self.assertTrue(all(abs(a - b) < 1e-3 for a, b in zip(cw.decompacter(cw.compacter(v)), v)))


wk = charger('wikipedia_oota', r'outils\wikipedia.py')


class WikipediaHorsLigne(unittest.TestCase):
    def test_mots_de_la_question_retires(self):
        self.assertEqual(wk.mots_cles('qui est Marie Curie ?'), 'Marie Curie')
        self.assertEqual(wk.mots_cles("c'est quoi un photon"), 'photon')   # « c'est » cassait la recherche (essai du 17/11)
        self.assertEqual(wk.mots_cles("capitale de l'Australie"), 'capitale Australie')

    def test_titre_legende_et_prononciation_retires(self):
        t = wk.sans_doublons("Albert Einstein\nAlbert Einstein en 1947.\nAlbert Einstein (prononcé en allemand [ ˈ a l b ɐ t ] ), né le 14 mars 1879.", 'Albert Einstein')
        self.assertEqual(t, 'Albert Einstein, né le 14 mars 1879.')

    def test_legende_collee_au_titre_et_phonetique_retirees(self):
        t = wk.sans_doublons("Tour Eiffel Le Champ-de-Mars au premier plan. Localisation sur la carte de France\n"
                             "La tour Eiffel [tuʁɛfɛl] est une tour de 330 m.", 'Tour Eiffel')
        self.assertEqual(t, 'La tour Eiffel est une tour de 330 m.')

    def test_html_nettoye_et_coupe_a_la_phrase(self):
        t = wk.nettoyer_html('<p>Une phrase.<sup>[1]</sup></p><table><tr><td>infobox</td></tr></table><p>' + 'Deux. ' * 300 + '</p>', 100)
        self.assertNotIn('infobox', t)
        self.assertNotIn('[1]', t)
        self.assertTrue(t.endswith('.') and len(t) <= 100)

    def test_fichier_en_cours_de_telechargement_comme_pas_installe(self):
        try:
            import libzim  # noqa: F401
        except ImportError:
            self.skipTest('libzim absente')
        dossier, ancien = tempfile.mkdtemp(), wk.DOSSIER
        try:
            wk.DOSSIER = dossier
            with open(os.path.join(dossier, 'wikipedia_fr_all_mini_2026-11.zim'), 'wb') as f:
                f.write(b'ZIM incomplet' * 100)
            self.assertIsNone(wk.chercher('Marie Curie'))   # jamais une erreur transmise comme des faits
        finally:
            wk.DOSSIER = ancien

    def test_formater(self):
        self.assertIn("n'est pas installé", wk.formater('x', None))
        self.assertIn('Rien dans Wikipédia', wk.formater('x', []))
        self.assertIn('## Photon', wk.formater('x', [('Photon', 'Le photon est une particule.')]))


if __name__ == '__main__':
    unittest.main()
