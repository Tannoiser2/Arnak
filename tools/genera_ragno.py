# Aggiunge a data/tessere.json il Tempio del Ragno (Sentieri Tortuosi). Misure in pixel sul tabellone 2048x2048.
import json, os, sys
from PIL import Image
QUI = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(QUI, '..')
SRC = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/'
def P(x, y): return [round(x / 2048, 4), round(y / 2048, 4)]
M, B, T, F, G = 'moneta', 'bussola', 'tavoletta', 'freccia', 'gioiello'
def c(x, y, *a, **kw):
    d = {}
    for k in a: d[k] = d.get(k, 0) + 1
    return {'costo': d, 'pos': P(x, y), **kw}
g = lambda **k: [{'g': k}]
NoM = [{'speciale': 'assistente_nuovo_o_oro'}]
ESILIA, MIGLIORA, PESCA = {'esilia': 1}, {'migliora': 1}, {'pesca': 1}
USA_ORO = {'speciale': 'assistente_della_riserva', 'oro': True, 'resta': True}
def cas(pos, costi, su, lente, lp, quad, qp, slot=(), oscura=False):
    d = {'costo': costi[0]['costo'], 'costi': costi, 'pos': P(*pos), 'su': su, 'bonus': '0',
         'lente': lente, 'lente_punti': lp, 'quaderno': quad, 'quaderno_punti': qp}
    if slot: d['tessere'] = [{'pos': P(x, y), 'gioc': n} for x, y, n in slot]
    if oscura: d['oscura'] = True
    return d
def riga(n, caselle):
    return {'riga': n, 'caselle': caselle, 'lente': [], 'lente_punti': 0, 'quaderno': [], 'quaderno_punti': 0}
ricerca = [
 riga(1, [cas((1250, 1740), [c(1310, 1845, B, F), c(1480, 1845, T, T, viaggio=['stivale'])], [[0, [0]], [1, [0]]], g(moneta=1), 1, NoM, 0)]),
 riga(2, [cas((1115, 1580), [c(1128, 1677, F, brucia=1)], [[0, [0]]], [ESILIA], 3, [PESCA], 3),
          cas((1610, 1575), [c(1522, 1675, G)], [[1, [0]]], g(tavoletta=1), 3, g(tavoletta=1), 3)]),
 riga(3, [cas((1110, 1445), [c(1110, 1480, T, G)], [[0, [0]]], g(tavoletta=1), 5, NoM, 4, [(1110, 1390, 2)]),
          cas((1580, 1400), [c(1615, 1477, T, T, F)], [[0, [1]], [1, [0]]], g(bussola=1), 5, NoM, 4, [(1750, 1395, 2)])]),
 riga(4, [cas((1150, 1235), [c(1110, 1300, T, F, G), c(1510, 1312, F, G, viaggio=['stivale'])], [[0, [0]], [1, [0]]], NoM, 8, [USA_ORO], 8, [(1280, 1220, 2)]),
          cas((1915, 1195), [c(1907, 1302, B, T, idolo=1)], [[2, [0]]], g(tavoletta=1), 9, [{'attiva': {'livello': 'campo'}}], 8)]),
 riga(5, [cas((1110, 1040), [c(1115, 1122, T, F, viaggio=['aereo'])], [[0, [0]]], [PESCA], 12, [MIGLIORA], 11),
          cas((1525, 1030), [c(1515, 1125, T, T, G)], [[1, [0]]], g(tavoletta=1), 12, g(tavoletta=1), 11),
          cas((1907, 1040), [c(1907, 1125, M, T, G)], [[1, [1]]], NoM, 11, g(bussola=2), 12)]),
 riga(6, [cas((1107, 790), [c(1115, 950, M, T, F, viaggio=['stivale'])], [[0, [0]]], [ESILIA, {'g': {T: 1}}], 14, NoM, 16, oscura=True),
          cas((1600, 830), [c(1515, 940, F, G), c(1907, 945, M, F, G)], [[0, [1]]], [{'speciale': 'ricarica_dono'}], 15, NoM, 17, oscura=True)]),
 riga(7, [cas((1880, 655), [c(1165, 748, M, F, G), c(1727, 765, T, F, F)], [], g(tavoletta=1), 20, [MIGLIORA, MIGLIORA], 22,
              [(1365, 680, 3), (1490, 680, 2), (1655, 680, 2), (1780, 680, 4)], oscura=True)]),
]
PILE = [{'punti': 11, 'costi': [0, 1, 2], 'pos': P(1800, 225)}, {'punti': 6, 'costi': [0, 1], 'pos': P(1735, 300)}, {'punti': 6, 'costi': [1, 2], 'pos': P(1865, 300)},
        {'punti': 2, 'costi': [0], 'pos': P(1670, 380)}, {'punti': 2, 'costi': [1], 'pos': P(1800, 380)}, {'punti': 2, 'costi': [2], 'pos': P(1930, 380)}]
tempio = {'costo': {G: 3}, 'costo_pos': P(1740, 605),
          'spazi': [{'punti': p, 'pos': P(x, 575)} for p, x in zip((31, 29, 28, 27), (1650, 1730, 1808, 1885))],
          'costi_tessere': [{M: 1, T: 2}, {G: 1}, {B: 1, F: 1}], 'pile': PILE}
COLORI = ['blu', 'rosso', 'giallo', 'verde']
def altare(punti, riga_, carta, xs, y):
    return {'punti': punti, 'riga': riga_, 'pos': P(*carta), 'spazi': {col: P(x, y) for col, x in zip(COLORI, xs)}}
altari = [altare(4, 6, (1360, 950), (1285, 1335, 1385, 1435), 1095),
          altare(3, 5, (1745, 1110), (1677, 1725, 1775, 1825), 1255),
          altare(3, 3, (1360, 1500), (1295, 1342, 1392, 1442), 1650),
          altare(2, 2, (1945, 1650), (1865, 1915, 1960, 2010), 1795),
          altare(2, 1, (1740, 1830), (1660, 1705, 1750, 1795), 1985)]
def campo(i, x, eff, spazi, oscuro=None):
    d = {'id': 'c%d' % i, 'effetto': eff, 'pos': P(x, 1630), 'spazi': spazi}
    if oscuro: d['oscuro'] = oscuro
    return d
OSC = {'oscura': 1}
ragno = {
 'nome': 'Tempio del Ragno', 'img': 'res://assets/plance/tempio_ragno.webp', 'quadrato': True, 'esp': 'sentieri', 'dim': [2400, 2400],
 'anteprima': [1500, 0, 548, 420], 'partenza': P(1395, 1935),
 'fila': {'slot_x': [P(x, 0)[0] for x in (130, 380, 630, 880, 1130, 1380)], 'y': P(0, 275)[1], 'largh': 0.092,
          'luna_x': [P(x, 0)[0] for x in (255, 505, 755, 1005, 1255)], 'luna_y': [P(0, 60)[1], P(0, 420)[1]],
          'mazzi': {'artefatti': P(70, 92), 'esilio_a': P(385, 92), 'paura': P(885, 92), 'esilio_o': P(1135, 92), 'oggetti': P(1385, 92)}},
 'campo': [campo(1, 120, g(moneta=2), [['stivale'], ['auto']]),
           campo(2, 330, g(bussola=2), [['stivale'], ['auto']]),
           campo(3, 530, g(tavoletta=2), [['stivale'], ['aereo']], [{'brucia': 1}, OSC]),
           campo(4, 730, g(freccia=1), [['stivale'], ['barca']]),
           campo(5, 920, [{'scambio': {'paga': {M: 1}, 'poi': g(gioiello=1)}}], [['stivale'], ['barca']])],
 'spazi_campo': [['stivale'], ['stivale', 'stivale']],
 'livello1': [{'id': 'l1a', 'riga': 1, 'costo': ['barca'], 'pos': P(145, 1450)},
              {'id': 'l1b', 'riga': 1, 'costo': ['auto'], 'pos': P(390, 1378)},
              {'id': 'l1c', 'riga': 1, 'costo': ['auto'], 'pos': P(640, 1425)},
              {'id': 'l1d', 'riga': 1, 'costo': ['stivale', 'stivale'], 'pos': P(880, 1435), 'oscuro': [{'scambio': {'paga': {M: 1}, 'poi': [OSC]}}], 'oscuro_pos': P(975, 1450)},
              {'id': 'l1e', 'riga': 2, 'costo': ['barca'], 'pos': P(135, 1095)},
              {'id': 'l1f', 'riga': 2, 'costo': ['barca'], 'pos': P(385, 1070)},
              {'id': 'l1g', 'riga': 2, 'costo': ['auto'], 'pos': P(620, 1120)},
              {'id': 'l1h', 'riga': 2, 'costo': ['aereo'], 'pos': P(885, 1125), 'oscuro': [{'paura': 1}, OSC], 'oscuro_pos': P(970, 1135)}],
 'livello2': [{'id': 'l2a', 'riga': 3, 'costo': ['barca', 'barca'], 'pos': P(135, 725)},
              {'id': 'l2b', 'riga': 3, 'costo': ['auto', 'barca'], 'pos': P(385, 705)},
              {'id': 'l2c', 'riga': 3, 'costo': ['auto', 'auto'], 'pos': P(625, 685)},
              {'id': 'l2d', 'riga': 3, 'costo': ['stivale', 'auto', 'barca'], 'pos': P(865, 730), 'oscuro': [OSC], 'oscuro_pos': P(955, 745)}],
 'scoperta': {'1': {B: 3}, '2': {B: 6}},
 'ricerca': ricerca, 'tempio': tempio, 'altari': altari,
 'oscure': {'valori': [-1, -2, -2, -3, -3, -4, -5], 'pos': [P(x, 1935) for x in (150, 296, 440, 590, 736, 884, 1030)]},
}
p = os.path.join(R, 'data', 'tessere.json'); t = json.load(open(p))
t['tabellone']['ragno'] = ragno
Image.open(os.path.join(SRC, 'tessere/fronte/Spider Temple.webp')).convert('RGB').save(os.path.join(R, 'assets', 'plance', 'tempio_ragno.webp'), quality=88)
json.dump(t, open(p, 'w'), ensure_ascii=False, indent=1)
print('ok', sum(len(r['caselle']) for r in ricerca), 'caselle')
