"""Boutons carrés ColorPick grandMA3 (gma3_library/media/images).

- cp_<couleur>_<m>.png : carré déjà en couleur, fond transparent (couleurs par défaut
  et couleurs des boutons ; cp_p<n> = couleur n en pastel) ; pour les couleurs et le blanc, m 3 à 6 n'ont que la
  moitié A, l'autre est transparente : la couleur B du groupe se voit derrière ;
- cp_ring.png ... : masques génériques (noir hors du carré, transparent dedans), pour une
  couleur modifiée dans RÉGLAGES : la couleur vient alors du fond de l'apparence.
m : 1 cadre, 2 plein, 3-4 dégradé (diagonale), 5-6 odd-even (moitié gauche).
"""
from PIL import Image, ImageDraw
import os

SIZE, SS = 128, 4
OUT = os.path.join(os.path.dirname(__file__), '..', 'gma3', 'gma3_library', 'media', 'images')
INNER = (18, 18, 18)
COLORS = {  # 14 couleurs par défaut (0-100) puis couleurs des boutons (0-255)
    'c1': (100, 100, 100), 'c2': (60, 75, 100), 'c3': (100, 55, 10), 'c4': (100, 0, 0), 'c5': (100, 45, 0),
    'c6': (100, 90, 0), 'c7': (60, 100, 0), 'c8': (0, 100, 20), 'c9': (0, 90, 100), 'c10': (20, 55, 100),
    'c11': (0, 10, 100), 'c12': (55, 15, 90), 'c13': (100, 0, 80), 'c14': (100, 25, 45),
}
UI = {'white': (255, 255, 255), 'grey': (150, 150, 150), 'cyan': (80, 190, 255), 'orange': (255, 140, 0),
      'green': (40, 210, 80), 'purple': (175, 95, 235), 'pink': (255, 150, 205), 'red': (225, 30, 30)}

def shade(kind, x, y, n):
    """Part d'assombrissement (0 = couleur pleine, 1 = noir)."""
    return 0.75 if other_half(kind, x, y, n) else 0

def other_half(kind, x, y, n):
    """Le point est-il dans la moitié B ? deg : sous la diagonale ; oe : moitié droite."""
    return (kind == 'oe' and x >= n // 2) or (kind == 'deg' and x + y >= n)

def button(rgb, kind, filled, generic=False, fade=False):
    n = SIZE * SS
    pad, ring, rad = 3 * SS, 10 * SS, 8 * SS
    circ = Image.new('L', (n, n), 0)
    ImageDraw.Draw(circ).rounded_rectangle([pad, pad, n - pad, n - pad], rad, fill=255)
    inner = Image.new('L', (n, n), 0)
    if not filled:
        ImageDraw.Draw(inner).rounded_rectangle([pad + ring, pad + ring, n - pad - ring, n - pad - ring], rad // 2, fill=255)
    im = Image.new('RGBA', (n, n), (0, 0, 0, 0 if not generic else 255))
    px, cp, ip = im.load(), circ.load(), inner.load()
    for y in range(n):
        for x in range(n):
            if not cp[x, y]:
                continue
            if ip[x, y]:
                px[x, y] = INNER + (255,)
                continue
            if fade and kind:
                px[x, y] = tuple(rgb) + (0 if other_half(kind, x, y, n) else 255,)
                continue
            k = shade(kind, x, y, n)
            if generic:
                px[x, y] = (0, 0, 0, int(255 * k))
            else:
                px[x, y] = tuple(int(c * (1 - k)) for c in rgb) + (255,)
    return im.resize((SIZE, SIZE), Image.LANCZOS)

os.makedirs(OUT, exist_ok=True)
KINDS = [('', False), ('', True), ('deg', False), ('deg', True), ('oe', False), ('oe', True)]
NAMES = ['cp_ring.png', 'cp_disc.png', 'cp_ring_deg.png', 'cp_disc_deg.png', 'cp_ring_oe.png', 'cp_disc_oe.png']
for (kind, filled), nm in zip(KINDS, NAMES):
    button(None, kind, filled, generic=True).save(os.path.join(OUT, nm))
allc = {k: tuple(round(v * 2.55) for v in c) for k, c in COLORS.items()}
allc.update(UI)
# pastel : mélange vers le blanc, comme pastel_rgb (0.4) dans le plugin
PASTEL = 0.4
allc.update({'p' + k[1:]: tuple(round((v + (100 - v) * PASTEL) * 2.55) for v in c) for k, c in COLORS.items()})
for key, rgb in allc.items():
    for m, (kind, filled) in enumerate(KINDS, 1):
        button(rgb, kind, filled, fade=key not in UI or key == 'white').save(os.path.join(OUT, f'cp_{key}_{m}.png'))
print(len(os.listdir(OUT)), 'images')
