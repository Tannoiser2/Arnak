# Aggiunge a data/tessere.json il Tempio del Gufo (Sentieri Tortuosi) e i pezzi nuovi dell'espansione.
# Misure in pixel sul tabellone quadrato 2048x2048.
import json, os, sys, shutil
from PIL import Image
QUI = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(QUI, '..')
SRC = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/'
def P(x, y): return [round(x / 2048, 4), round(y / 2048, 4)]
M, B, T, F, G = 'moneta', 'bussola', 'tavoletta', 'freccia', 'gioiello'
def c(*a, **kw):
    d = {}
    for x in a: d[x] = d.get(x, 0) + 1
    return {'costo': d, **kw}
g = lambda **k: [{'g': k}]
NoM = [{'speciale': 'assistente_nuovo_o_oro'}]
MoB = [{'o': [g(moneta=1), g(bussola=1)]}]
ESILIA, MIGLIORA, PESCA, INCIMA = {'esilia': 1}, {'migliora': 1}, {'pesca': 1}, {'in_cima': 1}
DONO = {'speciale': 'ricarica_dono'}
SCONFIGGI = {'sconfiggi': {'gratis': True, 'solo_mio_sito': True}}

# --- percorso: per riga le lastre (x0, x1, segnalino, tessera gufo / caselle bonus), poi i ponti verso la riga sopra
# ponte = (x centro, costo); collega le lastre sotto e sopra che arrivano entro 40 px dal centro
LASTRE = {
 1: [dict(x=(1186, 1550), pos=(1290, 1852), gufo=(1, c(T), (1471, 1852))),
     dict(x=(1586, 1903), pos=(1680, 1852), gufo=(1, c(B), (1824, 1852)))],
 2: [dict(x=(1271, 1445), pos=(1300, 1700), bonus=[(1362, 1686, 3)]),
     dict(x=(1480, 1910), pos=(1610, 1700), gufo=(5, c(G), (1827, 1686)))],
 3: [dict(x=(1236, 1498), pos=(1300, 1530), gufo=(5, c(F, viaggio=['stivale']), (1427, 1505)), passaggi=[0]),
     dict(x=(1533, 1910), pos=(1640, 1530), gufo=(10, c(F, G), (1868, 1505)))],
 4: [dict(x=(1277, 1703), pos=(1390, 1365), gufo=(10, c(T, F, G), (1592, 1345), 3), passaggi=[1])],
 5: [dict(x=(1268, 1562), pos=(1340, 1200), gufo=(1, c(viaggio=['aereo']), (1498, 1191)), passaggi=[2]),
     dict(x=(1580, 1906), pos=(1660, 1200), gufo=(5, c(F, viaggio=['aereo']), (1856, 1188)))],
 6: [dict(x=(1192, 1362), pos=(1235, 1075), bonus=[(1277, 1040, 2)]),
     dict(x=(1380, 1604), pos=(1420, 1060), gufo=(10, c(T, T, T, G), (1527, 1021))),
     dict(x=(1633, 1906), pos=(1690, 1075), bonus=[(1754, 1040, 2)])],
 7: [dict(x=(1336, 1754), pos=(1680, 890), bonus=[(1468, 884, 2), (1556, 884, 4)], passaggi=[3])],
 8: [dict(x=(1330, 1598), pos=(1400, 704), gufo=(5, c(T, G), (1527, 704))),
     dict(x=(1612, 1900), pos=(1690, 704), gufo=(5, c(F, F), (1856, 704)))],
 9: [dict(x=(1500, 1895), pos=(1570, 560), bonus=[(1659, 556, 2), (1762, 556, 3)], passaggi=[4, 5])],
}
PONTI = {  # ponti che portano alla riga indicata
 1: [(1458, c(B, F)), (1665, c(G))],
 2: [(1360, c(B, T, T)), (1506, c(G)), (1697, c(T, F))],
 3: [(1436, c(T, F)), (1699, c(T, T, brucia=1))],
 4: [(1496, c(G))],
 5: [(1422, c(B, idolo=1, viaggio=['stivale'])), (1680, c(T, T, G))],
 6: [(1280, c(M, B, F)), (1530, c(G, brucia=1)), (1771, c(M, F, viaggio=['stivale']))],
 7: [(1359, c(B, T, T, F)), (1621, c(F, G))],
 8: [(1492, c(B, G)), (1695, c(M, B, T, T))],
 9: [(1580, c(T, F, F)), (1787, c(T, T, G))],
}
YPONTE = {1: 1958, 2: 1785, 3: 1617, 4: 1452, 5: 1285, 6: 1125, 7: 960, 8: 795, 9: 637}
PASSAGGI = [
 dict(riga=3, casella=0, costo=c(dono=1), premio={'gufo': 1}, pos=P(1195, 1570), ingresso=P(1239, 1528)),
 dict(riga=4, casella=0, costo=c(viaggio=['stivale']), premio={'gufo': 1}, pos=P(1862, 1405), ingresso=P(1715, 1383)),
 dict(riga=5, casella=0, costo=c(T), premio={'gufo': 1}, pos=P(1205, 1242), ingresso=P(1262, 1202)),
 dict(riga=7, casella=0, costo=c(M, F), premio={'gufo': 5}, pos=P(1856, 902), ingresso=P(1754, 890)),
 dict(riga=9, casella=0, costo=c(viaggio=['aereo']), premio={'idolo': 1}, gioc=3, pos=P(1309, 586), ingresso=P(1495, 521)),
 dict(riga=9, casella=0, costo=c(viaggio=['aereo']), premio={'idolo': 1}, pos=P(1383, 586), ingresso=P(1495, 521)),
]
# premi delle righe: lente | lanterna | quaderno, con i punti di lente/lanterna e del quaderno
PREMI = {
 1: (g(moneta=1), [PESCA], NoM, 1, 0),
 2: (MoB, NoM, g(moneta=2), 2, 1),
 3: ([{'ricarica': 1}], [PESCA, {'g': {'moneta': 1}}], NoM, 3, 1),
 4: (g(bussola=1), [ESILIA, {'g': {'bussola': 1}}], NoM, 4, 2),
 5: ([PESCA], [INCIMA], g(bussola=1), 8, 7),
 6: ([INCIMA], [{'g': {'bussola': 1}}, MIGLIORA], [PESCA, {'g': {'moneta': 1}}], 11, 9),
 7: ([DONO], [DONO, DONO], g(freccia=1), 16, 12),
 8: (g(bussola=1), g(bussola=2), [MIGLIORA], 20, 16),
 9: ([{'compra': {'tipo': 'artefatto', 'sconto': {'bussola': 2}}}], [{'compra': {'tipo': 'artefatto', 'sconto': {'bussola': 2}}}],
     [{'ottieni': {'tipo': 'artefatto', 'dove': 'gioco'}}], 25, 18),
}
def vicino(l, x): return l['x'][0] - 40 <= x <= l['x'][1] + 40
ricerca = []
for r in range(1, 10):
    caselle = []
    for ci, l in enumerate(LASTRE[r]):
        # ponti che arrivano su questa lastra
        costi = [dict(p, pos=P(x, YPONTE[r])) for (x, p) in PONTI[r] if vicino(l, x)]
        d = {'costo': costi[0]['costo'], 'costi': costi, 'pos': P(*l['pos']), 'su': [], 'bonus': '0',
             'x': l['x'], 'tessere': [{'pos': P(x, y), 'gioc': n} for x, y, n in l.get('bonus', [])]}
        if 'gufo' in l:
            gu = l['gufo']
            d['gufo'] = {'punti': gu[0], 'pos': P(*gu[2]), 'gioc': gu[3] if len(gu) > 3 else 2, **gu[1]}
        if 'passaggi' in l: d['passaggi'] = l['passaggi']
        if not d['tessere']: del d['tessere']
        caselle.append(d)
    lente, lanterna, quad, lp, qp = PREMI[r]
    ricerca.append({'riga': r, 'caselle': caselle, 'lente': lente, 'lanterna': lanterna, 'lente_punti': lp, 'quaderno': quad, 'quaderno_punti': qp})
# collegamenti verso la riga sopra: per ogni lastra sotto, le lastre sopra e i ponti che le uniscono
for r in range(1, 9):
    for ci, l in enumerate(LASTRE[r]):
        su = []
        for cj, m in enumerate(LASTRE[r + 1]):
            v = [k for k, (x, p) in enumerate([q for q in PONTI[r + 1] if vicino(m, q[0])]) if vicino(l, x)]
            if v: su.append([cj, v])
        ricerca[r - 1]['caselle'][ci]['su'] = su
for r in ricerca:
    for ca in r['caselle']: del ca['x']
tempio = {'senza_arrivo': True, 'costo': {}, 'spazi': [],
          'costi_tessere': [{T: 2}, {G: 1}, {F: 1}],
          'accesso': {'1': 5, '0': 5, '5': 7, '10': 9},
          'pile': [{'punti': 1, 'costi': [0], 'num': [2, 2, 3], 'pos': P(1580, 400)},
                   {'punti': 0, 'idolo': True, 'costi': [1], 'num': [2, 2, 3], 'pos': P(1712, 405)},
                   {'punti': 1, 'costi': [2], 'num': [2, 2, 3], 'pos': P(1840, 400)},
                   {'punti': 5, 'costi': [0, 1], 'num': [1, 1, 1], 'pos': P(1650, 305)},
                   {'punti': 5, 'costi': [1, 2], 'num': [1, 1, 1], 'pos': P(1772, 305)},
                   {'punti': 10, 'costi': [0, 1, 2], 'num': [1, 1, 1], 'pos': P(1717, 200)}],
          'costi_pos': [P(1578, 465), P(1712, 465), P(1835, 465)]}
def campo(i, x, eff, spazi):
    return {'id': 'c%d' % i, 'effetto': eff, 'pos': P(x, 1800), 'spazi': spazi}
gufo = {
 'nome': 'Tempio del Gufo', 'img': 'res://assets/plance/tempio_gufo.webp', 'quadrato': True, 'esp': 'sentieri',
 'campo': [campo(1, 122, [{'g': {'moneta': 1}}, {'speciale': 'usa_idolo_scoperto'}], [['stivale'], ['auto']]),
           campo(2, 332, g(bussola=2), [['stivale'], ['auto']]),
           campo(3, 533, g(tavoletta=2), [['stivale'], ['stivale', 'stivale']]),
           campo(4, 728, [{'paura': 1}, {'g': {'moneta': 1, 'freccia': 1}}], [['stivale'], ['barca']]),
           campo(5, 923, [{'brucia': 1}, {'g': {'gioiello': 1}}], [['stivale'], ['barca']])],
 'spazi_campo': [['stivale'], ['stivale', 'stivale']],
 'livello1': [{'id': 'l1a', 'riga': 1, 'costo': ['auto'], 'pos': P(145, 1615)},
              {'id': 'l1b', 'riga': 1, 'costo': ['auto'], 'pos': P(395, 1610)},
              {'id': 'l1c', 'riga': 1, 'costo': ['barca'], 'pos': P(640, 1600)},
              {'id': 'l1d', 'riga': 1, 'costo': ['barca'], 'pos': P(880, 1605)},
              {'id': 'l1e', 'riga': 2, 'costo': ['stivale', 'stivale'], 'pos': P(185, 1160), 'idolo_coperto': True, 'scoperta_extra': {M: 2}},
              {'id': 'l1f', 'riga': 2, 'costo': ['auto'], 'pos': P(425, 1165), 'idolo_coperto': True, 'scoperta_extra': {M: 2}},
              {'id': 'l1g', 'riga': 2, 'costo': ['barca'], 'pos': P(650, 1160), 'idolo_coperto': True, 'scoperta_extra': {M: 2}},
              {'id': 'l1h', 'riga': 2, 'costo': ['aereo'], 'pos': P(890, 1170), 'idolo_coperto': True, 'scoperta_extra': {M: 2}}],
 'livello2': [{'id': 'l2a', 'riga': 3, 'costo': ['auto', 'auto'], 'pos': P(190, 752)},
              {'id': 'l2b', 'riga': 3, 'costo': ['stivale', 'aereo'], 'pos': P(430, 735)},
              {'id': 'l2c', 'riga': 3, 'costo': ['auto', 'barca'], 'pos': P(665, 735)},
              {'id': 'l2d', 'riga': 3, 'costo': ['barca', 'barca'], 'pos': P(895, 762)}],
 'scoperta': {'1': {B: 3}, '2': {B: 6}},
 'ricerca': ricerca, 'passaggi': PASSAGGI, 'tempio': tempio,
 'anteprima': [1460, 40, 588, 400], 'partenza': P(1545, 2000), 'lanterna_su_plancia': True, 'dim': [2400, 2400],
 'fila': {'slot_x': [P(x, 0)[0] for x in (200, 430, 670, 910, 1150, 1400)], 'y': P(0, 300)[1], 'largh': 0.092,
          'luna_x': [P(x, 0)[0] for x in (315, 555, 795, 1035, 1275)], 'luna_y': [P(0, 70)[1], P(0, 440)[1]],
          'mazzi': {'artefatti': P(120, 112), 'esilio_a': P(435, 112), 'paura': P(915, 112), 'esilio_o': P(1155, 112), 'oggetti': P(1440, 112)}},
}

p = os.path.join(R, 'data', 'tessere.json'); t = json.load(open(p))
t['tabellone']['gufo'] = gufo
# immagine del tabellone
dst = os.path.join(R, 'assets', 'plance', 'tempio_gufo.webp')
Image.open(os.path.join(SRC, 'tessere/fronte/Owl Temple.webp')).convert('RGB').save(dst, quality=88)

# --- pezzi nuovi di Sentieri Tortuosi (solo icone, nessun testo da tradurre)
def copia(cart, nome, retro=False):
    d = cart.replace(' ', '_') + ('_retro' if retro else '')
    os.makedirs(os.path.join(R, 'assets', 'tessere', d), exist_ok=True)
    shutil.copy(os.path.join(SRC, cart, 'retro' if retro else 'fronte', nome), os.path.join(R, 'assets', 'tessere', d, nome))
    return 'res://assets/tessere/%s/%s' % (d, nome)
def nomi(n): return ['carta.webp'] + ['carta_%d.webp' % i for i in range(2, n + 1)]
for k in list(t):
    if isinstance(t[k], list): t[k] = [x for x in t[k] if not (isinstance(x, dict) and x.get('esp') == 'sentieri')]
USA_ORO = {'speciale': 'assistente_della_riserva', 'oro': True, 'resta': True}
USA_ARG = {'speciale': 'assistente_della_riserva', 'resta': True}
S1 = [[{'g': {B: 1}}, USA_ORO], [{'g': {M: 1, T: 1}}, USA_ARG]]
S2 = [[{'g': {F: 2}}, USA_ARG], [{'g': {G: 1}}, USA_ORO]]
for i, (f, e) in enumerate(zip(nomi(2), S1)):
    t['siti1'].append({'id': 's1_t%d' % (i + 1), 'livello': 1, 'effetto': e, 'img': copia('Level 1 Sites Twisted Paths', f), 'esp': 'sentieri'})
for i, (f, e) in enumerate(zip(nomi(2), S2)):
    t['siti2'].append({'id': 's2_t%d' % (i + 1), 'livello': 2, 'effetto': e, 'img': copia('Level 2 Sites Twisted Paths', f), 'esp': 'sentieri'})
GU = [({'viaggio': ['auto'], B: 1, F: 1}, {'viaggio': ['auto', 'auto']}),
      ({'brucia': 1, G: 1}, {'pesca': 1}),
      ({'viaggio': ['stivale', 'stivale'], T: 1}, {'g': {M: 1}}),
      ({'viaggio': ['barca'], B: 1, F: 1}, {'viaggio': ['barca', 'barca']})]
for i, (f, (co, do)) in enumerate(zip(nomi(4), GU)):
    t['guardiani'].append({'id': 'gt%d' % (i + 1), 'costo': co, 'dono': do, 'img': copia('Guardians Twisted Paths', f), 'esp': 'sentieri'})
o = lambda a, b: [{'o': [a, b]}]
AS = [('Dandy', [MIGLIORA], g(tavoletta=2)),
      ('Autista', o(g(moneta=1), [{'viaggio': ['auto']}]), o(g(bussola=2), [{'viaggio': ['auto', 'auto']}])),
      ('Vedetta', g(bussola=1), [{'pesca_fondo': 1}]),
      ('Scalatrice', o(g(bussola=1), [{'viaggio': ['stivale']}]), [{'paga_viaggio_per': {'paga': ['stivale'], 'poi': g(gioiello=1)}}]),
      ('Fotografa', g(tavoletta=1), g(freccia=1)),
      ('Contrabbandiere', [{'paura': 1}, {'g': {F: 1}}], [ESILIA, {'g': {T: 1}}]),
      ('Paracadutista', o(g(moneta=1), [{'viaggio': ['stivale']}]), [{'g': {B: 1}}, {'viaggio': ['aereo']}]),
      ('Guida del fiume', o(g(moneta=1), [{'viaggio': ['barca']}]), o(g(bussola=2), [{'viaggio': ['barca', 'barca']}]))]
for i, (f, (n, a, b)) in enumerate(zip(nomi(8), AS)):
    t['assistenti'].append({'id': 'at%d' % (i + 1), 'nome': n, 'argento': a, 'oro': b, 'img': copia('Assistants Twisted Paths', f),
                            'img_oro': copia('Assistants Twisted Paths', f, True), 'esp': 'sentieri', 'principale': False})
ID = [g(bussola=1), MoB, g(moneta=1), [MIGLIORA], g(tavoletta=1), [ESILIA], [DONO], [{'paura': 1}, {'g': {F: 1}}], MoB, MoB]
for i, (f, e) in enumerate(zip(nomi(10), ID)):
    t['idoli'].append({'id': 'it%d' % (i + 1), 'effetto': e, 'img': copia('Idols Twisted Paths', f), 'esp': 'sentieri'})
# tessere bonus (fogli "Misc Tokens/Deck": le 8 a pergamena)
BON = {'carta.webp': [{'g': {M: 1}}, {'speciale': 'usa_idolo_scoperto'}], 'carta_2.webp': [{'pesca_fondo': 1}]}
import glob
fs = sorted(os.path.basename(x) for x in glob.glob(os.path.join(SRC, 'Misc Tokens/Deck/fronte/*.webp')))
BON = [[{'g': {M: 1}}, {'speciale': 'usa_idolo_scoperto'}], [{'pesca_fondo': 1}], [PESCA, {'viaggio': ['stivale']}],
       [{'g': {B: 1}}, MIGLIORA], [{'g': {T: 1}}, {'viaggio': ['aereo']}], g(bussola=1, tavoletta=1), [ESILIA, {'g': {T: 1}}], g(freccia=1)]
for i, (f, e) in enumerate(zip(nomi(8), BON)):
    t['bonus'].append({'id': 'bt%d' % (i + 1), 'effetto': e, 'img': copia('Misc Tokens/Deck', f), 'esp': 'sentieri'})
# gettoni: tessere del Gufo, lanterne, tavoletta oscura
os.makedirs(os.path.join(R, 'assets', 'gettoni'), exist_ok=True)
for a, b in [('Custom_Token.webp', 'gufo_10'), ('Custom_Token_2.webp', 'gufo_5'), ('Custom_Token_3.webp', 'gufo_1'), ('Custom_Token_4.webp', 'tavoletta_oscura'),
             ('Blue Lantern.webp', 'lanterna_blu'), ('Green Lantern.webp', 'lanterna_verde'), ('Red Lantern.webp', 'lanterna_rosso'), ('Yellow Lantern.webp', 'lanterna_giallo')]:
    im = Image.open(os.path.join(SRC, 'Misc Tokens/fronte', a)).convert('RGBA'); im.thumbnail((256, 256)); im.save(os.path.join(R, 'assets', 'gettoni', b + '.webp'))
    t['immagini'][b] = 'res://assets/gettoni/%s.webp' % b
json.dump(t, open(p, 'w'), ensure_ascii=False, indent=1)
print('ok', sum(len(r['caselle']) for r in ricerca), 'caselle')
for r in ricerca:
    print(r['riga'], [(len(ca['costi']), ca['su']) for ca in r['caselle']])
