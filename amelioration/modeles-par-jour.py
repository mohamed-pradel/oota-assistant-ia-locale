# -*- coding: utf-8 -*-
"""Idée n°68 (21/11/2026) : qui répond vraiment ? Comptage par modèle et par jour, à partir de parcours.jsonl.

Avant le 21/11 au soir, le parcours ne notait le modèle que pour Goose ; ces demandes-là sont comptées « inconnu ».
Depuis, chaque étape a son champ « modele » et chaque demande ses champs « modeles », « modele_reponse », « secondes_ia ».

Usage : python amelioration\\modeles-par-jour.py [--jours 7] [--banc]
  --banc : compte aussi les demandes du banc d'essai (ignorées par défaut : ce ne sont pas de vraies demandes).
Lecture seule.
"""
import argparse
import collections
import datetime
import json
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
PARCOURS = os.path.join(ICI, 'donnees', 'parcours.jsonl')


def lire(chemin):
    if not os.path.exists(chemin):
        return []
    lignes = []
    with open(chemin, encoding='utf-8') as f:
        for l in f:
            l = l.strip()
            if not l:
                continue
            try:
                lignes.append(json.loads(l))
            except ValueError:
                pass
    return lignes


def modele_de_reponse(p):
    """Le modèle qui a écrit la réponse finale (ou « outil » / « goose:… » / « inconnu »)."""
    if p.get('modele_reponse'):
        return p['modele_reponse']
    etapes = p.get('etapes') or []
    for e in reversed(etapes):
        if e.get('quoi') == 'reponse' and e.get('modele'):
            return e['modele']
    if not any(e.get('quoi') == 'reponse' for e in etapes):
        return 'sans réponse notée'
    if any(e.get('quoi') == 'goose' for e in etapes):
        g = [e for e in etapes if e.get('quoi') == 'goose']
        return 'goose:' + str(g[-1].get('modele') or '?') + ' (avant n°68)'
    return 'inconnu (avant n°68)'


def compter(lignes, jours, avec_banc):
    limite = (datetime.date.today() - datetime.timedelta(days=jours - 1)).isoformat()
    par_jour = collections.defaultdict(collections.Counter)
    tous_appels = collections.Counter()
    secondes = collections.Counter()
    for p in lignes:
        if p.get('banc') and not avec_banc:
            continue
        d = str(p.get('date', ''))[:10]
        if d < limite:
            continue
        par_jour[d][modele_de_reponse(p)] += 1
        for e in p.get('etapes') or []:
            for a in e.get('appels') or []:
                tous_appels[a.get('modele', '?')] += 1
                secondes[a.get('modele', '?')] += float(a.get('s') or 0)
    return par_jour, tous_appels, secondes


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--jours', type=int, default=7)
    ap.add_argument('--banc', action='store_true')
    ap.add_argument('--fichier', default=PARCOURS)
    a = ap.parse_args()
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    par_jour, appels, secondes = compter(lire(a.fichier), a.jours, a.banc)
    total = collections.Counter()
    print('Qui a écrit la réponse finale, par jour :')
    for d in sorted(par_jour):
        c = par_jour[d]
        total.update(c)
        print('  %s  (%d demandes)' % (d, sum(c.values())))
        for m, n in c.most_common():
            print('      %-38s %4d' % (m, n))
    n = sum(total.values())
    print('\nTotal sur %d jour(s) : %d demandes' % (a.jours, n))
    for m, k in total.most_common():
        print('  %-40s %4d  (%d %%)' % (m, k, round(100 * k / n) if n else 0))
    if appels:
        print('\nTous les appels aux modèles (tri, juge, réponse, relance…) :')
        for m, k in appels.most_common():
            print('  %-40s %4d appels  %7.0f s' % (m, k, secondes[m]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
