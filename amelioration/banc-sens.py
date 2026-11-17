# -*- coding: utf-8 -*-
r"""Compare des modèles de « sens » (embeddings) sur le banc du carnet de commandes, SANS toucher aux fichiers du carnet.
(17/11/2026, idée n°49, source 6 : bge-m3 de Hugging Face contre paraphrase-multilingual.)

  python amelioration\banc-sens.py paraphrase-multilingual bge-m3
Les vecteurs de chaque modèle sont calculés dans un dossier temporaire ; le carnet réel n'est pas modifié.
"""
import importlib.util, json, os, shutil, sys, tempfile, time

ICI = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('carnet_commandes', os.path.join(ICI, '..', 'outils', 'carnet-commandes.py'))
cc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cc)


def mesurer(modele):
    vrai_sens, vraies_sources = cc.SENS, cc.SOURCES
    dossier = tempfile.mkdtemp()
    try:
        # copie des sources SANS leurs vecteurs, puis tous les vecteurs du modèle testé dans un seul fichier
        os.makedirs(os.path.join(dossier, 'sources'))
        for nom in os.listdir(vraies_sources):
            if nom.endswith('.json') and not nom.endswith('-sens.json'):
                shutil.copy(os.path.join(vraies_sources, nom), os.path.join(dossier, 'sources', nom))
        cc.SOURCES = os.path.join(dossier, 'sources')
        cc.SENS = os.path.join(dossier, 'sens.json')
        cc.MODELE_SENS = modele
        pages, _ = cc.charger_tout()
        t0 = time.time()
        vs = {}
        for i in range(0, len(pages), 32):
            lot = pages[i:i + 32]
            for p, v in zip(lot, cc.vecteurs([cc.texte_sens(p)[:1500] for p in lot])):
                vs[p['cle']] = v
        duree = time.time() - t0
        with open(cc.SENS, 'w', encoding='utf-8') as f:
            json.dump({'modele': modele, 'vecteurs': vs}, f)
        t1 = time.time()
        res = cc.banc(cc.BANC + cc.BANC_SOURCES, ('sens', 'mixte'), afficher=False)
        par_question = (time.time() - t1) / (2 * len(cc.BANC + cc.BANC_SOURCES))
        return res, duree, par_question, len(pages)
    finally:
        cc.SENS, cc.SOURCES = vrai_sens, vraies_sources
        shutil.rmtree(dossier, ignore_errors=True)


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    n = len(cc.BANC + cc.BANC_SOURCES)
    for arg in sys.argv[1:]:
        # « bge-m3@0.4,0.55,0.35 » = modèle@fond,seuil,poids des mots
        modele, _, reglage = arg.partition('@')
        if reglage:
            cc.FOND_SENS, cc.SEUIL_SENS, cc.POIDS_MOTS = (float(x) for x in reglage.split(','))
        else:
            cc.FOND_SENS, cc.SEUIL_SENS, cc.POIDS_MOTS = 0.2, 0.45, 0.35
        res, duree, pq, nb = mesurer(modele)
        modele = arg
        print(f"{modele:26} sens : top1 {res['sens'][0]}/{n}, top3 {res['sens'][1]}/{n} | mixte : top1 {res['mixte'][0]}/{n}, top3 {res['mixte'][1]}/{n}"
              f" | {nb} pages vectorisées en {duree:.0f} s, {pq:.2f} s par question")
