# -*- coding: utf-8 -*-
"""Pixel art net, sans flou : python reduire-pixels.py <bande_geante.png> <F> <W> <sortie.png>
L'image géante (rendue lissée, F fois plus grande) est réduite bloc par bloc, sans aucun mélange de couleurs :
- vide si moins de la moitié du bloc est couverte ;
- couleur exacte du TRAIT (contour, pupille) si le trait domine le bloc ;
- blanc pur si le blanc domine (reflets) ;
- sinon la couleur de remplissage du bloc (dégradé crème -> turquoise), calculée sur le remplissage SEUL.
Puis nettoyage : un pixel de trait « en cul-de-sac » (1 seul voisin de trait) est une encoche -> remplacé."""
import sys
from PIL import Image

src = Image.open(sys.argv[1]).convert("RGBA")
F, W = int(sys.argv[2]), int(sys.argv[3])
TRAIT = (0x4a, 0x3f, 0x8c)
BLANC = (255, 255, 255)
n = src.size[0] // (W * F)
px = src.load()


def proche(c, ref, tol):
    return abs(c[0] - ref[0]) + abs(c[1] - ref[1]) + abs(c[2] - ref[2]) <= tol


out = Image.new("RGBA", (W * n, W), (0, 0, 0, 0))
for k in range(n):
    grille = [[None] * W for _ in range(W)]
    for y in range(W):
        for x in range(W):
            couvert = trait = blanc = 0
            rem = []; nb = 0
            for dy in range(F):
                for dx in range(F):
                    r, g, b, a = px[(k * W + x) * F + dx, y * F + dy]
                    if a < 128:
                        continue
                    couvert += 1
                    if proche((r, g, b), TRAIT, 90):
                        trait += 1
                    elif r > 240 and g > 240 and b > 240:
                        blanc += 1
                    else:
                        rem.append((r, g, b)); nb += 1
            if couvert < 0.5 * F * F:
                continue
            if trait >= max(blanc, nb):
                grille[y][x] = TRAIT
            elif blanc >= nb:
                grille[y][x] = BLANC
            else:
                grille[y][x] = tuple(sorted(c[i] for c in rem)[nb // 2] for i in range(3))   # médiane : vraie couleur du dégradé, sans les mélanges
    for _ in range(2):   # nettoyage des encoches
        for y in range(W):
            for x in range(W):
                if grille[y][x] != TRAIT:
                    continue
                vois = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
                vois = [grille[b][a] if 0 <= a < W and 0 <= b < W else None for a, b in vois]
                if sum(1 for v in vois if v == TRAIT) <= 1:
                    autres = [v for v in vois if v not in (None, TRAIT)]
                    if len(autres) >= 2:
                        grille[y][x] = max(set(autres), key=autres.count)
    for y in range(W):
        for x in range(W):
            if grille[y][x]:
                out.putpixel((k * W + x, y), grille[y][x] + (255,))
out.save(sys.argv[4])
print(n, "images de", W, "px")


