# Aggiunge a data/tessere.json i lati Serpente, Scimmia e Lucertola e prepara le immagini.
# Le misure sono in pixel sulla striscia del percorso (950x2705); la striscia sta a (1580,1044) sul tabellone 2400x3377.
import json, os, sys
from PIL import Image
QUI = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(QUI, '..')
SRC = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/tessere/fronte/'
K = 820 / 950
def P(x, y): return [round((1580 + x * K) / 2400, 4), round((1044 + y * K) / 3377, 4)]
M, B, T, F, G = 'moneta', 'bussola', 'tavoletta', 'freccia', 'gioiello'
def c(*a, **kw):
    d = {}
    for x in a: d[x] = d.get(x, 0) + 1
    return {'costo': d, **kw}
def cas(costi, pos, su, slot=(), **kw):
    """casella: costi = uno o più ponti; slot = tessere bonus [(x, y, giocatori minimi)]"""
    costi = costi if isinstance(costi, list) else [costi]
    d = {'costo': costi[0]['costo'], 'pos': P(*pos), 'su': su, **kw}
    if len(costi) > 1 or len(costi[0]) > 1: d['costi'] = costi
    d['tessere'] = [{'pos': P(x, y), 'gioc': n} for x, y, n in slot]
    return d
def riga(n, caselle, lente, lp, quad, qp, **kw):
    return {'riga': n, 'caselle': caselle, 'lente': lente, 'lente_punti': lp, 'quaderno': quad, 'quaderno_punti': qp, **kw}
g = lambda **k: [{'g': k}]
NUOVO, ORO, NoM = [{'assistente_nuovo': 1}], [{'migliora_assistente': 1}], [{'speciale': 'assistente_nuovo_o_oro'}]
MoB = [{'o': [g(moneta=1), g(bussola=1)]}]
PILE = [{'punti': 11, 'costi': [0, 1, 2]}, {'punti': 6, 'costi': [0, 1]}, {'punti': 6, 'costi': [1, 2]}, {'punti': 2, 'costi': [0]}, {'punti': 2, 'costi': [1]}, {'punti': 2, 'costi': [2]}]
def tempio(costo, punti, tess, y=607, dx=0):
    return {'costo': costo['costo'], 'spazi': [{'punti': p, 'pos': P(x + dx + 50, y)} for p, x in zip(punti, (183, 324, 470, 616))],
            'costi_tessere': [t['costo'] for t in tess], 'pile': PILE}
L = 1312   # inizio della metà bassa nelle immagini di lavoro
serpente = [
 riga(1, [cas(c(B,T,T), (210, L+1215), [0,1]), cas(c(G), (597, L+1215), [1,2])], g(moneta=1), 1, NUOVO, 0),
 riga(2, [cas(c(M,B,F), (149, L+995), [0], [(149,L+954,2)]), cas(c(T,G), (417, L+995), [0,1], [(417,L+954,3)]), cas(c(F,F), (660, L+995), [1], [(660,L+954,2)])], g(moneta=2), 2, [{'esilia':1}], 3),
 riga(3, [cas(c(T,T,F), (300, L+675), [0], [(149,L+676,2)]), cas(c(M,G), (510, L+675), [0], [(663,L+676,2)])], [{'pesca':1}], 3, ORO, 4),
 riga(4, [cas(c(idolo=1), (660, L+378), [0,1])], [{'speciale':'riscatta_assistente'}], 4, [{'ottieni':{'tipo':'artefatto','dove':'gioco'}}], 5),
 riga(5, [cas(c(F,F), (330, L+88), [0,1], [(149,L+88,4)]), cas(c(T,G), (530, L+88), [1], [(663,L+88,4)])], ORO, 5, [{'ricarica':1}], 8),
 riga(6, [cas(c(T,G), (149, 1175), [0], [(149,1133,2)]), cas(c(B,T,T,T), (410, 1133), [0], [(559,1133,2)])], [{'paura':1}], 10, [{'pesca':1}], 12),
 riga(7, [cas(c(M,T,F), (535, 850), [0], [(149,850,2),(410,850,3),(661,850,2)])], [{'paura':1}], 15, g(gioiello=1), 15),
]
scimmia = [
 riga(1, [cas(c(B,T,T), (135, L+1250), [0]), cas(c(G), (360, L+1250), [0,1]), cas(c(B,F), (640, L+1250), [1,2])], g(moneta=1), 1, NUOVO, 0),
 riga(2, [cas(c(M,G), (180, L+1035), [[0,[0]]]), cas(c(B,T,F), (455, L+1035), [[0,[0,1]]]), cas(c(T,G), (690, L+1035), [[0,[1]]])], [{'speciale':'assistente_della_riserva'}], 3, NoM, 0),
 riga(3, [cas([c(F, viaggio=['auto'], pos=P(298, L+850)), c(T,T, viaggio=['barca'], pos=P(583, L+850))], (230, L+785), [0], [(440, L+785, 2)], segrete=True)], g(bussola=1), 4, g(moneta=3), 1),
 riga(4, [cas(c(G), (680, L+510), [1], solo='quaderno')], [], 4, NoM, 2, solo='quaderno'),
 riga(5, [cas(c(T,T,F), (235, L+500), [0], solo='lente', artefatto=True), cas(c(T,F), (680, L+215), [0], solo='quaderno')], [{'speciale':'artefatto_ricerca'}], 5, g(bussola=1), 4),
 riga(6, [cas(c(M,T,G), (600, 1265), [0,1], [(393,1265,2)], segrete=True)], g(bussola=1), 8, [{'attiva':{'livello':'1'}}], 7),
 riga(7, [cas(c(G, brucia=1), (180, 1050), [0]), cas(c(B,T,F), (570, 1050), [0,1])], NoM, 9, [{'ricarica':2}], 9),
 riga(8, [cas(c(F,F, viaggio=['aereo']), (255, 820), [0]), cas(c(T,G, viaggio=['aereo']), (655, 820), [0])], g(bussola=1), 15, [{'pesca':1}], 16),
]
lucertola = [
 riga(1, [cas(c(T,T, viaggio=['stivale']), (150, L+1215), [0]), cas(c(F, viaggio=['stivale']), (412, L+1215), [0,1]), cas(c(B,B, viaggio=['stivale']), (675, L+1215), [1])], MoB, 1, NUOVO, 0),
 riga(2, [cas(c(B,G), (310, L+988), [0,1], [(154,L+988,2)]), cas(c(T,G), (510, L+988), [1,2], [(665,L+988,2)])], MoB, 2, NUOVO, 1),
 riga(3, [cas(c(F,F), (154, L+800), [0], [(154,L+753,2)]), cas(c(G), (415, L+770), [0]), cas(c(T,T,F), (665, L+800), [0], [(665,L+753,2)])], g(moneta=2), 3, [{'compra':{'tipo':'artefatto','sconto':{'bussola':2}}}], 3),
 riga(4, [cas(c(M,B,T), (167, L+470), [0], [(167,L+295,2)])], [{'pesca':1}], 4, ORO, 3),
 riga(5, [cas(c(F,G), (415, 1345), [0,1], [(166,1308,3),(332,1308,2),(498,1308,2),(664,1308,4)])], g(bussola=1), 8, ORO, 7),
 riga(6, [cas(c(T,T, idolo=1), (240, 1075), [0]), cas(c(M,G, viaggio=['stivale']), (660, 1075), [0])], g(bussola=1), 12, [{'speciale':'eruzione'}], 10),
 riga(7, [cas(c(T,F,F), (420, 850), [0], [(146,838,3),(300,838,2),(539,838,2),(692,838,4)])], [{'paura':2}], 20, [{'sconfiggi':{'gratis':True,'solo_mio_sito':True}}], 13),
]
p = os.path.join(R, 'data', 'tessere.json'); t = json.load(open(p)); u = t['tabellone']['uccello']
u['nome'] = 'Tempio dell\'Uccello'
import copy
base = {k: copy.deepcopy(u[k]) for k in ('campo', 'spazi_campo', 'livello1', 'livello2', 'scoperta')}
# sul lato Serpente alcuni siti hanno un viaggio diverso
for x in base['livello1'] + base['livello2']:
    x['costo'] = {'l1f': ['stivale', 'stivale'], 'l1g': ['aereo'], 'l2b': ['stivale', 'aereo'], 'l2c': ['auto', 'barca']}.get(x['id'], x['costo'])
def lato(id_, nome, ric, tem, **kw): t['tabellone'][id_] = {'nome': nome, 'img': f'res://assets/plance/tempio_{id_}.webp', **copy.deepcopy(base), 'ricerca': ric, 'tempio': tem, **kw}
lato('serpente', 'Tempio del Serpente', serpente, tempio(c(B,F,G), (23,21,20,19), [c(B,T,T), c(G), c(M,F)]), soccorso=P(397, L+378))
lato('scimmia', 'Tempio della Scimmia', scimmia, tempio(c(M,M,T,G), (23,21,20,19), [c(M,T,T), c(G), c(M,F)], 612), tempio_anticipato=True, artefatto={'pos': P(235, L+370), 'costo': 3, 'riga': 5})
lato('lucertola', 'Tempio della Lucertola', lucertola, tempio(c(G,G), (28,26,25,24), [c(M,B,T), c(G), c(T,F)], 610, 8), tempio_anticipato=True, guardiano={'pos': P(533, L+365), 'riga': 4})
json.dump(t, open(p, 'w'), ensure_ascii=False, indent=1)
S = Image.open(SRC + 'Snake Temple.webp').convert('RGB'); D = os.path.join(R, 'assets', 'plance')
S.save(D + '/tempio_serpente.webp', quality=84)
for id_, f in (('scimmia', 'Monkey Temple'), ('lucertola', 'Lizard Temple')):
    im = S.copy(); im.paste(Image.open(SRC + f + '.webp').convert('RGB').resize((820, 2334), Image.LANCZOS), (1580, 1044)); im.save(D + f'/tempio_{id_}.webp', quality=84)
print({k: len(v['ricerca']) for k, v in t['tabellone'].items()})
