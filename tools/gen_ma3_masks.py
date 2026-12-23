"""Boutons carrés ColorPick grandMA3 (gma3_library/media/images).

- cp_<couleur>_<m>.png : carré déjà en couleur, fond transparent (couleurs par défaut
  et couleurs des boutons ; cp_p<n> = couleur n en pastel) ; pour les couleurs et le blanc, m 3 à 6 n'ont que la
  moitié A, l'autre est transparente : la couleur B du groupe se voit derrière ;
- cp_ring.png ... : masques génériques (noir hors du carré, transparent dedans), pour une
  couleur modifiée dans RÉGLAGES : la couleur vient alors du fond de l'apparence.
- cp_tf / td / tg / tw_<1-10>.png : boutons de timing (icône et valeur dessinées), éteint puis allumé pour
  chacune des 4 valeurs ; 9 et 10 : INPUT (calculatrice) ;
- cp_ts_<1-4>.png : sens de la vague, flèche gauche puis droite, éteint puis allumé.
m : 1 cadre, 2 plein, 3-4 dégradé (diagonale), 5-6 odd-even (moitié gauche).
"""
from PIL import Image, ImageDraw, ImageFont
import os

SIZE, SS = 128, 4
OUT = os.path.join(os.path.dirname(__file__), '..', 'gma3', 'gma3_library', 'media', 'images')
INNER = (18, 18, 18)
COLORS = {  # teintes des 15 couleurs par défaut (0-100), celles du layout LOS, puis couleurs des boutons (0-255)
    'c1': (100, 100, 100), 'c2': (100, 82, 62), 'c3': (68, 100, 96), 'c4': (100, 0, 0), 'c5': (100, 45, 0),
    'c6': (100, 100, 0), 'c7': (52, 100, 0), 'c8': (0, 100, 0), 'c9': (0, 100, 50), 'c10': (0, 100, 100),
    'c11': (0, 50, 100), 'c12': (0, 0, 100), 'c13': (50, 0, 100), 'c14': (100, 0, 100), 'c15': (100, 0, 50),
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

# boutons de timing : fondu (rampe), delay (barres en escalier), groupes (points), wings (miroir)
# couleurs du layout « Color » du StartShow : fade vert, delay orange, xgroup rouge, xwing cyan
TIMING = {'tf': (60, 220, 80), 'td': (255, 140, 20), 'tg': (255, 75, 75), 'tw': (40, 205, 235)}
def calc(d, u, c, hole, x, y, w, h):
    """Calculatrice : écran et 3 x 3 touches découpés dans le boîtier."""
    d.rounded_rectangle(u(x, y, x + w, y + h), w * 0.14 * SS, fill=c)
    g = w * 0.13
    d.rectangle(u(x + g, y + g, x + w - g, y + h * 0.31), fill=hole)
    k = (w - 4 * g) / 3
    top = y + h * 0.31 + g * 0.9
    gy = (y + h - g - top - 3 * k) / 2 if y + h - g - top > 3 * k else g * 0.5
    kh = (y + h - g - top - 2 * gy) / 3
    for i in range(3):
        for j in range(3):
            d.rectangle(u(x + g + i * (k + g), top + j * (kh + gy), x + g + i * (k + g) + k, top + j * (kh + gy) + kh), fill=hole)

VALUES = {'tf': (0, 1, 2, 3), 'td': (0, 1, 2, 3), 'tg': (0, 2, 3, 4), 'tw': (0, 2, 4, 6)}
def font(size):
    for nm in ('arialbd.ttf', 'DejaVuSans-Bold.ttf'):
        try:
            return ImageFont.truetype(nm, size * SS)
        except OSError:
            pass
    raise SystemExit('police Arial ou DejaVu introuvable')

def timing(kind, rgb, on, val):
    """val : valeur dessinée dans le bouton ; None = INPUT (calculatrice)."""
    n = SIZE * SS
    im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = lambda *v: [round(x * SS) for x in v]
    dark = tuple(int(c * 0.14) + 10 for c in rgb) + (255,)
    full = tuple(int(c * 0.55) for c in rgb) + (255,)
    bg = full if on else dark
    d.rounded_rectangle(u(3, 3, 125, 125), 30 * SS, fill=bg,
                        outline=(255, 255, 255, 255) if on else full, width=(6 if on else 3) * SS)
    c = (255, 255, 255, 255) if on else tuple(rgb) + (255,)
    soft = tuple((x + y) // 2 for x, y in zip(c, bg))
    if kind == 'ts':
        f = lambda x: 128 - x if val == 'G' else x
        d.polygon(u(f(26), 52, f(64), 52, f(64), 32, f(104), 64, f(64), 96, f(64), 76, f(26), 76), fill=c)
    elif val is None:
        calc(d, u, c, bg, *((43, 14, 42, 54) if on else (36, 25, 56, 78)))
    else:
        if kind == 'tf':      # rampe de plus en plus longue ; 0 = marche (CUT)
            x = 34 + 20 * val
            d.polygon(u(24, 50, x, 20, 104, 20, 104, 50) if val else u(64, 50, 64, 20, 104, 20, 104, 50), fill=c)
            if not val:
                d.rectangle(u(24, 46, 64, 50), fill=c)
        elif kind == 'td':    # départs de plus en plus décalés ; 0 = tous ensemble
            for i in range(4):
                x = 28 + i * 5 * val
                d.rounded_rectangle(u(x, 18 + i * 9, x + (27 if val else 72), 24 + i * 9), 3 * SS, fill=c)
        elif kind == 'tg':    # un projecteur sur n en plein ; 0 = tous
            for i in range(8):
                x, y = 27 + (i % 4) * 20, 17 + (i // 4) * 19
                box = u(x, y, x + 14, y + 14)
                if not val or i % val == 0:
                    d.ellipse(box, fill=c)
                else:
                    d.ellipse(box, outline=soft, width=3 * SS)
        else:                 # sens de la vague : une flèche par wing, en miroir
            k = max(val, 1)
            w = 84 / k
            for i in range(k):
                x0, x1 = 22 + i * w + 1.5, 22 + (i + 1) * w - 1.5
                if k == 1:
                    x0, x1 = 40, 88
                a, b = (x0, x1) if i % 2 == 0 else (x1, x0)
                d.polygon(u(a, 18, a, 50, b, 34), fill=c)
        d.text((64 * SS, 85 * SS), str(val), font=font(58), anchor='mm', fill=(255, 255, 255, 255))
    return im.resize((SIZE, SIZE), Image.LANCZOS)
# m = 2 x rang - 1 (éteint) ou 2 x rang (allumé) ; rangs 1 à 4 = valeurs, 5 = INPUT
for key, rgb in TIMING.items():
    for i, val in enumerate(VALUES[key] + (None,)):
        for on in (False, True):
            timing(key, rgb, on, val).save(os.path.join(OUT, f'cp_{key}_{2 * i + 1 + on}.png'))
for i, val in enumerate('GD'):
    for on in (False, True):
        timing('ts', TIMING['td'], on, val).save(os.path.join(OUT, f'cp_ts_{2 * i + 1 + on}.png'))
print(len(os.listdir(OUT)), 'images')
