"""Masques ronds des boutons ColorPick grandMA3 (gma3_library/media/images).

Noir opaque hors du cercle ; zones transparentes là où la couleur de fond de
l'apparence doit se voir. 1 anneau, 2 disque, dégradé (_deg), odd-even (_oe).
"""
from PIL import Image, ImageDraw
import math, os

SIZE, SS = 128, 4
OUT = os.path.join(os.path.dirname(__file__), '..', 'gma3', 'gma3_library', 'media', 'images')
BG, INNER = (0, 0, 0, 255), (18, 18, 18, 255)

def mask(kind, filled):
    n = SIZE * SS
    im = Image.new('RGBA', (n, n), BG)
    d = ImageDraw.Draw(im)
    pad, ring = 4 * SS, 10 * SS
    d.ellipse([pad, pad, n - pad, n - pad], fill=(0, 0, 0, 0))
    if not filled:
        d.ellipse([pad + ring, pad + ring, n - pad - ring, n - pad - ring], fill=INNER)
    px = im.load()
    for y in range(n):
        for x in range(n):
            r, g, b, a = px[x, y]
            if a == 255:
                continue
            if kind == 'deg':           # la couleur s'éteint de gauche à droite
                px[x, y] = (0, 0, 0, int(210 * x / n))
            elif kind == 'oe':          # rayures : une bande sur deux assombrie
                px[x, y] = (0, 0, 0, 190 if (x // (n // 6)) % 2 else 0)
    im = im.resize((SIZE, SIZE), Image.LANCZOS)
    return im

os.makedirs(OUT, exist_ok=True)
for kind in ('', 'deg', 'oe'):
    for filled, nm in ((False, 'ring'), (True, 'disc')):
        f = f'cp_{nm}{"_" + kind if kind else ""}.png'
        mask(kind, filled).save(os.path.join(OUT, f))
        print(f)
