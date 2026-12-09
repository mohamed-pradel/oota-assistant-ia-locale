# Convertir des fichiers (idée n°63, 21/11/2026), sans Word ni rien à installer (PyMuPDF, Pillow, Edge) :
#   convertir-fichier.py pdf <fichier>                  Word .docx, texte, .md, page HTML ou image -> PDF (Word lu par oOTA, PDF imprimé par Edge)
#   convertir-fichier.py image <fichier> <format> [taille]  image -> jpg | png | webp | bmp | gif | tiff | ico ; taille : 800 (largeur), 50%, 800x600
#   convertir-fichier.py fusionner "<f1>;<f2>;…"        plusieurs PDF ou images -> un seul PDF, dans l'ordre donné
#   convertir-fichier.py decouper <fichier.pdf> [pages] pages « 1-3,5 » -> un nouveau PDF ; sans pages : un PDF par page
# Un nom sans chemin (« mon CV », « facture.pdf ») est cherché sur le Bureau, dans Documents, Téléchargements et Images.
# L'ORIGINAL n'est jamais modifié ni remplacé : le résultat est un NOUVEAU fichier à côté (« nom (2).pdf » si le nom est pris).
# Preuve (verdict_ok) : « FAIT : … créé et vérifié » n'est écrit qu'après avoir ROUVERT le fichier produit (pages, taille, texte).
import sys, os, re, zipfile, html, base64, subprocess, tempfile, shutil, glob, unicodedata

def dossier_telechargements():
    """L'emplacement choisi dans Windows (il peut être sur un autre disque, ex. D:\\Téléchargements depuis le 22/11/2026)."""
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders') as k:
            d = os.path.expandvars(winreg.QueryValueEx(k, '{374DE290-123F-4565-9164-39C4925E467B}')[0])
        if os.path.isdir(d):
            return d
    except Exception:
        pass
    return os.path.join(os.path.expanduser('~'), 'Downloads')


DOSSIERS = [os.path.join(os.path.expanduser('~'), d) for d in ('Desktop', 'Documents')] + [dossier_telechargements(), os.path.join(os.path.expanduser('~'), 'Pictures')]
EXT_IMAGES = ('.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif', '.tif', '.tiff', '.ico', '.heic')
FORMATS = {'jpg': 'JPEG', 'jpeg': 'JPEG', 'png': 'PNG', 'webp': 'WEBP', 'bmp': 'BMP', 'gif': 'GIF', 'tiff': 'TIFF', 'tif': 'TIFF', 'ico': 'ICO'}


def sans_accents(s):
    return ''.join(c for c in unicodedata.normalize('NFD', s.lower()) if unicodedata.category(c) != 'Mn')


def ko(chemin):
    return max(1, round(os.path.getsize(chemin) / 1024))


def nouveau_nom(dossier, base, ext):
    """Jamais écraser : « base.ext », sinon « base (2).ext », « base (3).ext »…"""
    p = os.path.join(dossier, base + ext)
    i = 2
    while os.path.exists(p):
        p = os.path.join(dossier, f'{base} ({i}){ext}'); i += 1
    return p


def trouver(nom, exts=None):
    """Chemin complet, ou nom cherché dans les dossiers de l'utilisateur. Renvoie (chemin, message d'erreur)."""
    nom = nom.strip().strip('"').strip("'")
    if not nom:
        return None, 'ÉCHEC : dis-moi quel fichier (son nom ou son chemin complet)'
    if os.path.isfile(nom):
        return os.path.abspath(nom), ''
    if re.match(r'^[a-zA-Z]:\\', nom) or nom.startswith('\\\\'):
        return None, f'ÉCHEC : fichier introuvable : {nom}'
    cle = sans_accents(re.sub(r'^(mon|ma|mes|le|la|les|l\')\s*', '', nom.strip(), flags=re.I))
    mots = [m for m in re.findall(r'[a-z0-9]+', os.path.splitext(cle)[0] if os.path.splitext(cle)[1] in ('.pdf', '.docx', '.txt', '.md') + EXT_IMAGES else cle) if len(m) >= 2]
    ext_voulue = os.path.splitext(cle)[1]
    trouves = []
    for d in DOSSIERS:
        for racine, sous, fichiers in os.walk(d):
            if racine.count(os.sep) - d.count(os.sep) >= 3:
                sous[:] = []
            sous[:] = [s for s in sous if not s.startswith('.') and s.lower() not in ('node_modules', 'appdata')]
            for f in fichiers:
                fs = sans_accents(f)
                e = os.path.splitext(fs)[1]
                if exts and e not in exts:
                    continue
                if ext_voulue and e != ext_voulue:
                    continue
                if mots and all(m in fs for m in mots):
                    trouves.append(os.path.join(racine, f))
    if not trouves:
        return None, f'ÉCHEC : je ne trouve pas « {nom} » sur le Bureau, dans Documents, Téléchargements ou Images. Donne son nom exact ou son chemin complet.'
    trouves.sort(key=lambda p: os.path.getmtime(p), reverse=True)
    exact = [p for p in trouves if sans_accents(os.path.splitext(os.path.basename(p))[0]) == os.path.splitext(cle)[0]]
    if len(exact) == 1:
        return exact[0], ''
    if len(trouves) == 1:
        return trouves[0], ''
    liste = '\n'.join(f'- {p}' for p in trouves[:6])
    return None, f'À PRÉCISER : plusieurs fichiers correspondent à « {nom} » (le plus récent en premier) :\n{liste}\nDis-moi lequel (son nom complet).'


# ---------- Word (.docx) -> HTML (titres, gras, italique, souligné, listes, tableaux, images) ----------
def docx_html(chemin):
    with zipfile.ZipFile(chemin) as z:
        x = z.read('word/document.xml').decode('utf-8', 'replace')
        rels = {}
        try:
            r = z.read('word/_rels/document.xml.rels').decode('utf-8', 'replace')
            for m in re.finditer(r'<Relationship[^>]*Id="([^"]+)"[^>]*Target="([^"]+)"', r):
                rels[m.group(1)] = m.group(2)
        except KeyError:
            pass
        medias = {}
        for rid, cible in rels.items():
            p = 'word/' + cible.lstrip('/').replace('../', '') if not cible.startswith('word/') else cible
            if p in z.namelist() and re.search(r'\.(png|jpe?g|gif|bmp)$', p, re.I):
                typ = 'jpeg' if re.search(r'jpe?g$', p, re.I) else p.rsplit('.', 1)[1].lower()
                medias[rid] = f'data:image/{typ};base64,' + base64.b64encode(z.read(p)).decode()

    def runs(xml):
        out = []
        for r in re.findall(r'<w:r[ >].*?</w:r>', xml, flags=re.S):
            pr = re.search(r'<w:rPr>(.*?)</w:rPr>', r, flags=re.S)
            pr = pr.group(1) if pr else ''
            t = ''
            for m in re.finditer(r'<w:t[^>]*>(.*?)</w:t>|<w:tab/>|<w:br/>|r:embed="([^"]+)"', r, flags=re.S):
                if m.group(0) == '<w:tab/>':
                    t += '&emsp;'
                elif m.group(0) == '<w:br/>':
                    t += '<br>'
                elif m.group(2):
                    if m.group(2) in medias:
                        t += f'<img src="{medias[m.group(2)]}">'
                else:
                    t += html.escape(html.unescape(m.group(1)))
            if not t:
                continue
            if re.search(r'<w:b/>|<w:b w:val="(1|true|on)"', pr):
                t = f'<b>{t}</b>'
            if re.search(r'<w:i/>|<w:i w:val="(1|true|on)"', pr):
                t = f'<i>{t}</i>'
            if re.search(r'<w:u w:val="(?!none)', pr):
                t = f'<u>{t}</u>'
            out.append(t)
        return ''.join(out)

    def paragraphe(p):
        style = re.search(r'<w:pStyle w:val="([^"]+)"', p)
        style = style.group(1).lower() if style else ''
        contenu = runs(p)
        centre = '<w:jc w:val="center"/>' in p
        attr = ' style="text-align:center"' if centre else ''
        niv = re.match(r'(?:heading|titre)(\d)', style)
        if style in ('title', 'titre'):
            return f'<h1{attr}>{contenu}</h1>', False
        if niv:
            n = min(int(niv.group(1)) + (0 if style.startswith('heading') or style.startswith('titre') else 0), 4)
            return f'<h{n}{attr}>{contenu}</h{n}>', False
        if '<w:numPr>' in p or 'listparagraph' in style or 'paragraphedeliste' in style:
            return f'<li>{contenu}</li>', True
        return (f'<p{attr}>{contenu}</p>' if contenu else '<p>&nbsp;</p>'), False

    corps = re.search(r'<w:body>(.*)</w:body>', x, flags=re.S)
    corps = corps.group(1) if corps else x
    morceaux = []
    dans_liste = False
    for m in re.finditer(r'<w:tbl>.*?</w:tbl>|<w:p[ >].*?</w:p>|<w:p/>', corps, flags=re.S):
        bloc = m.group(0)
        if bloc.startswith('<w:tbl>'):
            if dans_liste:
                morceaux.append('</ul>'); dans_liste = False
            lignes = []
            for tr in re.findall(r'<w:tr[ >].*?</w:tr>', bloc, flags=re.S):
                cells = ''.join('<td>' + ''.join(paragraphe(p)[0] for p in re.findall(r'<w:p[ >].*?</w:p>', tc, flags=re.S)) + '</td>' for tc in re.findall(r'<w:tc>.*?</w:tc>', tr, flags=re.S))
                lignes.append(f'<tr>{cells}</tr>')
            morceaux.append('<table>' + ''.join(lignes) + '</table>')
            continue
        h, est_li = paragraphe(bloc)
        if est_li and not dans_liste:
            morceaux.append('<ul>'); dans_liste = True
        if not est_li and dans_liste:
            morceaux.append('</ul>'); dans_liste = False
        morceaux.append(h)
    if dans_liste:
        morceaux.append('</ul>')
    return ''.join(morceaux)


def page_html(titre, corps):
    return ('<!doctype html><html lang="fr"><head><meta charset="utf-8"><title>' + html.escape(titre) + '</title><style>'
            '@page { size: A4; margin: 2.2cm } body { font-family: Calibri, Arial, sans-serif; font-size: 11pt; line-height: 1.4; color: #111 }'
            'h1 { font-size: 17pt } h2 { font-size: 14pt } h3, h4 { font-size: 12pt } p { margin: 0 0 6pt } img { max-width: 100% }'
            'table { border-collapse: collapse; margin: 6pt 0 } td { border: 1px solid #999; padding: 3pt 6pt; vertical-align: top } td p { margin: 0 }'
            'pre { white-space: pre-wrap; font-family: Consolas, monospace; font-size: 10pt }</style></head><body>' + corps + '</body></html>')


def edge_pdf(page, sortie):
    edge = next((p for p in (os.path.expandvars(r'%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe'), os.path.expandvars(r'%ProgramFiles%\Microsoft\Edge\Application\msedge.exe')) if os.path.isfile(p)), None)
    if not edge:
        return 'Edge est introuvable : je ne peux pas imprimer en PDF'
    profil = tempfile.mkdtemp(prefix='oota-conv-')
    try:
        subprocess.run([edge, '--headless', '--disable-gpu', '--no-first-run', f'--user-data-dir={profil}', '--no-pdf-header-footer', f'--print-to-pdf={sortie}', 'file:///' + page.replace('\\', '/')], timeout=90, capture_output=True)
    except subprocess.TimeoutExpired:
        return "Edge n'a pas fini en 90 s"
    finally:
        shutil.rmtree(profil, ignore_errors=True)
    return '' if os.path.isfile(sortie) else "Edge n'a pas fabriqué le PDF"


def verifier_pdf(sortie, texte_attendu=''):
    import pymupdf
    try:
        d = pymupdf.open(sortie)
    except Exception as e:
        return None, f"le fichier produit n'est pas un PDF lisible ({e})"
    n = d.page_count
    if n < 1:
        return None, 'le PDF produit est vide'
    if texte_attendu:
        lu = sans_accents(re.sub(r'\s+', '', ''.join(d[i].get_text() for i in range(min(n, 3)))))
        att = sans_accents(re.sub(r'\s+', '', texte_attendu))[:25]
        if att and att not in lu:
            return None, f'le PDF ne contient pas le début du texte attendu (« {texte_attendu[:30]} »)'
    return n, ''


def vers_pdf(source):
    import pymupdf
    base, ext = os.path.splitext(os.path.basename(source))
    ext = ext.lower()
    sortie = nouveau_nom(os.path.dirname(source), base, '.pdf')
    if ext == '.pdf':
        return f'RIEN À FAIRE : « {os.path.basename(source)} » est déjà un PDF.'
    if ext in EXT_IMAGES:
        return image_vers_pdf([source], sortie)
    if ext == '.doc':
        return "ÉCHEC : les vieux fichiers Word .doc ne se lisent pas sans Word : ouvre-le dans Word, « Enregistrer sous » .docx, puis redemande-moi."
    tmp = tempfile.mkdtemp(prefix='oota-conv-')
    try:
        if ext == '.docx':
            corps = docx_html(source)
        elif ext in ('.htm', '.html'):
            corps = None
        elif ext in ('.txt', '.md', '.csv', '.log', '.json', '.ini', '.xml'):
            brut = open(source, encoding='utf-8-sig', errors='replace').read()
            if ext == '.md':
                lignes = []
                for l in brut.splitlines():
                    e = html.escape(l)
                    e = re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', e)
                    m = re.match(r'^(#{1,4})\s+(.*)', e)
                    lignes.append(f'<h{len(m.group(1))}>{m.group(2)}</h{len(m.group(1))}>' if m else (f'<li>{e[2:]}</li>' if re.match(r'^[-*] ', e) else (f'<p>{e}</p>' if e.strip() else '<p>&nbsp;</p>')))
                corps = ''.join(lignes)
            else:
                corps = '<pre>' + html.escape(brut) + '</pre>'
        else:
            return f'ÉCHEC : je ne sais pas convertir les fichiers {ext} en PDF (Word .docx, texte, .md, HTML et images seulement).'
        if corps is None:
            page = os.path.abspath(source)
            texte = re.sub(r'<[^>]+>', ' ', re.sub(r'(?is)<(script|style|head)[^>]*>.*?</\1>', ' ', open(source, encoding='utf-8', errors='replace').read()))
        else:
            page = os.path.join(tmp, 'page.html')
            open(page, 'w', encoding='utf-8').write(page_html(base, corps))
            texte = re.sub(r'<[^>]+>', ' ', re.sub(r'<img[^>]*>', ' ', corps))
        texte = html.unescape(re.sub(r'\s+', ' ', texte)).strip()
        err = edge_pdf(page, sortie)
        if err:
            return f'ÉCHEC : {err}'
        n, err = verifier_pdf(sortie, texte[:40])
        if err:
            return f'ÉCHEC : {err} ({sortie})'
        return f'FAIT : PDF créé et vérifié : {sortie} ({n} page{"s" if n > 1 else ""}, {ko(sortie)} Ko). L\'original n\'a pas été modifié.'
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def image_vers_pdf(sources, sortie):
    import pymupdf
    doc = pymupdf.open()
    for s in sources:
        if s.lower().endswith('.pdf'):
            doc.insert_pdf(pymupdf.open(s))
        elif s.lower().endswith('.heic'):
            return 'ÉCHEC : les photos .heic (iPhone) ne se lisent pas ici : sur le téléphone, réglage Appareil photo > Formats > « Le plus compatible ».'
        else:
            try:
                img = pymupdf.open(s)
                doc.insert_pdf(pymupdf.open('pdf', img.convert_to_pdf()))
            except Exception as e:
                return f'ÉCHEC : image illisible : {s} ({e})'
    doc.save(sortie)
    n, err = verifier_pdf(sortie)
    if err:
        return f'ÉCHEC : {err}'
    return f'FAIT : PDF créé et vérifié : {sortie} ({n} page{"s" if n > 1 else ""}, {ko(sortie)} Ko). Les originaux n\'ont pas été modifiés.'


def convertir_image(source, fmt, taille=''):
    from PIL import Image
    fmt = fmt.lower().lstrip('.').strip()
    # un argument vide est retiré par oOTA : « image photo.jpg 800 » = même format, largeur 800
    if re.match(r'^\d+(%|x\d+)?(px)?$', fmt.replace(' ', '')) and not taille:
        fmt, taille = '', fmt
    if fmt == 'pdf':
        return image_vers_pdf([source], nouveau_nom(os.path.dirname(source), os.path.splitext(os.path.basename(source))[0], '.pdf'))
    if not fmt and taille:
        fmt = os.path.splitext(source)[1].lstrip('.').lower()
    if fmt not in FORMATS:
        return f'ÉCHEC : format « {fmt} » inconnu (jpg, png, webp, bmp, gif, tiff, ico, pdf)'
    if source.lower().endswith('.heic'):
        return 'ÉCHEC : les photos .heic (iPhone) ne se lisent pas ici : sur le téléphone, réglage Appareil photo > Formats > « Le plus compatible ».'
    try:
        im = Image.open(source); im.load()
        from PIL import ImageOps
        im = ImageOps.exif_transpose(im)   # photo de téléphone : sinon elle sort couchée
    except Exception as e:
        return f"ÉCHEC : ce n'est pas une image lisible : {source} ({e})"
    l0, h0 = im.size
    t = (taille or '').lower().replace(' ', '').replace('px', '')
    if t:
        m = re.match(r'^(\d+)%$', t)
        m2 = re.match(r'^(\d+)x(\d+)$', t)
        if m:
            k = int(m.group(1)) / 100
            nl, nh = max(1, round(l0 * k)), max(1, round(h0 * k))
        elif m2:
            k = min(int(m2.group(1)) / l0, int(m2.group(2)) / h0)
            nl, nh = max(1, round(l0 * k)), max(1, round(h0 * k))
        elif re.match(r'^\d+$', t):
            nl = int(t); nh = max(1, round(h0 * nl / l0))
        else:
            return f'ÉCHEC : taille « {taille} » pas comprise (ex. 800 pour la largeur, 50%, 800x600)'
        im = im.resize((nl, nh), Image.LANCZOS)
    if FORMATS[fmt] in ('JPEG', 'BMP') and im.mode in ('RGBA', 'LA', 'P'):
        fond = Image.new('RGB', im.size, (255, 255, 255))
        im2 = im.convert('RGBA'); fond.paste(im2, mask=im2.split()[3]); im = fond
    elif im.mode not in ('RGB', 'RGBA', 'L') and FORMATS[fmt] != 'GIF':
        im = im.convert('RGB')
    base = os.path.splitext(os.path.basename(source))[0] + (f' ({im.size[0]}x{im.size[1]})' if t else '')
    ext = '.jpg' if fmt == 'jpeg' else '.' + fmt
    sortie = nouveau_nom(os.path.dirname(source), base, ext)
    opts = {'quality': 90} if FORMATS[fmt] in ('JPEG', 'WEBP') else {}
    if FORMATS[fmt] == 'ICO':
        opts = {'sizes': [(min(256, im.size[0]), min(256, im.size[1]))]}
    im.save(sortie, FORMATS[fmt], **opts)
    try:
        v = Image.open(sortie); v.load()
    except Exception as e:
        return f'ÉCHEC : le fichier produit est illisible ({e})'
    return f'FAIT : image créée et vérifiée : {sortie} ({v.format}, {v.size[0]} x {v.size[1]} pixels, {ko(sortie)} Ko ; avant : {l0} x {h0}, {ko(source)} Ko). L\'original n\'a pas été modifié.'


def pages_voulues(spec, n):
    res = []
    for morceau in re.split(r'[,;]', spec):
        morceau = morceau.strip().lower()
        if not morceau:
            continue
        m = re.match(r'^(\d+)\s*(?:-|à|a)\s*(\d+|fin)$', morceau)
        if m:
            a, b = int(m.group(1)), (n if m.group(2) == 'fin' else int(m.group(2)))
            res += list(range(a, b + 1))
        elif morceau.isdigit():
            res.append(int(morceau))
        else:
            return None, f'pages « {spec} » pas comprises (ex. 1-3,5)'
    hors = [p for p in res if p < 1 or p > n]
    if hors:
        return None, f'le PDF n\'a que {n} page(s) : la page {hors[0]} n\'existe pas'
    return res, ''


def decouper(source, spec):
    import pymupdf
    d = pymupdf.open(source)
    n = d.page_count
    base = os.path.splitext(os.path.basename(source))[0]
    dossier = os.path.dirname(source)
    if spec.strip() and spec.strip().lower() not in ('toutes', 'tout', 'chaque', 'chaque page'):
        pages, err = pages_voulues(spec, n)
        if err:
            return f'ÉCHEC : {err}'
        nd = pymupdf.open()
        for p in pages:
            nd.insert_pdf(d, from_page=p - 1, to_page=p - 1)
        sortie = nouveau_nom(dossier, f'{base} - pages {spec.strip().replace(",", " ")}', '.pdf')
        nd.save(sortie)
        nv, err = verifier_pdf(sortie)
        if err or nv != len(pages):
            return f'ÉCHEC : le PDF produit a {nv} page(s) au lieu de {len(pages)}'
        return f'FAIT : PDF créé et vérifié : {sortie} ({nv} page{"s" if nv > 1 else ""} : {spec.strip()}, sur {n}). L\'original n\'a pas été modifié.'
    if n < 2:
        return 'RIEN À FAIRE : ce PDF n\'a qu\'une page.'
    sous = nouveau_nom(dossier, f'{base} - pages séparées', '')
    os.makedirs(sous)
    for i in range(n):
        nd = pymupdf.open(); nd.insert_pdf(d, from_page=i, to_page=i)
        nd.save(os.path.join(sous, f'{base} - page {i + 1}.pdf'))
    faits = len(glob.glob(os.path.join(sous, '*.pdf')))
    if faits != n:
        return f'ÉCHEC : {faits} fichiers produits au lieu de {n} ({sous})'
    return f'FAIT : {n} PDF créés et vérifiés (un par page) dans : {sous}. L\'original n\'a pas été modifié.'


def rendre(source, dossier):
    """Pour imprimer (idée n°66) : chaque page du fichier en image PNG dans « dossier » (PDF, Word, texte, image). Rien n'est écrit à côté de l'original."""
    import pymupdf
    os.makedirs(dossier, exist_ok=True)
    ext = os.path.splitext(source)[1].lower()
    if ext in EXT_IMAGES:
        pdf = os.path.join(dossier, 'image.pdf')
        r = image_vers_pdf([source], pdf)
        if not r.startswith('FAIT'):
            return r
    elif ext == '.pdf':
        pdf = source
    else:
        copie = os.path.join(dossier, os.path.basename(source))
        shutil.copy2(source, copie)
        r = vers_pdf(copie)
        if not r.startswith('FAIT'):
            return r
        pdf = re.search(r'vérifié : (.+?\.pdf) \(', r).group(1)
    d = pymupdf.open(pdf)
    for i in range(d.page_count):
        d[i].get_pixmap(dpi=200).save(os.path.join(dossier, f'page-{i + 1:03d}.png'))
    return f'PAGES : {d.page_count} ({os.path.basename(source)})'


def main(argv):
    if len(argv) >= 4 and argv[1] == 'rendre':
        source, err = trouver(argv[2])
        if err:
            print(err); return 1
        r = rendre(source, argv[3]); print(r)
        if r.startswith('PAGES'):
            print(f'FICHIER : {source}')
        return 0 if r.startswith('PAGES') else 1
    if len(argv) < 3:
        print(__doc__ if __doc__ else 'ÉCHEC : convertir-fichier.py pdf|image|fusionner|decouper <fichier> [option]'); return 1
    action = argv[1].lower().strip()
    cible = argv[2]
    option = argv[3] if len(argv) > 3 else ''
    option2 = argv[4] if len(argv) > 4 else ''
    if action == 'fusionner':
        noms = [n for n in re.split(r'\s*[;|]\s*', cible) if n.strip()]
        if len(noms) < 2:
            print('ÉCHEC : pour fusionner, donne au moins deux fichiers, séparés par « ; »'); return 1
        chemins = []
        for n in noms:
            p, err = trouver(n, ('.pdf',) + EXT_IMAGES)
            if err:
                print(err); return 1
            chemins.append(p)
        sortie = nouveau_nom(os.path.dirname(chemins[0]), os.path.splitext(os.path.basename(chemins[0]))[0] + ' - fusionné', '.pdf')
        r = image_vers_pdf(chemins, sortie)
        if r.startswith('FAIT'):
            r += ' Ordre : ' + ' + '.join(os.path.basename(c) for c in chemins) + '.'
        print(r); return 0 if r.startswith('FAIT') else 1
    exts = {'pdf': None, 'image': EXT_IMAGES, 'decouper': ('.pdf',)}.get(action, 'inconnue')
    if exts == 'inconnue':
        print(f'ÉCHEC : action inconnue « {action} » (pdf, image, fusionner, decouper)'); return 1
    source, err = trouver(cible, exts)
    if err:
        print(err); return 1
    if action == 'pdf':
        r = vers_pdf(source)
    elif action == 'image':
        r = convertir_image(source, option, option2)
    else:
        r = decouper(source, option)
    print(r)
    return 0 if r.startswith(('FAIT', 'RIEN')) else 1


if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    try:
        sys.exit(main(sys.argv))
    except Exception as e:
        print(f'ÉCHEC : {type(e).__name__} : {e}'); sys.exit(1)
