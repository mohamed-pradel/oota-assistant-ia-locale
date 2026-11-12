# -*- coding: utf-8 -*-
"""Fabrique les images (frames) de l'animation du logo oOTA pour la console.
Usage : python frames.py <taille_px> <sortie.png> [crisp|aa]
Toutes les frames sont posées côte à côte dans une page, Edge fait UNE capture, on découpe ensuite."""
import os, subprocess, sys, math

W = int(sys.argv[1])
SORTIE = os.path.abspath(sys.argv[2])
RENDU = sys.argv[3] if len(sys.argv) > 3 else "crisp"
ICI = os.path.dirname(os.path.abspath(__file__))
TRAIT = "#4a3f8c"


def ressort(t):
    """0 -> 1 avec un petit dépassement (comme le cubic-bezier « bounce » du site)."""
    return 1 - math.cos(t * math.pi * 1.5) * math.exp(-4 * t)


def logo(rot=0.0, echelle=1.0, oeil=1.0, b1=(0.0, 1.0), b2=(0.0, 1.0), regard=(0.0, 0.0)):
    ex, ey = regard
    def bulle(cx, cy, r, plein, etat):
        dy, op = etat
        if op <= 0.45:
            return ""
        style = 'fill="%s"' % TRAIT if plein else 'fill="none" stroke="%s" stroke-width="3.4"' % TRAIT
        return '<circle cx="%s" cy="%.2f" r="%s" %s />' % (cx, cy - dy, r, style)
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-4 -4 72 72" shape-rendering="{'crispEdges' if RENDU == 'crisp' else 'auto'}">
<defs>
<linearGradient id="l" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffefd2"/><stop offset=".55" stop-color="#ffe2b8"/><stop offset="1" stop-color="#00ffe7"/></linearGradient>
<radialGradient id="b" cx=".38" cy=".32" r=".75"><stop offset="0" stop-color="#fff"/><stop offset=".7" stop-color="#d9fffb"/><stop offset="1" stop-color="#8ff7ec"/></radialGradient>
</defs>
<g transform="translate(32 32) rotate({rot:.2f}) scale({echelle:.3f}) translate(-32 -32)">
<path d="M8 4H32A28 28 0 0 1 60 32V56A4 4 0 0 1 56 60H32A28 28 0 0 1 4 32V8A4 4 0 0 1 8 4Z" fill="url(#l)" stroke="{TRAIT}" stroke-width="5"/>
<circle cx="34" cy="35" r="14" fill="url(#b)" stroke="{TRAIT}" stroke-width="5"/>
<path d="M22.5 31.5A12 12 0 0 1 29 23.6" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/>
<g transform="translate({36.5 + ex:.2f} 36.5) scale(1 {oeil:.2f}) translate(-36.5 -36.5)">
<circle cx="36.5" cy="36.5" r="7.2" fill="{TRAIT}"/><circle cx="37.4" cy="35.6" r="2.1" fill="#fff"/></g>
{bulle(15.5, 16.5, 3.6, False, b1)}{bulle(25.5, 13.5, 3.2, True, b2)}
</g></svg>'''


# --- chronologie (≈ 70 ms par image) ---------------------------------------------------------
frames = []
# 1. apparition : le logo grandit en tournant, dépasse un peu (1,08 et -8°, comme le survol du site) puis se pose
N = 9
for i in range(N):
    t = (i + 1) / N
    k = ressort(t)
    frames.append(logo(rot=-8 * (1 - t) * (1 if t < 1 else 0) + (-8 * math.sin(t * math.pi) * 0.6), echelle=0.35 + 0.65 * k))
# 2. les bulles montent et s'effacent (animation « bubble » du site : -8 px, opacité 1 -> 0 ; la 2e a un temps de retard)
C = 7
for cycle in range(2):
    for i in range(C):
        t1 = i / (C - 1)
        t2 = max(0.0, (i - 2) / (C - 1))
        frames.append(logo(b1=(8 * t1, 1 - t1), b2=(4.5 * t2, 1 - t2 if i >= 2 else 1.0)))
# 3. l'œil regarde à droite, puis cligne (animation « blink » : scaleY 0,1)
for ex in (1.5, 3, 3, 1.5, 0):
    frames.append(logo(regard=(ex, 0)))
for sy in (0.6, 0.25, 0.25, 0.6, 1.0):
    frames.append(logo(oeil=sy))
frames.append(logo())   # image finale, fixe

html = "<!doctype html><html><head><style>html,body{margin:0;background:transparent}div{display:flex}svg{display:block;width:%dpx;height:%dpx;flex:none}</style></head><body><div>%s</div></body></html>" % (W, W, "".join(frames))
page = os.path.join(ICI, "frames.html")
open(page, "w", encoding="utf-8").write(html)
edge = os.path.join(os.environ["ProgramFiles(x86)"], r"Microsoft\Edge\Application\msedge.exe")
subprocess.run([edge, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000",
                "--force-device-scale-factor=1", "--window-size=%d,%d" % (W * len(frames), W),
                "--user-data-dir=" + os.path.join(ICI, "edgeprofil"), "--screenshot=" + SORTIE, "file:///" + page.replace("\\", "/")],
               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)
print(len(frames), "images")






