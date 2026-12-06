# -*- coding: utf-8 -*-
"""Exemples tirés des RÉUSSITES d'oOTA, pour ré-entraîner le petit modèle plus tard (idée « ré-entraîner sur ses réussites », 17/11/2026).

Source : donnees\\parcours.jsonl (idée n°17), sans le banc d'essai. Une demande est une réussite quand :
  - un outil sûr a été lancé et a réussi, avec les paramètres choisis par le modèle ;
  - aucun incident sur le chemin (outil en échec, juge qui refuse, relance) ;
  - la demande suivante de l'utilisateur, dans les 10 minutes, n'est pas un reproche (« non », « c'est faux », « pas ça »…).
Deux sortes d'exemples, au format « messages » (le format standard des ré-entraînements, SFT) :
  - outil : demande -> appel de l'outil avec les bons paramètres (ce que le 4B rate le plus) ;
  - aiguillage : demande -> type et fiche choisis.

    python exemples-reussis.py               -> écrit amelioration\\donnees\\exemples-reussis.jsonl et affiche le bilan
    python exemples-reussis.py --verifier    -> bilan seulement (combien d'exemples, par outil)

Rien n'est envoyé nulle part ; le fichier reste dans « donnees » (exclu de la copie GitHub).
"""
import collections, datetime, json, os, re, sys

ICI = os.path.dirname(os.path.abspath(__file__))
PARCOURS = os.path.join(os.path.dirname(ICI), 'donnees', 'parcours.jsonl')  # journal d'oOTA en marche (racine, 05/12)
SORTIE = os.path.join(ICI, 'donnees', 'exemples-reussis.jsonl')
OUTILS = os.path.join(os.path.dirname(ICI), 'outils.json')
REPROCHE = re.compile(r"^\W*(non\b|pas (ça|ca|celui)|c.est (faux|pas (ça|ca|bon))|tu (t.es|tes) tromp|n.importe quoi|ça marche pas|ca marche pas|t.as rien fait|tu n.as rien fait)", re.I)


def lire(chemin=PARCOURS):
    lignes = []
    if not os.path.exists(chemin):
        return lignes
    with open(chemin, encoding='utf-8') as f:
        for l in f:
            try:
                p = json.loads(l)
            except ValueError:
                continue
            if not p.get('banc'):
                lignes.append(p)
    return lignes


def reussites(parcours):
    """Parcours (dans l'ordre) -> ceux qui sont des réussites sûres (voir en tête)."""
    res = []
    for i, p in enumerate(parcours):
        etapes = p.get('etapes') or []
        if p.get('incidents'):
            continue
        outils = [e for e in etapes if e.get('quoi') == 'outil']
        if not outils or not all(e.get('ok') for e in outils):
            continue
        if any(e.get('quoi') == 'juge' and not e.get('ok') for e in etapes):
            continue
        suivant = parcours[i + 1] if i + 1 < len(parcours) else None
        if suivant:
            try:
                ecart = (datetime.datetime.fromisoformat(suivant['date']) - datetime.datetime.fromisoformat(p['date'])).total_seconds()
            except (KeyError, ValueError):
                ecart = 1e9
            if ecart < 600 and REPROCHE.search(suivant.get('demande', '')):
                continue
        res.append(p)
    return res


def description_outil(nom, outils):
    for o in outils:
        if o.get('nom') == nom:
            return o.get('description', '')
    return ''


def exemples(reussis, outils):
    ex = []
    for p in reussis:
        dec = next((e for e in p['etapes'] if e.get('quoi') == 'decision'), None)
        if dec:
            ex.append({'sorte': 'aiguillage', 'messages': [
                {'role': 'system', 'content': "Classe la demande : type et fiche."},
                {'role': 'user', 'content': p['demande']},
                {'role': 'assistant', 'content': json.dumps({'type': dec.get('type'), 'fiche': dec.get('fiche')}, ensure_ascii=False)}]})
        o = next(e for e in p['etapes'] if e.get('quoi') == 'outil')
        params = o.get('params') or {}
        ex.append({'sorte': 'outil', 'outil': o.get('nom'), 'messages': [
            {'role': 'system', 'content': f"Tu as l'outil {o.get('nom')} : {description_outil(o.get('nom'), outils)}"},
            {'role': 'user', 'content': p['demande']},
            {'role': 'assistant', 'content': '', 'tool_calls': [{'function': {'name': o.get('nom'), 'arguments': params}}]}]})
    return ex


def bilan(parcours, reussis, ex):
    par_outil = collections.Counter(e['outil'] for e in ex if e['sorte'] == 'outil')
    l = [f"Parcours notés (hors banc) : {len(parcours)} ; réussites sûres : {len(reussis)} ; exemples : {len(ex)}"]
    l += [f"  {n:4}  {o}" for o, n in par_outil.most_common()]
    l.append("Pour un ré-entraînement utile, il faut quelques centaines d'exemples variés (environ 30 par outil au moins).")
    return '\n'.join(l)


if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    try:
        with open(OUTILS, encoding='utf-8') as f:
            outils = json.load(f)['outils']
    except (OSError, ValueError, KeyError):
        outils = []
    parcours = lire()
    reussis = reussites(parcours)
    ex = exemples(reussis, outils)
    if '--verifier' not in sys.argv:
        with open(SORTIE, 'w', encoding='utf-8') as f:
            for e in ex:
                f.write(json.dumps(e, ensure_ascii=False) + '\n')
    print(bilan(parcours, reussis, ex))
