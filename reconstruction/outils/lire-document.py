# Lire le texte d'un document pour le résumer (idée n°64, 21/11/2026) : PDF, Word (.docx), texte (.txt, .md, .csv), page HTML.
# Usage : python -E -P lire-document.py <chemin> [nombre_max_de_caracteres]
# Sortie : une ligne « DOCUMENT : … » (nom, pages, mots), puis le texte avec des repères « [page N] » (PDF) pour citer la source.
# Rien n'est modifié. Un PDF scanné (sans texte) est signalé : « PDF SCANNÉ » (l'OCR existe : outils\ocr-pdf.py).
import sys, os, re, zipfile, html

def lire_pdf(chemin):
    import pymupdf
    d = pymupdf.open(chemin)
    pages = [(i + 1, d[i].get_text()) for i in range(d.page_count)]
    return pages, d.page_count

def lire_docx(chemin):
    with zipfile.ZipFile(chemin) as z:
        x = z.read('word/document.xml').decode('utf-8', 'replace')
    paras = []
    for p in re.findall(r'<w:p[ >].*?</w:p>|<w:p/>', x, flags=re.S):
        t = ''.join(re.findall(r'<w:t[^>]*>(.*?)</w:t>', p, flags=re.S))
        paras.append(html.unescape(t))
    return [(None, '\n'.join(paras))], None

def lire_texte(chemin):
    for enc in ('utf-8-sig', 'cp1252', 'latin-1'):
        try:
            with open(chemin, encoding=enc) as f:
                return [(None, f.read())], None
        except UnicodeDecodeError:
            continue
    return [(None, '')], None

def lire_html(chemin):
    t = lire_texte(chemin)[0][0][1]
    t = re.sub(r'(?is)<(script|style)[^>]*>.*?</\1>', ' ', t)
    t = re.sub(r'(?i)<br\s*/?>|</p>|</h\d>|</li>|</div>', '\n', t)
    t = html.unescape(re.sub(r'<[^>]+>', ' ', t))
    return [(None, t)], None

def main():
    if len(sys.argv) < 2:
        print('ÉCHEC : donne le chemin du document'); return 1
    chemin = sys.argv[1].strip().strip('"')
    maxi = int(sys.argv[2]) if len(sys.argv) > 2 else 30000
    if not os.path.isfile(chemin):
        print(f'ÉCHEC : fichier introuvable : {chemin}'); return 1
    ext = os.path.splitext(chemin)[1].lower()
    try:
        if ext == '.pdf':
            pages, n = lire_pdf(chemin)
        elif ext == '.docx':
            pages, n = lire_docx(chemin)
        elif ext in ('.htm', '.html'):
            pages, n = lire_html(chemin)
        elif ext in ('.txt', '.md', '.csv', '.log', '.json', '.ini', '.xml'):
            pages, n = lire_texte(chemin)
        else:
            print(f'ÉCHEC : je ne sais pas lire les fichiers {ext} (PDF, Word .docx, texte, HTML seulement ; un vieux .doc : ouvre-le dans Word et enregistre-le en .docx)'); return 1
    except Exception as e:
        print(f'ÉCHEC : lecture impossible ({type(e).__name__} : {e})'); return 1
    texte_total = '\n'.join(t for _, t in pages)
    mots = len(re.findall(r'\w+', texte_total))
    nom = os.path.basename(chemin)
    if ext == '.pdf' and mots < 5 * max(1, n or 1):
        print(f'PDF SCANNÉ : {nom} ({n} pages) ne contient presque pas de texte (ce sont des images). Il faut d\'abord la reconnaissance de texte (outils\\ocr-pdf.py).'); return 2
    if mots == 0:
        print(f'ÉCHEC : {nom} est vide'); return 1
    print(f'DOCUMENT : {nom}' + (f' ({n} pages, {mots} mots)' if n else f' ({mots} mots)'))
    sortie, total = [], 0
    for num, t in pages:
        t = re.sub(r'[ \t]+', ' ', re.sub(r'\n{3,}', '\n\n', t)).strip()
        if not t:
            continue
        morceau = (f'[page {num}]\n' if num else '') + t + '\n'
        if total + len(morceau) > maxi:
            reste = maxi - total
            if reste > 200:
                sortie.append(morceau[:reste])
            sortie.append(f'[… COUPÉ : le document est plus long ; seul le début ({maxi} caractères) est lu]')
            break
        sortie.append(morceau); total += len(morceau)
    print('\n'.join(sortie))
    return 0

if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    sys.exit(main())
