# -*- coding: utf-8 -*-
"""Idée n°51 (20/11/2026) : petit classeur du TYPE de demande, sans rien installer.

Vecteurs de paraphrase-multilingual (déjà dans Ollama, comme le carnet des commandes)
+ plus proches voisins / régression logistique (numpy seul), en validation croisée :
un exemple n'est JAMAIS testé par un classeur qui l'a vu à l'entraînement.

  python amelioration\\essai-classeur-type.py [--sortie fichier.json]

Mesure aussi : entraîné sur les 384 -> testé sur les 70 témoins (jamais vus).
--sortie écrit, pour chaque exemple, le type prédit et la confiance (pour la combinaison avec le 4B).
"""
import json, os, sys, time, urllib.request, random
import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
DONNEES = os.path.join(ICI, 'donnees')
MODELE = os.environ.get('CLASSEUR_MODELE_SENS', 'paraphrase-multilingual')
CACHE = os.path.join(os.environ.get('TEMP', ICI), 'oota_classeur_vecteurs.json')
TYPES = ['simple', 'recent', 'expert', 'important', 'action']


def charger(nom):
    with open(os.path.join(DONNEES, nom), encoding='utf-8') as f:
        return [json.loads(l) for l in f if l.strip()]


def vecteurs(textes):
    cache = {}
    if os.path.exists(CACHE):
        with open(CACHE, encoding='utf-8') as f:
            cache = json.load(f)
    cle = lambda t: MODELE + '|' + t
    manque = sorted({t for t in textes if cle(t) not in cache})
    for i in range(0, len(manque), 64):
        lot = manque[i:i + 64]
        req = urllib.request.Request('http://127.0.0.1:11434/api/embed', headers={'Content-Type': 'application/json'},
                                     data=json.dumps({'model': MODELE, 'input': lot}).encode())
        with urllib.request.urlopen(req, timeout=300) as r:
            for t, v in zip(lot, json.loads(r.read())['embeddings']):
                cache[cle(t)] = v
    if manque:
        with open(CACHE, 'w', encoding='utf-8') as f:
            json.dump(cache, f)
    m = np.array([cache[cle(t)] for t in textes], dtype=np.float32)
    return m / np.linalg.norm(m, axis=1, keepdims=True)


def traits(ex, avec_precedente):
    d = vecteurs([e['demande'] for e in ex])
    if not avec_precedente:
        return d
    p = vecteurs([e.get('precedente') or e['demande'] for e in ex])
    a = np.array([[1.0 if e.get('precedente') else 0.0] for e in ex], dtype=np.float32)
    return np.hstack([d, p * a * 0.5])  # la demande d'avant compte, mais moins


def knn(xa, ya, xt, k=5):
    s = xt @ xa.T
    proba = np.zeros((len(xt), len(TYPES)))
    for i in range(len(xt)):
        idx = np.argsort(-s[i])[:k]
        for j in idx:
            proba[i, ya[j]] += max(s[i, j], 0) ** 4  # voisins très proches = plus de poids
    proba /= proba.sum(1, keepdims=True) + 1e-9
    return proba


def logistique(xa, ya, xt, l2=1e-3, iters=400, pas=2.0):
    n, d = xa.shape
    W = np.zeros((d + 1, len(TYPES)))
    X = np.hstack([xa, np.ones((n, 1))]); Y = np.eye(len(TYPES))[ya]
    poids = 1.0 / np.bincount(ya, minlength=len(TYPES))[ya]; poids *= n / poids.sum()  # classes rares équilibrées
    for _ in range(iters):
        z = X @ W; z -= z.max(1, keepdims=True); p = np.exp(z); p /= p.sum(1, keepdims=True)
        g = X.T @ ((p - Y) * poids[:, None]) / n + l2 * W
        W -= pas * g
    z = np.hstack([xt, np.ones((len(xt), 1))]) @ W; z -= z.max(1, keepdims=True); p = np.exp(z)
    return p / p.sum(1, keepdims=True)


def plis(y, k, graine):
    r = random.Random(graine); f = [[] for _ in range(k)]
    for c in set(y):
        idx = [i for i in range(len(y)) if y[i] == c]; r.shuffle(idx)
        for n, i in enumerate(idx):
            f[n % k].append(i)
    return f


def croisee(x, y, methode, k=10, graine=1):
    proba = np.zeros((len(y), len(TYPES)))
    for test in plis(list(y), k, graine):
        app = np.setdiff1d(np.arange(len(y)), test)
        proba[test] = methode(x[app], y[app], x[test])
    return proba


def main():
    sortie = sys.argv[sys.argv.index('--sortie') + 1] if '--sortie' in sys.argv else None
    banc = charger('exemples-entrainement.jsonl'); temoin = charger('exemples-temoin.jsonl')
    tout = banc + temoin
    y = np.array([TYPES.index(e['type']) for e in tout]); nb = len(banc)
    t0 = time.time(); traits(tout, True); t_vec = time.time() - t0
    # temps d'UNE demande (vecteur seul, modèle déjà chargé)
    t0 = time.time(); vecteurs(['essai de vitesse %f' % time.time()]); t_une = time.time() - t0
    print(f'vecteurs : {t_vec:.1f} s pour tout ({len(tout)} exemples), {t_une*1000:.0f} ms pour une demande neuve')
    res = {}
    for nom_t, avec in [('demande seule', False), ('demande + précédente', True)]:
        x = traits(tout, avec)
        for nom_m, m in [('5 voisins', knn), ('logistique', logistique)]:
            t0 = time.time()
            p = np.mean([croisee(x, y, m, graine=g) for g in (1, 2, 3)], axis=0)  # 3 tirages des plis
            pred = p.argmax(1); conf = p.max(1)
            ok_banc = int((pred[:nb] == y[:nb]).sum()); ok_t = int((pred[nb:] == y[nb:]).sum())
            # généralisation honnête : appris sur les 384 seulement, testé sur les 70 témoins
            pt = m(x[:nb], y[:nb], x[nb:]); ok_temoin_seul = int((pt.argmax(1) == y[nb:]).sum())
            print(f'{nom_t:22} {nom_m:11}: banc {ok_banc}/{nb}, témoins (croisée) {ok_t}/{len(temoin)}, '
                  f'appris sur 384 -> témoins {ok_temoin_seul}/{len(temoin)}  ({time.time()-t0:.1f} s)')
            for seuil in (0.8, 0.9, 0.95):
                s = conf[:nb] >= seuil
                print(f'      sûr à {seuil:.2f} : {int(s.sum())}/{nb} exemples tranchés, dont {int((pred[:nb][s] == y[:nb][s]).sum())} justes')
            res[f'{nom_t}|{nom_m}'] = [{'demande': e['demande'], 'attendu': e['type'], 'predit': TYPES[int(pred[i])],
                                         'confiance': round(float(conf[i]), 4)} for i, e in enumerate(tout)]
    if sortie:
        with open(sortie, 'w', encoding='utf-8') as f:
            json.dump(res, f, ensure_ascii=False)


if __name__ == '__main__':
    main()
