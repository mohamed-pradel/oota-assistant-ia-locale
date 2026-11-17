# -*- coding: utf-8 -*-
r"""Wikipédia en français HORS LIGNE pour oOTA (17/11/2026, idée n°49, source 7).

Fichier : %LOCALAPPDATA%\oOTA\wikipedia\wikipedia_fr_*.zim (Kiwix, « all mini » = introduction de TOUS les articles,
licence CC-BY-SA 4.0). Lu directement par la bibliothèque libzim (pip install libzim), sans serveur ni Internet.

  python -E -P wikipedia.py "Marie Curie"
  python -E -P wikipedia.py "capitale de l'Australie"
Rend les 1 à 3 articles les plus proches : titre + début du texte. Rien trouvé -> le dit (chercher sur Internet).
"""
import glob, html, os, re, sys

DOSSIER = os.path.join(os.environ.get('LOCALAPPDATA', ''), 'oOTA', 'wikipedia')
VIDES = set("le la les l un une des de du d a au aux et ou en dans sur pour par avec qui que quoi qu est c ce cette "
            "quel quelle quels quelles comment pourquoi combien ou dis moi parle explique raconte sais tu".split())


def fichier_zim():
    """Le plus GROS fichier .zim lisible (all_mini 5 Go passe devant un petit fichier thématique)."""
    zims = sorted(glob.glob(os.path.join(DOSSIER, 'wikipedia_fr_*.zim')), key=os.path.getsize, reverse=True)
    return zims[0] if zims else None


def nettoyer_html(h, limite=900):
    """HTML d'un article -> texte simple (sans infobox, références ni balises), coupé proprement à ~limite caractères."""
    h = re.sub(r'(?is)<(script|style|table|sup|figure|nav|header|footer)[^>]*>.*?</\1>', ' ', h)
    h = re.sub(r'(?i)<br\s*/?>|</p>|</li>|</h\d>', '\n', h)
    t = html.unescape(re.sub(r'<[^>]+>', ' ', h))
    t = re.sub(r'[ \t\xa0]+', ' ', t)
    t = '\n'.join(l.strip() for l in t.splitlines() if l.strip())
    if len(t) > limite:
        coupe = t.rfind('. ', 0, limite)
        t = t[:coupe + 1] if coupe > limite // 2 else t[:limite] + '…'
    return t


def mots_cles(question):
    """« qui est Marie Curie ? » -> « Marie Curie » ; « c'est quoi un photon » -> « photon » (les mots de la question gênent)."""
    mots = re.findall(r"[\w\-]+", question.replace('’', "'").replace("'", ' '))
    garde = [m for m in mots if m.lower() not in VIDES]
    return ' '.join(garde) or question


def sans_doublons(texte, titre):
    """Retire les lignes qui répètent le titre, la légende de la photo (ligne courte en tête) et la prononciation."""
    lignes = texte.splitlines()
    while lignes and (lignes[0].strip() == titre or (len(lignes[0]) < 60 and not lignes[0].rstrip().endswith((':', ',')) and len(lignes) > 1
                                                      and len(lignes[1]) > len(lignes[0]))):
        lignes.pop(0)
    # légende collée au titre (« Tour Eiffel Le Champ-de-Mars au premier plan… ») quand la ligne suivante reparle du sujet
    if len(lignes) > 1 and lignes[0].startswith(titre + ' ') and titre.lower() in lignes[1].lower():
        lignes.pop(0)
    t = '\n'.join(lignes)
    t = re.sub(r'\s*\[[^\]]*[ʁəɛɔœɑʃʒŋˈː̃][^\]]*\]', '', t)   # prononciation phonétique « [tuʁɛfɛl] »
    return re.sub(r'\s*\(prononcé[^()]*(\([^()]*\)[^()]*)*\)', '', t)


def chercher(question, nb=3, archive=None):
    from libzim.reader import Archive
    from libzim.search import Query, Searcher
    from libzim.suggestion import SuggestionSearcher
    if archive is None:
        z = fichier_zim()
        if not z:
            return None
        try:
            archive = Archive(z)
        except Exception:
            return None   # fichier encore en téléchargement ou abîmé : comme « pas installé » (jamais un message d'erreur pris pour des faits)
    q = mots_cles(question)
    chemins = []
    # 1) les TITRES (« Marie Curie » -> l'article Marie Curie), 2) le texte intégral (« capitale de l'Australie » -> Canberra)
    for p in SuggestionSearcher(archive).suggest(q).get_results(0, nb):
        chemins.append(p)
    if archive.has_fulltext_index:
        for p in Searcher(archive).search(Query().set_query(q)).get_results(0, nb * 2):
            if p not in chemins:
                chemins.append(p)
    articles = []
    for chemin in chemins:
        try:
            e = archive.get_entry_by_path(chemin)
            if e.is_redirect:
                e = e.get_redirect_entry()
            if any(a[0] == e.title for a in articles):
                continue
            texte = nettoyer_html(sans_doublons(nettoyer_html(bytes(e.get_item().content).decode('utf-8', errors='replace'), 5000), e.title))
            if len(texte) > 80:
                articles.append((e.title, texte))
        except Exception:
            continue
        if len(articles) >= nb:
            break
    return articles


def formater(question, articles):
    if articles is None:
        return ("Wikipédia hors ligne n'est pas installé (aucun fichier .zim dans %LOCALAPPDATA%\\oOTA\\wikipedia). "
                "Cherche sur Internet.")
    if not articles:
        return f"Rien dans Wikipédia hors ligne pour « {question} ». Cherche sur Internet."
    blocs = [f"## {t}\n{x}" for t, x in articles]
    blocs.append("(Wikipédia en français, hors ligne, CC-BY-SA 4.0 : introduction des articles. Réponds avec ces faits, sans en ajouter.)")
    return '\n\n'.join(blocs)


if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    if len(sys.argv) < 2:
        print(__doc__)
    else:
        q = ' '.join(sys.argv[1:])
        try:
            print(formater(q, chercher(q)))
        except ImportError:
            print("La bibliothèque libzim manque : installe-la avec « python -m pip install libzim ».")
        except Exception as e:
            print(f"Wikipédia hors ligne n'est pas lisible ({type(e).__name__}). Cherche sur Internet.")
