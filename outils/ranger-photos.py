# -*- coding: utf-8 -*-
r"""Ranger des photos et vidéos dans une COPIE triée par date, contexte et lieu (17/11/2026).

Demande de l'utilisateur : « oOTA doit savoir faire le tri de mes images » (le 17/11, Claude a trié « photo du passé » :
19 520 fichiers -> 6 958 rangés, 7 034 doublons, original intact). Ce script reprend cette méthode pour TOUT dossier.

  python -E -P ranger-photos.py simuler "C:\dossier\photos"          lecture seule : le plan, rien n'est copié
  python -E -P ranger-photos.py copier  "C:\dossier\photos"          copie dans « <dossier> - TRIÉES »
  python -E -P ranger-photos.py copier  "C:\photos" --vers "D:\tri"  copie ailleurs

Règles sûres : l'original n'est JAMAIS modifié (lecture et copie seulement, pas de déplacement, pas de suppression) ;
le dossier trié doit être nouveau (ou vide) et hors de l'original ; la place libre est vérifiée avant de copier.

Classement :
  1 - Photos et videos perso\<année>\<AAAA-MM Mois - contexte - lieu>\<AAAA-MM-JJ hhmmss - nom d'origine>
  2 - Photos perso sans date\<contexte>
  3 - Images internet et telechargements\<dossier d'origine>   (pas d'appareil photo, petite image, page web enregistrée…)
  4 - Videos telechargees
  index - origine vers nouveau.csv  (pour chaque fichier : d'où il vient, où il est)
Date : celle de l'appareil photo (EXIF), sinon celle écrite dans le nom (IMG_20170914_153022, WhatsApp IMG-20170914-WA0001),
sinon pour une vidéo la date du fichier. Lieu : GPS de la photo -> ville la plus proche (liste GeoNames hors ligne,
CC-BY 4.0, connaissances\villes.json ; rien n'est envoyé sur Internet). Contexte : le nom du dossier d'origine.
Doublons (même contenu exact) : copiés une seule fois.
"""
import collections, csv, hashlib, json, math, os, re, shutil, sys
from datetime import datetime

ICI = os.path.dirname(os.path.abspath(__file__))
VILLES = os.path.join(os.path.dirname(ICI), 'connaissances', 'villes.json')
IMAGES = {'.jpg', '.jpeg', '.png', '.heic', '.bmp', '.gif', '.tif', '.tiff', '.webp'}
VIDEOS = {'.mp4', '.mov', '.3gp', '.avi', '.wmv', '.flv', '.mkv', '.m4v', '.mts'}
MOIS = ['Janvier', 'Fevrier', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Aout', 'Septembre', 'Octobre', 'Novembre', 'Decembre']
# noms de dossiers qui ne disent rien du contexte (appareils, rangements automatiques)
GENERIQUES = re.compile(r"^(dcim|\d{3}[a-z_]*|camera|cam[eé]ra|appareil photo|photos?|images?|pictures?|my pictures|mes images|vid[eé]os?|"
                        r"sent|envoy[eé]s?|private|nouveau dossier.*|new folder.*|copie de .*|divers|t[eé]l[eé]phone|phone|iphone|android|"
                        r"screenshots?|captures? d.[eé]cran|\d+|.{1,2}|\.\w+)$", re.I)
JOLIS = {'whatsapp images': 'WhatsApp', 'whatsapp video': 'WhatsApp', 'whatsapp': 'WhatsApp'}
TELECHARGE = re.compile(r'_files$|_fichiers$|t[eé]l[eé]chargement|downloads?|\bcache\b|\btemp\b|thumbnails?|\.thumbnails|logos?|ic[oô]nes?|icons?|'
                        r'wallpapers?|fonds? d.[eé]cran|stickers?|gifs?', re.I)
COPIE = re.compile(r'\b(copie|copy|sauvegardes?|backups?|doublons?|duplicates?|old|ancien)\b', re.I)
RX_DATE_HEURE =re.compile(r'((?:19[89]|20[0-4])\d)[-_.]?(0[1-9]|1[0-2])[-_.]?(0[1-9]|[12]\d|3[01])[-_ .T]?([01]\d|2[0-3])[-_.h]?([0-5]\d)[-_.m]?([0-5]\d)')
RX_DATE = re.compile(r'((?:19[89]|20[0-4])\d)[-_.]?(0[1-9]|1[0-2])[-_.]?(0[1-9]|[12]\d|3[01])(?!\d)')


# ------------------------------------------------------------------ lecture d'un fichier
def date_du_nom(nom):
    """« IMG_20170914_153022.jpg » -> 14/09/2017 15:30:22 ; « IMG-20170914-WA0001 » -> 14/09/2017 ; sinon None."""
    for rx in (RX_DATE_HEURE, RX_DATE):
        m = rx.search(nom)
        if m:
            try:
                return datetime(*map(int, m.groups()))
            except ValueError:
                pass
    return None


def date_exif(texte):
    try:
        d = datetime.strptime(str(texte).strip()[:19], '%Y:%m:%d %H:%M:%S')
        return d if 1990 <= d.year <= datetime.now().year else None
    except (ValueError, TypeError):
        return None


def degres(v, ref):
    try:
        d = float(v[0]) + float(v[1]) / 60 + float(v[2]) / 3600
        return -d if ref in ('S', 'W') else d
    except Exception:
        return None


def lire_infos(chemin):
    """Taille, date du fichier ; pour une image : dimensions, date EXIF, appareil, GPS (sans rien modifier)."""
    st = os.stat(chemin)
    ext = os.path.splitext(chemin)[1].lower()
    r = {'taille': st.st_size, 'mtime': datetime.fromtimestamp(st.st_mtime), 'genre': 'video' if ext in VIDEOS else 'image', 'ext': ext}
    if ext in IMAGES:
        try:
            from PIL import Image
            Image.MAX_IMAGE_PIXELS = None
            with Image.open(chemin) as im:
                r['l'], r['h'] = im.size
                ex = im.getexif()
                if ex:
                    sous = ex.get_ifd(0x8769)
                    d = date_exif(sous.get(36867) or sous.get(36868) or ex.get(306))
                    if d:
                        r['date_exif'] = d
                    if ex.get(271) or ex.get(272):
                        r['appareil'] = f"{ex.get(271) or ''} {ex.get(272) or ''}".strip()
                    g = ex.get_ifd(0x8825)
                    if g and 2 in g and 4 in g:
                        lat, lon = degres(g[2], g.get(1)), degres(g[4], g.get(3))
                        if lat is not None and lon is not None and not (lat == 0 and lon == 0):
                            r['lat'], r['lon'] = lat, lon
        except Exception:
            r['illisible'] = True
    return r


# ------------------------------------------------------------------ classement
def contexte(rel):
    """Le dossier d'origine le plus proche qui a un vrai nom (« Vacances Tanger\\DCIM\\100APPLE\\x.jpg » -> Vacances Tanger)."""
    for p in reversed(rel.replace('/', '\\').split('\\')[:-1]):
        nom = p.replace("''", '').strip()
        if JOLIS.get(nom.lower()):
            return JOLIS[nom.lower()]
        if nom and not GENERIQUES.match(nom):
            # « photo du yemen » -> Yemen, « Dossier Maya sanaa (4) » -> Maya sanaa (même contexte, un seul nom)
            court = re.sub(r"(?i)^(mes |les )?(photos?|images?|dossier|album|vid[eé]os?)( (du|de la|de|des|d'|à|a))?\s+|\s*\(\d+\)$", '', nom).strip()
            court = court or nom
            return court[0].upper() + court[1:]
    return 'Divers'


def est_telechargee(info, rel):
    """Image d'Internet ou téléchargée : dossier de téléchargement / page web, ou petite image sans appareil photo ni date dans le nom."""
    if TELECHARGE.search(os.path.dirname(rel)):
        return True
    if info['genre'] == 'video':
        return info['ext'] in ('.flv',) and not date_du_nom(os.path.basename(rel))
    if 'appareil' in info or 'date_exif' in info or date_du_nom(os.path.basename(rel)):
        return False
    return min(info.get('l', 0), info.get('h', 0)) < 400 or info['ext'] == '.gif'


def charger_villes(chemin=VILLES):
    try:
        with open(chemin, encoding='utf-8') as f:
            v = json.load(f)
    except (OSError, ValueError):
        return None
    grille = collections.defaultdict(list)
    for nom, lat, lon, pays, pop in v['villes']:
        grille[(int(math.floor(lat)), int(math.floor(lon)))].append((nom, lat, lon, pays, pop))
    return {'grille': grille, 'pays': v.get('pays', {})}


def km(lat1, lon1, lat2, lon2):
    p = math.pi / 180
    a = 0.5 - math.cos((lat2 - lat1) * p) / 2 + math.cos(lat1 * p) * math.cos(lat2 * p) * (1 - math.cos((lon2 - lon1) * p)) / 2
    return 12742 * math.asin(math.sqrt(a))


def lieu(lat, lon, villes):
    """Ville la plus proche à moins de 40 km (les grandes villes comptent un peu plus près), sinon le pays, sinon « GPS x,y »."""
    if villes:
        meilleur, pays_proche, dist_pays = None, None, 1e9
        for dl in (-1, 0, 1):
            for dg in (-1, 0, 1):
                for nom, la, lo, pays, pop in villes['grille'].get((int(math.floor(lat)) + dl, int(math.floor(lon)) + dg), ()):
                    d = km(lat, lon, la, lo)
                    if d < dist_pays:
                        dist_pays, pays_proche = d, pays
                    note = d / (1 + math.log10(max(pop, 15000) / 15000) * 0.5)   # 300 000 hab. compte ~1,6 fois plus près
                    if d <= 40 and (meilleur is None or note < meilleur[0]):
                        meilleur = (note, nom)
        if meilleur:
            return meilleur[1]
        if pays_proche and dist_pays < 150:
            return villes['pays'].get(pays_proche, pays_proche)
    return f'GPS {lat:.1f},{lon:.1f}'


def propre(s):
    return re.sub(r'[<>:"/\\|?*\x00-\x1f]', '_', s).strip(' .') or 'Divers'


def plan(source, infos, villes):
    """infos = {chemin relatif: lire_infos(...)} -> liste (relatif, destination relative) ; destination None = doublon."""
    elements = []
    for rel, info in sorted(infos.items()):
        nom = os.path.basename(rel)
        if est_telechargee(info, rel):
            cat = '4 - Videos telechargees' if info['genre'] == 'video' else '3 - Images internet et telechargements'
            elements.append({'rel': rel, 'dossier': os.path.join(cat, *[propre(p) for p in os.path.dirname(rel).split(os.sep) if p]), 'nom': nom, 'prio': 2})
            continue
        d = info.get('date_exif') or date_du_nom(nom) or (info['mtime'] if info['genre'] == 'video' else None)
        ctx = contexte(rel)
        if d is None:
            elements.append({'rel': rel, 'dossier': os.path.join('2 - Photos perso sans date', propre(ctx)), 'nom': nom, 'prio': 1})
            continue
        elements.append({'rel': rel, 'date': d, 'ctx': ctx, 'nom': nom, 'prio': 0,
                         'lieu': lieu(info['lat'], info['lon'], villes) if 'lat' in info else None})
    # un seul lieu par dossier (mois + contexte) : celui de la majorité des photos qui ont un GPS
    lieux = collections.defaultdict(collections.Counter)
    for e in elements:
        if e.get('lieu'):
            lieux[(e['date'].strftime('%Y-%m'), e['ctx'])][e['lieu']] += 1
    for e in elements:
        if 'date' in e:
            ym = e['date'].strftime('%Y-%m')
            etiquette = e['ctx']
            c = lieux.get((ym, e['ctx']))
            if c:
                l = c.most_common(1)[0][0]
                if l.lower() not in etiquette.lower():
                    etiquette = f"{etiquette} - {l}" if etiquette != 'Divers' else l
            e['dossier'] = os.path.join('1 - Photos et videos perso', str(e['date'].year), f"{ym} {MOIS[e['date'].month - 1]} - {propre(etiquette)}")
            e['nom'] = f"{e['date'].strftime('%Y-%m-%d %H%M%S')} - {e['nom']}"
    # doublons : même taille puis même empreinte ; on garde l'exemplaire le mieux classé (photo datée avant « sans date »)
    par_taille = collections.defaultdict(list)
    for e in elements:
        par_taille[infos[e['rel']]['taille']].append(e)
    for groupe in par_taille.values():
        if len(groupe) < 2:
            continue
        vus = {}
        # l'exemplaire gardé : le mieux classé, puis pas dans un dossier de copie / sauvegarde (son nom de dossier dit moins)
        for e in sorted(groupe, key=lambda x: (x['prio'], bool(COPIE.search(os.path.dirname(x['rel']))), x.get('ctx') == 'Divers', x['rel'])):
            h = empreinte(os.path.join(source, e['rel']))
            if h in vus:
                e['doublon_de'] = vus[h]['rel']
            else:
                vus[h] = e
    # noms identiques dans un même dossier : (2), (3)…
    pris, resultat = set(), []
    for e in elements:
        if 'doublon_de' in e:
            resultat.append((e['rel'], None, e['doublon_de']))
            continue
        base, ext = os.path.splitext(e['nom'])
        dest, n = os.path.join(e['dossier'], e['nom']), 1
        while dest.lower() in pris:
            n += 1
            dest = os.path.join(e['dossier'], f'{base} ({n}){ext}')
        pris.add(dest.lower())
        resultat.append((e['rel'], dest, ''))
    return resultat


def empreinte(chemin):
    h = hashlib.sha1()
    with open(chemin, 'rb') as f:
        for bloc in iter(lambda: f.read(1 << 20), b''):
            h.update(bloc)
    return h.hexdigest()


# ------------------------------------------------------------------ programme
def inventaire(source):
    infos, autres = {}, 0
    for dp, _, fichiers in os.walk(source):
        for f in fichiers:
            ext = os.path.splitext(f)[1].lower()
            chemin = os.path.join(dp, f)
            if ext in IMAGES or ext in VIDEOS:
                infos[os.path.relpath(chemin, source)] = lire_infos(chemin)
            else:
                autres += 1
    return infos, autres


def verifier_dossiers(source, dest):
    s, d = os.path.normcase(os.path.abspath(source)), os.path.normcase(os.path.abspath(dest))
    if not os.path.isdir(source):
        return f"ÉCHEC : le dossier « {source} » n'existe pas."
    if d == s or d.startswith(s + os.sep) or s.startswith(d + os.sep):
        return "ÉCHEC : le dossier trié doit être EN DEHORS du dossier d'origine (sinon l'original serait modifié)."
    if os.path.isdir(dest) and os.listdir(dest):
        return f"ÉCHEC : « {dest} » existe déjà et n'est pas vide : je n'écris pas par-dessus. Choisis un autre dossier (--vers)."
    return ''


def resumer(lignes, infos, autres):
    copies = [(r, d) for r, d, _ in lignes if d]
    par_cat = collections.Counter(d.split(os.sep)[0] for _, d in copies)
    octets = sum(infos[r]['taille'] for r, _ in copies)
    texte = [f"{len(infos)} photos et vidéos trouvées ({autres} autres fichiers laissés de côté : seulement dans l'original)."]
    texte += [f"  {n:6}  {cat}" for cat, n in sorted(par_cat.items())]
    texte.append(f"  {sum(1 for _, d, _ in lignes if not d):6}  doublons exacts (copiés une seule fois)")
    texte.append(f"À copier : {len(copies)} fichiers, {octets / 2**30:.1f} Go.")
    return texte, octets


def main(argv):
    if len(argv) < 2 or argv[0] not in ('simuler', 'copier'):
        print(__doc__)
        return 1
    action, source = argv[0], argv[1].strip('"').rstrip('\\/')
    # « mes images », « mes photos » -> le dossier Images de Windows
    if not os.path.isdir(source) and re.fullmatch(r"(?i)(mes |les )?(images?|photos?|pictures)", source.strip()):
        source = os.path.join(os.path.expanduser('~'), 'Pictures')
    # dossier trié : --vers D, ou 3e argument (forme utilisée par oOTA, outils.json), sinon à côté de l'original
    if '--vers' in argv:
        dest = argv[argv.index('--vers') + 1]
    elif len(argv) > 2 and argv[2].strip():
        dest = argv[2].strip('"')
    else:
        dest = source + ' - TRIÉES'
    erreur = verifier_dossiers(source, dest)
    if erreur and action == 'simuler' and 'existe déjà' in erreur:
        print(f"(Attention : « {dest} » existe déjà : pour copier, il faudra choisir un autre dossier avec --vers.)")
    elif erreur:
        print(erreur)
        return 1
    infos, autres = inventaire(source)
    if not infos:
        print(f"RIEN À RANGER : aucune photo ni vidéo dans « {source} ».")
        return 0
    villes = charger_villes()
    lignes = plan(source, infos, villes)
    texte, octets = resumer(lignes, infos, autres)
    print('\n'.join(texte))
    if villes is None:
        print("(Liste des villes absente : les lieux sont notés en coordonnées GPS.)")
    dossiers = collections.Counter(os.path.dirname(d) for _, d, _ in lignes if d and d.startswith('1'))
    if action == 'simuler':
        print(f"\nExemples de dossiers ({len(dossiers)} dossiers de photos perso) :")
        for k, n in dossiers.most_common(12):
            print(f"  {n:5}  {k}")
        print(f"\nSIMULATION : rien n'a été copié. Pour copier : ranger-photos.py copier \"{source}\"" + (f' --vers "{dest}"' if dest != source + ' - TRIÉES' else '') + f"\nDossier trié prévu : {dest}")
        return 0
    libre = shutil.disk_usage(os.path.dirname(os.path.abspath(dest)) or dest).free
    if octets > libre - 2 * 2**30:
        print(f"ÉCHEC : pas assez de place : {octets / 2**30:.1f} Go à copier, {libre / 2**30:.1f} Go libres (je garde 2 Go de marge).")
        return 1
    os.makedirs(dest, exist_ok=True)
    faits = 0
    rates = []
    for rel, d, _ in lignes:
        if d:
            cible = os.path.join(dest, d)
            try:   # un fichier illisible n'arrête pas les autres
                os.makedirs(os.path.dirname(cible), exist_ok=True)
                shutil.copy2(os.path.join(source, rel), cible)   # copie : l'original ne bouge pas
                faits += 1
            except OSError:
                rates.append(rel)
    with open(os.path.join(dest, 'index - origine vers nouveau.csv'), 'w', newline='', encoding='utf-8-sig') as f:
        w = csv.writer(f, delimiter=';')
        w.writerow(['Fichier original', 'Nouvel emplacement'])
        for rel, d, dbl in lignes:
            w.writerow([rel, 'PAS COPIÉ (illisible ou chemin trop long)' if rel in rates else d or f'DOUBLON de {dbl} (non copié)'])
    # vérification : chaque copie existe avec la bonne taille, et l'original a toujours tous ses fichiers
    manquants = [d for r, d, _ in lignes if d and (not os.path.exists(os.path.join(dest, d)) or os.path.getsize(os.path.join(dest, d)) != infos[r]['taille'])]
    restants = sum(1 for r in infos if os.path.exists(os.path.join(source, r)))
    if manquants:
        print(f"ÉCHEC : {len(manquants)} copies incomplètes, par exemple « {manquants[0]} ».")
        return 1
    print(f"FAIT : {faits} fichiers copiés et vérifiés dans « {dest} » ; original intact ({restants}/{len(infos)} fichiers toujours là). "
          f"Index : « index - origine vers nouveau.csv ».")
    return 0


def construire_villes(dossier_geonames):
    """cities15000.txt + countryInfo.txt (download.geonames.org, CC-BY 4.0) -> connaissances\\villes.json."""
    pays_fr = {'FR': 'France', 'MA': 'Maroc', 'DZ': 'Algerie', 'TN': 'Tunisie', 'ES': 'Espagne', 'SA': 'Arabie saoudite', 'YE': 'Yemen',
               'MR': 'Mauritanie', 'SN': 'Senegal', 'ML': 'Mali', 'BE': 'Belgique', 'CH': 'Suisse', 'DE': 'Allemagne', 'IT': 'Italie',
               'GB': 'Royaume-Uni', 'US': 'Etats-Unis', 'TR': 'Turquie', 'EG': 'Egypte', 'AE': 'Emirats arabes unis', 'QA': 'Qatar',
               'NL': 'Pays-Bas', 'PT': 'Portugal', 'CA': 'Canada', 'JO': 'Jordanie', 'LB': 'Liban', 'SY': 'Syrie', 'IQ': 'Irak',
               'LY': 'Libye', 'CI': "Cote d'Ivoire", 'CM': 'Cameroun', 'GR': 'Grece', 'MY': 'Malaisie', 'ID': 'Indonesie', 'TH': 'Thailande'}
    pays = {}
    with open(os.path.join(dossier_geonames, 'countryInfo.txt'), encoding='utf-8') as f:
        for l in f:
            if not l.startswith('#'):
                c = l.split('\t')
                if len(c) > 4:
                    pays[c[0]] = pays_fr.get(c[0], c[4])
    villes = []
    with open(os.path.join(dossier_geonames, 'cities15000.txt'), encoding='utf-8') as f:
        for l in f:
            c = l.split('\t')
            villes.append([c[1], round(float(c[4]), 3), round(float(c[5]), 3), c[8], int(c[14] or 0)])
    with open(VILLES, 'w', encoding='utf-8') as f:
        json.dump({'source': 'GeoNames cities15000, CC-BY 4.0 (geonames.org)', 'pays': pays, 'villes': villes}, f, ensure_ascii=False, separators=(',', ':'))
    print(f"{len(villes)} villes, {len(pays)} pays -> {VILLES}")


if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    if len(sys.argv) > 2 and sys.argv[1] == '--construire-villes':
        construire_villes(sys.argv[2])
        sys.exit(0)
    sys.exit(main(sys.argv[1:]))
