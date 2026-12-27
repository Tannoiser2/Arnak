# Copia e ridimensiona le immagini dal modulo TTS estratto verso assets/ (formato webp leggero).
import json, os, sys
from PIL import Image
SRC = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src'
DST = os.path.join(os.path.dirname(__file__), '..', 'assets')
def copia(rel, dst_rel, w):
    im = Image.open(os.path.join(SRC, rel))
    im = im.convert('RGBA') if im.mode in ('RGBA', 'LA', 'P') else im.convert('RGB')
    if im.width > w:
        im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    out = os.path.join(DST, dst_rel)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    im.save(out, 'WEBP', quality=86, method=4)
    return 'res://assets/' + dst_rel
data = os.path.join(os.path.dirname(__file__), '..', 'data')
carte = json.load(open(os.path.join(data, 'carte.json')))
for id_, c in carte['carte'].items():
    if c.get('img', '').startswith('carte/'):
        nome = os.path.basename(c['img'])
        c['img'] = copia('All Cards/fronte/' + nome, 'carte/' + nome.replace(' ', '_'), 520)
json.dump(carte, open(os.path.join(data, 'carte.json'), 'w'), ensure_ascii=False, indent=1)
tes = json.load(open(os.path.join(data, 'tessere.json')))
def tess(rel, w=420):
    if rel.startswith('res://'): return rel
    return copia(rel, 'tessere/' + rel.replace(' ', '_').replace('/fronte', '').replace('/retro', '_retro'), w)
for lista in ['guardiani', 'idoli', 'assistenti', 'siti1', 'siti2', 'bonus']:
    for t in tes[lista]:
        t['img'] = tess(t['img'])
        if 'img_oro' in t: t['img_oro'] = tess(t['img_oro'])
tes['retro_guardiano'] = tess(tes['retro_guardiano'])
tes['retro_idolo'] = tess(tes['retro_idolo'])
tes['tabellone']['uccello']['img'] = copia('tessere/fronte/Bird Temple.webp', 'plance/tempio_uccello.webp', 2400)
tes['immagini'] = {
    'rifornimento': copia('plance/rifornimento.webp', 'plance/rifornimento.webp', 2200),
    'plancia': copia('plance/base.webp', 'plance/plancia_base.webp', 1270),
    'moneta': copia('Coins/fronte/Custom_Token.webp' if os.path.exists(os.path.join(SRC,'Coins/fronte/Custom_Token.webp')) else [f for f in os.listdir(os.path.join(SRC,'Coins/fronte'))][0] and 'Coins/fronte/' + os.listdir(os.path.join(SRC,'Coins/fronte'))[0], 'gettoni/moneta.webp', 160),
}
for nome, cart in [('bussola', 'Compasses'), ('tavoletta', 'Tablets'), ('freccia', 'Arrowheads'), ('gioiello', 'Jewels'), ('paura_tessera', 'Fear Tokens')]:
    f = os.listdir(os.path.join(SRC, cart, 'fronte'))[0]
    tes['immagini'][nome] = copia(f'{cart}/fronte/{f}', f'gettoni/{nome}.webp', 160)
json.dump(tes, open(os.path.join(data, 'tessere.json'), 'w'), ensure_ascii=False, indent=1)
print('ok', len(carte['carte']))
