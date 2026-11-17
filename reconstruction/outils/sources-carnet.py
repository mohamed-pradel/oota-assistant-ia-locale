# -*- coding: utf-8 -*-
r"""Sources en plus de tldr pour le carnet de commandes d'oOTA (17/11/2026, idée n°49, demande de l'utilisateur :
« siphonner au maximum » les ressources libres). Chaque source devient connaissances\carnet-sources\<nom>.json.

  python sources-carnet.py --aide-powershell   (1) aide intégrée de PowerShell (Get-Help, exemples officiels)
  python sources-carnet.py --parametres        (2) pages de Paramètres ms-settings: (Microsoft Learn, CC-BY 4.0)
  python sources-carnet.py --depannage         (3) articles de dépannage Windows (MicrosoftDocs/SupportArticles-docs, CC-BY 4.0)
  python sources-carnet.py --adb               (5) documentation adb (developer.android.com, CC-BY 4.0 / Apache 2.0)
  python sources-carnet.py --commandes-windows (8) commandes de Windows : robocopy, powercfg, schtasks… (MicrosoftDocs, CC-BY 4.0)
  python sources-carnet.py --tout

Les fonctions lire_* ne touchent ni au réseau ni au disque : elles transforment un texte en pages (testées dans tests\test_sources.py).
"""
import concurrent.futures, html, importlib.util, json, os, re, subprocess, sys, tempfile, urllib.request

ICI = os.path.dirname(os.path.abspath(__file__))


def carnet():
    spec = importlib.util.spec_from_file_location('carnet_commandes', os.path.join(ICI, 'carnet-commandes.py'))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def telecharger(url, timeout=60):
    req = urllib.request.Request(url, headers={'User-Agent': 'oota-carnet/1.0'})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode('utf-8', errors='replace')


# ---------------------------------------------------------------- (1) aide PowerShell
def lire_aide_powershell(export):
    """export = liste JSON de exporter-aide-powershell.ps1 -> pages du carnet."""
    pages = []
    for p in export:
        ex = [[t or 'Exemple', c] for t, c in p['ex'] if c]
        if ex:
            pages.append({'cle': p['cle'], 'desc': p['desc'], 'ex': ex, 'plateforme': 'powershell', 'en': p.get('module', '')})
    return pages


def source_aide_powershell():
    sortie = os.path.join(tempfile.gettempdir(), 'oota-aide-powershell.json')
    subprocess.run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', os.path.join(ICI, 'exporter-aide-powershell.ps1'),
                    '-Sortie', sortie], check=True)
    with open(sortie, encoding='utf-8-sig') as f:
        export = json.load(f)
    return lire_aide_powershell(export if isinstance(export, list) else [export])


# ---------------------------------------------------------------- (2) pages de Paramètres
# Noms français des catégories (la page Microsoft est en anglais) : aide les mots-clés, le sens est déjà multilingue
CATEGORIES_FR = {'Accounts': 'Comptes', 'Apps': 'Applications', 'Devices': 'Périphériques', 'Ease of access': 'Accessibilité',
                 'Gaming': 'Jeux', 'Network and internet': 'Réseau et Internet', 'Personalization': 'Personnalisation',
                 'Phone': 'Téléphone', 'Privacy': 'Confidentialité', 'Search': 'Recherche', 'Sound': 'Son', 'System': 'Système',
                 'Time and language': 'Heure et langue', 'Update and security': 'Mise à jour et sécurité', 'Control Center': 'Centre de contrôle',
                 'Extras': 'Extras', 'Family Group': 'Famille'}
# Mots français courants des pages les plus demandées (Paramètres de Windows 11 en français)
PAGES_FR = {'network-mobilehotspot': "point d'accès sans fil mobile partage de connexion", 'bluetooth': 'Bluetooth et appareils',
            'sound': 'son volume haut-parleurs micro', 'windowsupdate': 'Windows Update mises à jour', 'display': 'écran affichage luminosité résolution',
            'personalization-background': "arrière-plan fond d'écran", 'printers': 'imprimantes et scanners', 'network-wifi': 'Wi-Fi',
            'network-status': 'état du réseau', 'batterysaver': "économiseur de batterie", 'powersleep': "alimentation et mise en veille",
            'appsfeatures': 'applications installées désinstaller', 'defaultapps': 'applications par défaut', 'startupapps': 'applications au démarrage',
            'storagesense': 'stockage espace disque nettoyage', 'about': 'informations système nom du PC', 'dateandtime': 'date et heure',
            'regionlanguage': 'langue', 'keyboard': 'clavier', 'mousetouchpad': 'souris pavé tactile', 'notifications': 'notifications',
            'nightlight': 'éclairage nocturne', 'colors': 'couleurs mode sombre thème', 'lockscreen': "écran de verrouillage",
            'taskbar': 'barre des tâches', 'privacy-microphone': 'autoriser le micro', 'privacy-webcam': 'autoriser la caméra',
            'windowsdefender': 'sécurité Windows antivirus', 'recovery': 'récupération réinitialiser le PC', 'signinoptions': 'options de connexion code PIN',
            'network-vpn': 'VPN', 'network-airplanemode': 'mode avion', 'network-proxy': 'proxy', 'multitasking': 'multitâche',
            'clipboard': 'presse-papiers', 'remotedesktop': 'Bureau à distance', 'troubleshoot': 'résolution des problèmes dépannage',
            'gaming-gamebar': 'Xbox Game Bar', 'usb': 'USB', 'otherusers': 'autres utilisateurs famille', 'yourinfo': 'vos informations compte'}


def lire_parametres(md):
    pages, categorie = [], ''
    for ligne in md.splitlines():
        m = re.match(r'^###\s+(.+)', ligne)
        if m:
            categorie = m.group(1).strip()
            continue
        m = re.match(r'^\|\s*([^|]+?)\s*\|(.+)\|\s*$', ligne)
        if not m or not categorie or m.group(1).startswith(('Settings page', '-')):
            continue
        nom = re.sub(r'\*|\[|\]\([^)]*\)', '', m.group(1)).strip()
        for uri in re.findall(r'`(ms-settings:[a-z0-9\-]+)`', m.group(2)):
            cle = uri.lower()
            court = cle.split(':', 1)[1]
            fr = PAGES_FR.get(court, '')
            pages.append({'cle': cle, 'plateforme': 'parametres',
                          'desc': f"Paramètres > {CATEGORIES_FR.get(categorie, categorie)} > {nom}" + (f" ({fr})" if fr else ''),
                          'en': f"Settings {categorie} {nom}",
                          'ex': [[f"Ouvrir la page « {nom} » des Paramètres", f"Start-Process '{uri}'"]]})
    vus, uniques = set(), []
    for p in pages:
        if p['cle'] not in vus:
            vus.add(p['cle']); uniques.append(p)
    return uniques


def source_parametres():
    md = telecharger('https://raw.githubusercontent.com/MicrosoftDocs/windows-dev-docs/docs/hub/apps/develop/launch/launch-settings.md')
    return lire_parametres(md)


# ---------------------------------------------------------------- (3) dépannage Windows
# Sujets utiles sur un PC personnel (le reste du dépôt = Active Directory, stratégies de groupe, serveurs…)
SUJETS_DEPANNAGE = ('networking', 'setup-upgrade-and-drivers', 'shell-experience', 'performance', 'windows-security',
                    'installing-updates-features-roles', 'application-management', 'printing', 'user-profiles-and-logon',
                    'backup-and-storage', 'licensing-and-activation', 'windows-troubleshooters', 'system-management-components')
# \b des deux côtés : « rds\b » seul attrapait records, cards, keyboards (bug vu le 17/11 par le test de robocopy)
MOTS_ENTREPRISE = re.compile(r'domain controller|active directory|group policy|\bgpo\b|sccm|configuration manager|intune|server 20|cluster|'
                             r'\brds\b|remote desktop services|wsus|kerberos|ldap|directaccess|branchcache|hyper-v host', re.I)


def lire_article(md, chemin):
    """Article Markdown -> page de dépannage (titre, résumé, commandes trouvées dans les blocs de code) ou None."""
    titre = re.search(r'^title:\s*(.+)$', md, re.M)
    desc = re.search(r'^description:\s*(.+)$', md, re.M)
    if not titre:
        return None
    titre = titre.group(1).strip().strip('"\'')
    desc = (desc.group(1).strip().strip('"\'') if desc else '')
    corps = md.split('---', 2)[-1]
    if len(MOTS_ENTREPRISE.findall(titre + ' ' + desc + ' ' + corps[:3000])) >= 2:
        return None   # article pour les administrateurs d'entreprise
    etapes = []
    for bloc in re.findall(r'```(?:powershell|console|cmd|cmd\.exe|bat|ps|PowerShell)?\s*\n(.*?)```', corps, re.S):
        for l in bloc.splitlines():
            l = re.sub(r'^\s*(PS\s*[A-Z]?:?[^>]*>|[A-Z]:\\[^>]*>)\s*', '', l).strip()
            if (l and not l.startswith(('#', 'rem ', '//')) and len(l) < 200 and re.match(r'^[A-Za-z$&.\\"]', l)
                    and not MOTS_ENTREPRISE.search(l) and l not in etapes):
                etapes.append(l)
    slug = chemin.rsplit('/', 1)[-1][:-3]
    url = 'https://learn.microsoft.com/troubleshoot/windows-client/' + chemin.split('support/windows-client/', 1)[-1][:-3]
    return {'cle': 'depannage:' + slug, 'plateforme': 'depannage', 'desc': f"{titre}. {desc}".strip(),
            'ex': [['Article complet (Microsoft Learn)', url]], 'etapes': etapes[:8]}


def source_depannage():
    arbre = json.loads(subprocess.run(['gh', 'api', 'repos/MicrosoftDocs/SupportArticles-docs/git/trees/main?recursive=1'],
                                      capture_output=True, text=True, encoding='utf-8', check=True).stdout)
    chemins = [t['path'] for t in arbre['tree'] if t['path'].startswith('support/windows-client/') and t['path'].endswith('.md')
               and t['path'].split('/')[2] in SUJETS_DEPANNAGE and not t['path'].endswith(('toc.md', 'index.md'))]
    base = 'https://raw.githubusercontent.com/MicrosoftDocs/SupportArticles-docs/main/'

    def un(c):
        try:
            return lire_article(telecharger(base + c, 30), c)
        except Exception:
            return None
    with concurrent.futures.ThreadPoolExecutor(8) as ex:
        pages = [p for p in ex.map(un, chemins) if p]
    print(f"  dépannage : {len(pages)} articles gardés sur {len(chemins)}")
    return pages


# ---------------------------------------------------------------- (5) adb
def texte_html(h):
    return html.unescape(re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', ' ', h))).strip()


def lire_adb(page):
    """Page HTML developer.android.com/tools/adb -> une page par section (titre, 1re phrase, commandes adb)."""
    morceaux = re.split(r'<h([23])[^>]*>', page)
    pages = []
    for i in range(1, len(morceaux) - 1, 2):
        bloc = morceaux[i + 1]
        fin = bloc.find('</h')
        titre = texte_html(bloc[:fin])
        corps = bloc[fin:]
        cmds = []
        for pre in re.findall(r'<pre[^>]*>(.*?)</pre>', corps, re.S):
            for l in texte_html(pre.replace('\n', '\x00')).split('\x00'):
                l = l.strip()
                if re.match(r'^(adb|\$ adb|pm |am |dpm |screencap|screenrecord|cmd |settings |dumpsys )', l) and len(l) < 200:
                    l = l.lstrip('$ ').strip()
                    if l not in cmds:
                        cmds.append(l)
        para = re.search(r'<p[^>]*>(.*?)</p>', corps, re.S)
        resume = texte_html(para.group(1))[:300] if para else ''
        if cmds and titre:
            slug = re.sub(r'[^a-z0-9]+', '-', titre.lower()).strip('-')
            pages.append({'cle': 'adb:' + slug, 'plateforme': 'adb', 'desc': f"{titre}. {resume}",
                          'ex': [[titre, c] for c in cmds[:6]]})
    return pages


def source_adb():
    return lire_adb(telecharger('https://developer.android.com/tools/adb', 90))


# ---------------------------------------------------------------- (8) commandes Windows (cmd)
# 17/11 (l'utilisateur : « oOTA doit être une vraie bête pour agir sur le PC ») : référence officielle des ~800 commandes de Windows
# (robocopy, powercfg, schtasks, netsh, icacls…) avec les exemples de Microsoft (« To …, type: » + bloc de code).
SERVEUR = re.compile(r'windows server only|\bdfs|\bwds\b|\bnfs\b|\biis\b|\bwins\b|dhcp server|dns server|ad lds|ad ds|'
                     r'remote desktop session host|terminal server|rd session|failover|storage replica|\bfrs\b|ntfrs|wsus|hyper-v', re.I)


def lire_commande_windows(md, chemin):
    """Page Markdown de windows-commands -> page du carnet (nom, rôle, exemples « pour … : commande ») ou None."""
    titre = re.search(r'^title:\s*(.+)$', md, re.M)
    desc = re.search(r'^description:\s*(.+)$', md, re.M)
    if not titre:
        return None
    corps = md.split('---', 2)[-1]
    nom = chemin.rsplit('/', 1)[-1][:-3].lower()
    role = re.search(r'^#\s+.+\n+([^\n#>|`].+)', corps, re.M)
    role = (role.group(1) if role else (desc.group(1) if desc else '')).strip().strip('"\'')
    role = re.sub(r'\[([^\]]+)\]\([^)]*\)|\*\*|`', lambda m: m.group(1) or '', role)
    if SERVEUR.search(titre.group(1) + ' ' + role) or len(MOTS_ENTREPRISE.findall(role + ' ' + corps[:2500])) >= 2:
        return None   # commande de serveur ou d'entreprise
    ex = []
    for phrase, bloc in re.findall(r'([^\n]*)\n+```(?:cmd|console|powershell|bat)?\s*\n(.*?)```', corps, re.S):
        phrase = re.sub(r'\[([^\]]+)\]\([^)]*\)|\*\*|`|\*|_', lambda m: m.group(1) or '', phrase).strip().rstrip(':').strip()
        phrase = re.sub(r',?\s*type$', '', phrase).strip().rstrip(',')
        cmd = next((l.strip() for l in bloc.splitlines() if l.strip() and not l.strip().startswith(('#', 'rem '))), '')
        if (cmd and len(cmd) < 200 and phrase.lower().startswith(('to ', 'for example', 'if you')) and '<' not in cmd
                and not SERVEUR.search(cmd) and [phrase, cmd] not in ex):
            ex.append([phrase[:160], cmd])
    if not ex:
        return None
    # plateforme « cmd » (poids 0,85) : avec le poids de tldr « windows », ses sous-commandes rares (netsh-bridge…) passaient devant (banc 34 -> 35/40)
    return {'cle': nom, 'plateforme': 'cmd', 'desc': role[:300], 'ex': ex[:6],
            'en': 'Windows command ' + titre.group(1).strip().strip('"\'')}


def source_commandes_windows():
    arbre = json.loads(subprocess.run(['gh', 'api', 'repos/MicrosoftDocs/windowsserverdocs/git/trees/main?recursive=1'],
                                      capture_output=True, text=True, encoding='utf-8', check=True).stdout)
    racine = 'WindowsServerDocs/administration/windows-commands/'
    chemins = [t['path'] for t in arbre['tree'] if t['path'].startswith(racine) and t['path'].endswith('.md')
               and '/' not in t['path'][len(racine):] and not t['path'].endswith(('windows-commands.md', 'index.md'))]
    base = 'https://raw.githubusercontent.com/MicrosoftDocs/windowsserverdocs/main/'

    def un(c):
        try:
            return lire_commande_windows(telecharger(base + c, 30), c)
        except Exception:
            return None
    with concurrent.futures.ThreadPoolExecutor(8) as ex:
        pages = [p for p in ex.map(un, chemins) if p]
    print(f"  commandes Windows : {len(pages)} pages gardées sur {len(chemins)}")
    return pages


SOURCES = {
    'aide-powershell': ('Aide intégrée de PowerShell (Get-Help, Microsoft)', source_aide_powershell),
    'commandes-windows': ('Microsoft windows-commands, CC-BY 4.0', source_commandes_windows),
    'parametres': ('Microsoft Learn ms-settings, CC-BY 4.0', source_parametres),
    'depannage': ('Microsoft SupportArticles-docs, CC-BY 4.0', source_depannage),
    'adb': ('Android Developers adb, CC-BY 4.0 / Apache 2.0', source_adb),
}

if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    voulues = [a[2:] for a in sys.argv[1:] if a.startswith('--')]
    if not voulues:
        print(__doc__); sys.exit(0)
    if 'tout' in voulues:
        voulues = list(SOURCES)
    c = carnet()
    for nom in voulues:
        licence, f = SOURCES[nom]
        pages = f()
        n = c.ecrire_source(nom, licence, pages)
        print(f"{nom} : {n} pages écrites ({licence})")
