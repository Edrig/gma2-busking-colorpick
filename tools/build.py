"""Construit la page des réglages et l'intègre au plugin.

  python3 tools/build.py

- lit les clés de réglage dans gma2/plugins/ColorPick.lua (CFG.KEYS)
- remplit src/page.html (réglages d'exemple = gma2/plugins/ColorPick_config.txt)
- écrit index.html (GitHub Pages, aussi utilisable hors ligne)
- intègre la page dans ColorPick.lua (CFG.WEB.HTML, pour LUA "CP('WEB')")
- refait dist/ColorPick_grandMA2.zip (gma2/plugins + gma2/importexport + LISEZMOI.txt)
"""
import json, os, re, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LUA = os.path.join(ROOT, 'gma2/plugins/ColorPick.lua')
CFG = os.path.join(ROOT, 'gma2/plugins/ColorPick_config.txt')

VERSION = open(os.path.join(ROOT, 'VERSION'), encoding='utf-8').read().strip()
lua = open(LUA, encoding='utf-8').read()
# numéro de version : fichier VERSION -> plugin (CP_VERSION + en-tête) et page
lua = re.sub(r'CP_VERSION = "[^"]*"', 'CP_VERSION = "' + VERSION + '"', lua, count=1)
lua = re.sub(r'-- Version [0-9][^ ]* \(', '-- Version ' + VERSION + ' (', lua, count=1)
blk = lua[lua.index('CFG.KEYS = {'):]
blk = blk[:blk.index('\n}\n')]
num = lambda x: int(float(x)) if float(x).is_integer() else float(x)
keys = []
for m in re.finditer(r'\{\s*"(\w+)",\s*"(\w+)",\s*"(\w+)",\s*(.+?),\s*(\{[^}]*\}|[\w.]+|nil),\s*"((?:[^"\\]|\\.)*)"\s*\}', blk):
    s, k, var, a, b, d = m.groups()
    d = d.replace('\\"', '"'); a = a.strip()
    if a in ('"bool"', '"opt"', '"preset"', '"range"', '"enum"'):
        t = a.strip('"'); e = {'s': s, 'k': k, 't': t, 'd': d}
        if t == 'enum': e['list'] = re.findall(r'"(\w+)"', b)
    elif a == 'nil': e = {'s': s, 'k': k, 't': 'str', 'd': d}
    else: e = {'s': s, 'k': k, 't': 'num', 'min': num(a), 'max': num(b), 'd': d}
    keys.append(e)

cfg = open(CFG, encoding='utf-8').read()
body = open(os.path.join(ROOT, 'src/page.html'), encoding='utf-8').read() \
    .replace('__DEFAULT__', json.dumps(cfg, ensure_ascii=False)) \
    .replace('__KEYS__', json.dumps(keys, ensure_ascii=False, separators=(',', ':'))) \
    .replace('__VERSION__', VERSION)
page = '<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">\n' + body + '\n</html>'
open(os.path.join(ROOT, 'index.html'), 'w', encoding='utf-8').write(page)

assert ']=====]' not in page
a = lua.index('CFG.WEB.HTML = [=====[') + len('CFG.WEB.HTML = [=====[')
b = lua.index(']=====]', a)
open(LUA, 'w', encoding='utf-8').write(lua[:a] + page + lua[b:])

# pack : arborescence gma2/ (à copier tel quel à la racine d'une clé USB, ou son contenu
# dans le dossier gma2_V_3.x.x d'onPC), plus la page et le mode d'emploi
os.makedirs(os.path.join(ROOT, 'dist'), exist_ok=True)
with zipfile.ZipFile(os.path.join(ROOT, 'dist/ColorPick_grandMA2.zip'), 'w', zipfile.ZIP_DEFLATED) as z:
    z.write(os.path.join(ROOT, 'LISEZMOI.txt'), 'LISEZMOI.txt')
    z.write(os.path.join(ROOT, 'index.html'), 'ColorPick_reglages.html')
    for sub in ('plugins', 'importexport'):
        d = os.path.join(ROOT, 'gma2', sub)
        for f in sorted(os.listdir(d)):
            z.write(os.path.join(d, f), 'gma2/' + sub + '/' + f)
print('version', VERSION, ';', len(keys), 'clés ; index.html', len(page), 'octets ; plugin et zip à jour')
