# -*- coding: utf-8 -*-
r"""Catalogue winget d'oOTA (17/11/2026, idée n°49, source 4) : trouver un logiciel par son USAGE, pas seulement par son nom.

`winget search` ne trouve que des noms (« vlc ») : « un lecteur vidéo » ou « retoucher des photos » ne donnent rien.
Source : l'index officiel de winget (https://cdn.winget.microsoft.com/cache/source.msix, dépôt winget-pkgs, licence MIT) :
identifiant, nom, surnom (moniker) et étiquettes de ~16 000 logiciels. Popularité estimée = nombre de versions publiées.

  python catalogue-winget.py --construire          (télécharge l'index, ~22 Mo, puis calcule le sens)
  python catalogue-winget.py "lecteur vidéo"
"""
import base64, importlib.util, json, math, os, re, sqlite3, struct, sys, tempfile, urllib.request, zipfile

ICI = os.path.dirname(os.path.abspath(__file__))
CATALOGUE = os.path.join(ICI, '..', 'connaissances', 'catalogue-winget.json')
SENS = os.path.join(ICI, '..', 'connaissances', 'catalogue-winget-sens.json')
URL = 'https://cdn.winget.microsoft.com/cache/source.msix'

spec = importlib.util.spec_from_file_location('carnet_commandes', os.path.join(ICI, 'carnet-commandes.py'))
cc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cc)

# Usages en français -> étiquettes winget (en anglais)
USAGES = {
    'lecteur': 'player', 'video': 'video media', 'videos': 'video media', 'musique': 'music audio player', 'audio': 'audio',
    'photo': 'photo image', 'photos': 'photo image', 'retoucher': 'image-editor photo-editor editor graphics', 'retouche': 'image-editor photo-editor',
    'dessin': 'drawing paint graphics', 'dessiner': 'drawing paint', 'navigateur': 'browser web-browser', 'internet': 'browser web',
    'traitement': 'office word-processor', 'bureautique': 'office', 'tableur': 'spreadsheet office', 'pdf': 'pdf', 'lire': 'reader viewer player',
    'compresser': 'archive compression zip', 'decompresser': 'archive extract zip', 'zip': 'zip archive', 'rar': 'rar archive',
    'montage': 'video-editor editing', 'enregistrer': 'recorder recording capture', 'ecran': 'screen screenshot capture',
    'capture': 'screenshot capture', 'streaming': 'streaming obs', 'telecharger': 'download downloader', 'torrent': 'torrent bittorrent',
    'mot': 'password', 'passe': 'password manager', 'antivirus': 'antivirus security', 'nettoyer': 'cleaner cleanup',
    'code': 'code editor ide development', 'programmer': 'ide development editor', 'editeur': 'editor', 'texte': 'text editor notepad',
    'jeux': 'game gaming launcher', 'jeu': 'game gaming', 'discussion': 'chat messaging', 'messagerie': 'chat messaging email',
    'mail': 'email mail', 'visio': 'video-conferencing meeting', 'appel': 'voip call meeting', 'traduction': 'translation translator',
    'sauvegarde': 'backup', 'sauvegarder': 'backup sync', 'synchroniser': 'sync cloud', 'disque': 'disk partition', 'cle': 'usb',
    'usb': 'usb bootable', 'virtuelle': 'virtualization virtual-machine', 'machine': 'virtual-machine', 'bureau': 'remote-desktop desktop',
    'distance': 'remote-desktop remote', 'vpn': 'vpn', 'notes': 'notes note-taking', 'gravure': 'burning iso', 'iso': 'iso',
    'convertir': 'converter convert', 'pilote': 'driver', 'son': 'audio sound', 'micro': 'microphone audio', 'clavier': 'keyboard',
    'souris': 'mouse', 'fichiers': 'file-manager files', 'recherche': 'search', 'temperature': 'monitoring hardware temperature',
}


def construire(index_db=None):
    if not index_db:
        dossier = tempfile.mkdtemp()
        msix = os.path.join(dossier, 'source.msix')
        urllib.request.urlretrieve(URL, msix)
        with zipfile.ZipFile(msix) as z:
            z.extract('Public/index.db', dossier)
        index_db = os.path.join(dossier, 'Public', 'index.db')
    db = sqlite3.connect(index_db)
    paquets = {}
    for mid, ident, nom, moniker in db.execute(
            'select m.rowid, i.id, n.name, coalesce(k.moniker, "") from manifest m join ids i on i.rowid = m.id '
            'join names n on n.rowid = m.name left join monikers k on k.rowid = m.moniker'):
        p = paquets.setdefault(ident, {'id': ident, 'nom': nom, 'moniker': moniker, 'tags': set(), 'versions': 0, '_m': []})
        p['versions'] += 1
        p['nom'] = nom
        if moniker:
            p['moniker'] = moniker
        p['_m'].append(mid)
    tags = {}
    for mid, tag in db.execute('select tm.manifest, t.tag from tags_map tm join tags t on t.rowid = tm.tag'):
        tags.setdefault(mid, set()).add(tag.lower())
    liste = []
    for p in paquets.values():
        for mid in p.pop('_m'):
            p['tags'] |= tags.get(mid, set())
        p['tags'] = sorted(p['tags'])[:15]
        liste.append(p)
    os.makedirs(os.path.dirname(CATALOGUE), exist_ok=True)
    with open(CATALOGUE, 'w', encoding='utf-8') as f:
        json.dump({'source': 'winget-pkgs (Microsoft), licence MIT', 'paquets': liste}, f, ensure_ascii=False)
    print(f'Catalogue : {len(liste)} logiciels')
    # Sens : seulement les logiciels avec étiquettes ou plusieurs versions (les autres n'ont presque rien à comparer)
    utiles = [p for p in liste if p['tags'] and p['versions'] >= 2 and not TEST.search(p['id'])]
    vs = {}
    for i in range(0, len(utiles), 64):
        lot = utiles[i:i + 64]
        for p, v in zip(lot, cc.vecteurs([texte(p) for p in lot])):
            vs[p['id']] = compacter(v)
    with open(SENS, 'w', encoding='utf-8') as f:
        json.dump({'modele': cc.MODELE_SENS, 'vecteurs': vs}, f)
    print(f'Sens calculé pour {len(vs)} logiciels')


# Vraie popularité (17/11/2026, idée n°49) : le nombre de versions publiées ne dit pas qui est connu (« lecteur vidéo » donnait
# MPC-HC avant VLC). Les téléchargements de Chocolatey (gestionnaire de paquets Windows, flux public) en sont un vrai signal :
# Chrome 394 millions, VLC des dizaines de millions, un petit lecteur quelques milliers. Les ~3 000 plus téléchargés sont
# rapprochés des logiciels winget par leur nom / surnom / identifiant.
POPULARITE = os.path.join(ICI, '..', 'connaissances', 'popularite-logiciels.json')
URL_CHOCO = ("https://community.chocolatey.org/api/v2/Packages()?$filter=IsLatestVersion&$orderby=DownloadCount%20desc"
             "&$select=Id,Title,DownloadCount&$top=40")


POIDS_POPULARITE = float(os.environ.get('CATALOGUE_POIDS_POPULARITE', '0.3'))

# Banc (--banc) : usages en français courant -> logiciels qu'un humain citerait d'abord (au moins un dans les 3 premiers)
BANC = [
    ('lecteur vidéo', ['VideoLAN.VLC']), ('retoucher des photos', ['GIMP.GIMP', 'GIMP.GIMP.3', 'Adobe.Photoshop', 'dotPDN.PaintDotNet', 'darktable.darktable', 'Krita.Krita']),
    ('navigateur internet', ['Google.Chrome', 'Mozilla.Firefox', 'Brave.Brave', 'Opera.Opera']), ('compresser en zip', ['7zip.7zip', 'RARLab.WinRAR', 'Giorgiotani.Peazip']),
    ('traitement de texte', ['TheDocumentFoundation.LibreOffice', 'Microsoft.Office', 'ONLYOFFICE.DesktopEditors']),
    ('montage vidéo', ['Meltytech.Shotcut', 'OpenShot.OpenShot', 'BlackmagicDesign.DaVinciResolve', 'KDE.Kdenlive']),
    ('enregistrer mon écran', ['OBSProject.OBSStudio', 'ShareX.ShareX']), ('lire un pdf', ['Adobe.Acrobat.Reader.64-bit', 'Adobe.Acrobat.Reader.32-bit', 'SumatraPDF.SumatraPDF', 'Foxit.FoxitReader']),
    ('gestionnaire de mots de passe', ['DominikReichl.KeePass', 'Bitwarden.Bitwarden', 'KeePassXCTeam.KeePassXC']),
    ('éditeur de code', ['Microsoft.VisualStudioCode', 'Notepad++.Notepad++', 'SublimeHQ.SublimeText.4']), ('dessiner', ['KDE.Krita', 'Krita.Krita', 'Inkscape.Inkscape', 'GIMP.GIMP']),
    ('télécharger des torrents', ['qBittorrent.qBittorrent', 'Transmission.Transmission']), ('capture d\'écran', ['ShareX.ShareX', 'Greenshot.Greenshot']),
    ('machine virtuelle', ['Oracle.VirtualBox', 'VMware.WorkstationPlayer', 'VMware.WorkstationPro']), ('bureau à distance', ['AnyDesk.AnyDesk', 'TeamViewer.TeamViewer', 'RustDesk.RustDesk', 'Microsoft.RemoteDesktopClient']),
    ('lecteur de musique', ['VideoLAN.VLC', 'AIMP.AIMP', 'PeterPawlowski.foobar2000', 'MusicBee.MusicBee', 'Spotify.Spotify']),
    ('discuter avec mes amis', ['Discord.Discord', 'Telegram.TelegramDesktop', 'WhatsApp.WhatsApp']), ('éditer de l\'audio', ['Audacity.Audacity']),
]


def cle(t):
    """« VLC media player », « vlc.install », « VideoLAN.VLC » -> clés comparables."""
    t = cc.sans_accents(t or '').lower()
    t = re.sub(r'\.(install|portable|app|commandline)$', '', t)
    return re.sub(r'[^a-z0-9]+', '', t)


def cles_winget(p):
    ks = {cle(p['nom']), cle(p['moniker']), cle(p['id']), cle(p['id'].split('.', 1)[-1])}
    nom = cc.sans_accents(p['nom']).lower()
    ks.add(cle(re.sub(r'\b(media player|player|for windows|desktop|x64|64-bit)\b', '', nom)))
    return {k for k in ks if len(k) >= 3}


def telecharger_popularite(nb=3000):
    """Les nb logiciels les plus téléchargés sur Chocolatey (40 par page, ~2 min)."""
    import xml.etree.ElementTree as ET
    ns = {'a': 'http://www.w3.org/2005/Atom', 'm': 'http://schemas.microsoft.com/ado/2007/08/dataservices/metadata',
          'd': 'http://schemas.microsoft.com/ado/2007/08/dataservices'}
    url, liste = URL_CHOCO, []
    while url and len(liste) < nb:
        req = urllib.request.Request(url, headers={'User-Agent': 'oota-catalogue/1.0'})
        racine = ET.fromstring(urllib.request.urlopen(req, timeout=90).read())
        for e in racine.findall('a:entry', ns):
            ident = e.findtext('a:title', '', ns)
            pr = e.find('m:properties', ns)
            titre = pr.findtext('d:Title', '', ns) if pr is not None else ''
            dl = int(pr.findtext('d:DownloadCount', '0', ns) or 0) if pr is not None else 0
            liste.append({'id': ident, 'titre': titre, 'telechargements': dl})
        suivant = [l.get('href') for l in racine.findall('a:link', ns) if l.get('rel') == 'next']
        url = suivant[0] if suivant else None
    with open(POPULARITE, 'w', encoding='utf-8') as f:
        json.dump({'source': 'community.chocolatey.org (téléchargements, flux public)', 'paquets': liste}, f, ensure_ascii=False)
    print(f'Popularité : {len(liste)} logiciels (le dernier : {liste[-1]["telechargements"]} téléchargements)')
    return liste


def ajouter_popularite(catalogue, populaires):
    """Met « telechargements » sur chaque logiciel winget qui correspond à un logiciel Chocolatey (le plus téléchargé gagne)."""
    par_cle = {}
    for c in populaires:
        for k in (cle(c['id']), cle(c['titre'])):
            if len(k) >= 3 and c['telechargements'] > par_cle.get(k, 0):
                par_cle[k] = c['telechargements']
    n = 0
    for p in catalogue:
        dl = max((par_cle.get(k, 0) for k in cles_winget(p)), default=0)
        if dl:
            p['telechargements'] = dl
            n += 1
        else:
            p.pop('telechargements', None)
    return n


# Versions de test : jamais proposées sauf si on les demande (« Brave Nightly » passait devant Brave : beaucoup de versions publiées)
TEST = re.compile(r'\.(nightly|beta|preview|dev|canary|insiders?|alpha|rc|daily|snapshot|ptb|test)\b', re.I)


def compacter(v):
    """Vecteur -> texte base64 en demi-précision (84 Mo -> ~20 Mo pour le catalogue ; écart de cosinus < 0,001)."""
    return base64.b64encode(struct.pack(f'{len(v)}e', *v)).decode()


def decompacter(s):
    b = base64.b64decode(s)
    return struct.unpack(f'{len(b) // 2}e', b)


def texte(p):
    return f"{p['nom']} ({p['moniker']}) : {' '.join(p['tags'])}"


def mots_requete(question):
    q = cc.mots(question)
    groupes = []
    for m in q:
        if m in ('logiciel', 'logiciels', 'programme', 'application', 'appli', 'app', 'installer', 'installe', 'pour', 'bon', 'meilleur', 'gratuit', 'veux', 'un', 'une'):
            continue
        groupes.append([m] + USAGES.get(m, USAGES.get(m.rstrip('s'), '')).split())
    return groupes


def chercher(question, nb=5, catalogue=None, vecteurs_sens=None):
    if catalogue is None:
        with open(CATALOGUE, encoding='utf-8') as f:
            catalogue = json.load(f)['paquets']
    groupes = mots_requete(question)
    if not groupes:
        return []
    proche = {}
    if vecteurs_sens is None:
        try:
            with open(SENS, encoding='utf-8') as f:
                vecteurs_sens = json.load(f)['vecteurs']
            vq = cc.vecteurs([question])[0]
            proche = {k: cc.cosinus(vq, decompacter(v)) for k, v in vecteurs_sens.items()}
        except Exception:
            proche = {}
    else:
        proche = vecteurs_sens   # tests : scores de sens imposés
    test_voulu = bool(re.search(r'nightly|beta|preview|canary|insider|alpha|dev\b', question, re.I))
    resultats = []
    for p in catalogue:
        if TEST.search(p['id']) and not test_voulu:
            continue
        nom = cc.sans_accents(p['nom'])
        champs = set(re.findall(r'[a-z0-9]+', nom + ' ' + p['moniker'].lower() + ' ' + p['id'].lower())) | set(p['tags']) | \
            {x for t in p['tags'] for x in t.split('-')}
        touches = 0
        score = 0.0
        for g in groupes:
            best = 0.0
            for i, m in enumerate(g):
                if m == p['moniker'].lower() or m == nom:
                    best = max(best, 3.0)
                elif m in champs:
                    best = max(best, 1.0 if i == 0 else 0.8)
            score += best
            touches += best > 0
        mc = (score / len(groupes)) * (touches / len(groupes)) if touches else 0.0
        c = proche.get(p['id'], 0.0)
        s = max(0.0, c - 0.3) / 0.7 if c else 0.0
        total = 0.5 * min(mc, 1.0) + 0.5 * s
        # Nom ou surnom exact (« vlc », « gimp ») : c'est CE logiciel qu'on veut, pas ceux qui le citent dans leurs étiquettes
        if any(m[0] in (p['moniker'].lower(), nom) for m in groupes) and len(groupes) == 1:
            total += 1.0
        if total <= 0.05:
            continue
        # Popularité : beaucoup de versions publiées = logiciel suivi et connu (VLC, GIMP…), pas un projet abandonné
        total *= 1 + 0.15 * math.log1p(min(p['versions'], 200))
        if p.get('telechargements'):   # vraie popularité (Chocolatey) : 10 000 -> x1,4 ; 1 million -> x2 ; 100 millions -> x2,6
            total *= 1 + POIDS_POPULARITE * max(0.0, math.log10(p['telechargements']) - 2.7)
        if p['moniker']:   # surnom officiel (« vlc », « gimp ») : winget n'en donne qu'aux logiciels connus (6 000 sur 16 000)
            total *= 1.25
        resultats.append((total, p))
    resultats.sort(key=lambda r: -r[0])
    return [p for _, p in resultats[:nb]]


def formater(question, trouves):
    if not trouves:
        return f"Rien dans le catalogue winget pour « {question} ». Essaie un nom de logiciel (installer.ps1 -Rechercher <nom>) ou cherche sur Internet."
    lignes = [f"Logiciels possibles pour « {question} » (catalogue winget, du plus suivi au moins suivi) :"]
    for p in trouves:
        lignes.append(f"- {p['nom']} : identifiant {p['id']}" + (f" ({', '.join(p['tags'][:5])})" if p['tags'] else ''))
    lignes.append("Étape suivante : choisis celui qui correspond à la demande, puis installer.ps1 -Verifier \"<identifiant>\" et -Installer \"<identifiant>\".")
    return '\n'.join(lignes)


if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    if len(sys.argv) >= 2 and sys.argv[1] == '--construire':
        construire(sys.argv[2] if len(sys.argv) > 2 else None)
    elif len(sys.argv) >= 2 and sys.argv[1] == '--popularite':
        # --popularite : télécharge (ou relit avec --sans-telecharger) puis l'écrit dans le catalogue
        if '--sans-telecharger' in sys.argv and os.path.exists(POPULARITE):
            with open(POPULARITE, encoding='utf-8') as f:
                pop = json.load(f)['paquets']
        else:
            pop = telecharger_popularite()
        with open(CATALOGUE, encoding='utf-8') as f:
            cat = json.load(f)
        n = ajouter_popularite(cat['paquets'], pop)
        cat['popularite'] = 'téléchargements Chocolatey (community.chocolatey.org)'
        with open(CATALOGUE, 'w', encoding='utf-8') as f:
            json.dump(cat, f, ensure_ascii=False)
        print(f'{n} logiciels winget ont maintenant leur nombre de téléchargements')
    elif len(sys.argv) >= 2 and sys.argv[1] == '--banc':
        with open(CATALOGUE, encoding='utf-8') as f:
            cat = json.load(f)['paquets']
        with open(SENS, encoding='utf-8') as f:
            vs = json.load(f)['vecteurs']
        top1 = top3 = 0
        for q, attendus in BANC:
            vq = cc.vecteurs([q])[0]
            proche = {k: cc.cosinus(vq, decompacter(v)) for k, v in vs.items()}
            ids = [p['id'] for p in chercher(q, 3, cat, proche)]
            bon1 = bool(ids) and ids[0] in attendus
            bon3 = any(i in attendus for i in ids)
            top1 += bon1; top3 += bon3
            print(f"{'OK ' if bon3 else 'RATÉ'} {q} -> {', '.join(ids)}")
        print(f'top 1 : {top1}/{len(BANC)}   top 3 : {top3}/{len(BANC)}   (poids popularité {POIDS_POPULARITE})')
    elif len(sys.argv) >= 2:
        q = ' '.join(sys.argv[1:])
        print(formater(q, chercher(q)))
    else:
        print(__doc__)
