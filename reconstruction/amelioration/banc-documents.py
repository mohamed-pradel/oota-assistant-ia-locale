# -*- coding: utf-8 -*-
"""Banc de la recherche dans les documents (idées n°10 et 11).

  python -I banc-documents.py [poids_mots ...] [--tri | --les-deux]
      ex. : python -I banc-documents.py 0.4 --les-deux     (sans puis avec le second tri du petit modèle)
  (variable OOTA_CONNAISSANCES_DIR = dossier d'un autre index à tester)

Pour chaque question de donnees\\banc-documents.json : rang du bon fichier dans les 5 passages
que renvoie chercher() (au plus 2 par fichier). Affiche top 1, top 5 et le rang moyen inverse (MRR).
"""
import json, os, sys, time

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
import connaissances as c


def rang(meta, passages, attendus):
    for i, (k, _, _) in enumerate(passages, 1):
        if any(a.lower() in os.path.basename(meta["morceaux"][k]["f"]).lower() for a in attendus):
            return i
    return None


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    args = sys.argv[1:]
    modes = [True] if "--tri" in args else ([False, True] if "--les-deux" in args else [False])
    poids = [float(p) for p in args if not p.startswith("--")] or [c.POIDS_MOTS]
    banc = json.load(open(os.path.join(ICI, "donnees", "banc-documents.json"), encoding="utf-8"))["cas"]
    meta, vecs = c.charger()
    print("Index : %s (%d fichiers, %d morceaux, version %s)" % (c.STOCKAGE, len(meta["fichiers"]), len(meta["morceaux"]), meta.get("version", 1)))
    for p in poids:
        for tri in modes:
            debut, top1, top5, mrr, details, par_type = time.time(), 0, 0, 0.0, [], {}
            for cas in banc:
                r = rang(meta, c.resultats(meta, vecs, cas["q"], 5, p, tri), cas["attendu"])
                top1 += r == 1
                top5 += r is not None
                mrr += (1.0 / r) if r else 0.0
                t = par_type.setdefault(cas["type"], [0, 0])
                t[0] += r is not None
                t[1] += 1
                details.append("  %s %-5s %s" % ("✓" if r else "✗", "#%d" % r if r else "-", cas["q"]))
            n = len(banc)
            print("\nMots exacts %.2f, second tri %s : top 1 = %d/%d · top 5 = %d/%d · MRR = %.2f · %s · %.1f s par question"
                  % (p, "OUI" if tri else "non", top1, n, top5, n, mrr / n,
                     " · ".join("%s %d/%d" % (k, v[0], v[1]) for k, v in par_type.items()), (time.time() - debut) / n))
            print("\n".join(details))


if __name__ == "__main__":
    main()
