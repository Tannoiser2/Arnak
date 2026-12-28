# Aggiunge a data/tessere.json i percorsi dell'Albero e della Cascata (La Spedizione Scomparsa)
# e compone le immagini dei tabelloni (lato Serpente con la striscia del percorso sopra).
# Misure in pixel sulla striscia ridotta a 950 di larghezza; la striscia sta a (1580,1044) sul tabellone 2400x3377.
import json, os, copy
from PIL import Image
QUI = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(QUI, '..')
K = 820 / 950
def P(x, y): return [round((1580 + x * K) / 2400, 4), round((1044 + y * K) / 3377, 4)]
M, B, T, F, G = 'moneta', 'bussola', 'tavoletta', 'freccia', 'gioiello'
def c(*a, **kw):
    d = {}
    for x in a: d[x] = d.get(x, 0) + 1
    return {'costo': d, **kw}
def cas(costi, pos, su, slot=(), **kw):
    costi = costi if isinstance(costi, list) else [costi]
    d = {'costo': costi[0]['costo'], 'pos': P(*pos), 'su': su, **kw}
    if len(costi) > 1 or len(costi[0]) > 1: d['costi'] = costi
    d['tessere'] = [{'pos': P(x, y), 'gioc': n} for x, y, n in slot]
    return d
def riga(n, caselle, lente, lp, quad, qp, **kw):
    return {'riga': n, 'caselle': caselle, 'lente': lente, 'lente_punti': lp, 'quaderno': quad, 'quaderno_punti': qp, **kw}
g = lambda **k: [{'g': k}]
NUOVO, ORO = [{'assistente_nuovo': 1}], [{'migliora_assistente': 1}]
PILE = [{'punti': 11, 'costi': [0, 1, 2]}, {'punti': 6, 'costi': [0, 1]}, {'punti': 6, 'costi': [1, 2]}, {'punti': 2, 'costi': [0]}, {'punti': 2, 'costi': [1]}, {'punti': 2, 'costi': [2]}]
def tempio(costo, punti, tess, y=650):
    return {'costo': costo['costo'], 'spazi': [{'punti': p, 'pos': P(x + 50, y)} for p, x in zip(punti, (183, 324, 470, 616))],
            'costi_tessere': [t['costo'] for t in tess], 'viaggi_tessere': [t.get('viaggio', []) for t in tess], 'pile': PILE}
def camera(slot):
    return [{'pos': P(x, y), 'effetto': e} for (x, y), e in slot]

albero = [
 riga(1, [cas(c(F, viaggio=['auto']), (200, 2560), [0]), cas(c(G), (590, 2560), [0, 1])], g(moneta=1), 1, NUOVO, 0),
 riga(2, [cas(c(T, T, F), (330, 2400), [0], [(170, 2300, 2), (350, 2300, 3)]), cas(c(T, G), (650, 2400), [1], [(650, 2300, 2)])],
      [{'speciale': 'usa_idolo_scoperto'}], 3, NUOVO, 1),
 riga(3, [cas(c(M, B, F), (165, 2120), [0]), cas(c(T, G), (530, 2120), [0])],
      [{'speciale': 'camera_idolo', 'riga': 3}, {'speciale': 'libera_slot_idolo'}], 6, [{'speciale': 'pila_idoli', 'riga': 3}], 3,
      camera=camera([((205, 1920), [{'sconfiggi': {'gratis': True, 'solo_mio_sito': True}}]), ((340, 1950), [{'attiva': {'livello': '1'}}]),
                     ((500, 1950), [{'compra': {'tipo': 'oggetto', 'sconto': {M: 2}}}, {'pesca_fondo': 1}]),
                     ((650, 1900), [{'ottieni': {'tipo': 'artefatto', 'dove': 'gioco'}}])]),
      pila_idoli=P(860, 2040)),
 riga(4, [cas(c(F, G), (430, 1760), [0, 1], [(170, 1640, 3), (335, 1640, 2), (500, 1640, 2), (665, 1640, 4)])], g(bussola=1), 9, ORO, 5),
 riga(5, [cas(c(T, T, brucia=1), (220, 1500), [0]), cas(c(T, T, dono=1), (560, 1500), [0])],
      [{'speciale': 'camera_idolo', 'riga': 5}, {'speciale': 'libera_slot_idolo'}], 12, [{'speciale': 'pila_idoli', 'riga': 5}], 6,
      camera=camera([((150, 1330), [{'attiva': {'livello': 'campo'}}, {'esilia': 1}]), ((300, 1330), [{'pesca': 2}]),
                     ((520, 1330), [{'g': {B: 1, F: 1}}]), ((690, 1330), [{'g': {G: 1}}])]),
      pila_idoli=P(850, 1420)),
 riga(6, [cas(c(M, G, artefatto=1), (470, 1210), [0, 1])], [{'pesca_fondo': 1}], 15, ORO, 10),
 riga(7, [cas(c(F, F, viaggio=['auto']), (255, 950), [0], [(250, 820, 2)]), cas(c(B, T, G), (635, 950), [0], [(655, 820, 2)])],
      [{'speciale': 'ricarica_dono'}], 19, [{'ottieni': {'tipo': 'artefatto', 'dove': 'gioco'}}], 13),
]
cascata = [
 riga(1, [cas(c(G), (190, 2600), [0]), cas(c(T, T, viaggio=['barca']), (560, 2600), [0, 1])], g(moneta=1), 1, NUOVO, 0),
 riga(2, [cas(c(B, T, F), (280, 2410), [0]), cas(c(T, G), (560, 2410), [0])], g(bussola=1), 3, [{'compra': {'tipo': 'oggetto', 'sconto': {M: 2}}}], 3),
 riga(3, [cas([c(G, viaggio=['stivale'], pos=P(290, 2210)), c(T, F, viaggio=['stivale'], pos=P(530, 2210))], (410, 2150), [0, 1],
              [(200, 2080, 3), (345, 2080, 2), (490, 2080, 2), (635, 2080, 4)], cateratta=True)], NUOVO, 3, ORO, 5),
 riga(4, [cas(c(B, B, G), (235, 1700), [0, 1], solo='lente', lente=[{'speciale': 'sito_nascosto'}], lente_punti=5, sito_nascosto=True),
          cas(c(B, F), (645, 1840), [0], solo='quaderno')],
      [{'speciale': 'sito_nascosto'}], 5, [{'ricarica': 1}], 7),
 riga(5, [cas(c(T, T, brucia=1), (650, 1560), [0, 1], solo='quaderno')], [], 7, [{'esilia': 1}, {'esilia': 1}], 9, solo='quaderno'),
 riga(6, [cas(c(M, T, T, F), (250, 1340), [0], [(185, 1265, 3), (330, 1265, 2)]), cas(c(M, G), (640, 1340), [0], [(485, 1265, 2), (625, 1265, 4)])],
      g(bussola=1), 8, [{'attiva': {'livello': 'campo'}}], 11),
 riga(7, [cas([c(B, F, viaggio=['stivale'], pos=P(300, 1140)), c(G, viaggio=['stivale'], pos=P(530, 1140))], (420, 1060), [0, 1], cateratta=True)],
      ORO, 10, g(bussola=2), 14),
 riga(8, [cas(c(M, F, brucia=1), (300, 920), [0], [(300, 830, 2)]), cas(c(G, viaggio=['barca']), (640, 920), [0], [(640, 830, 2)])],
      [{'pesca': 1}], 13, [{'pesca_fondo': 1}], 18),
]

p = os.path.join(R, 'data', 'tessere.json'); t = json.load(open(p))
base = {k: copy.deepcopy(t['tabellone']['serpente'][k]) for k in ('campo', 'spazi_campo', 'livello1', 'livello2', 'scoperta')}
def lato(id_, nome, ric, tem, **kw):
    t['tabellone'][id_] = {'nome': nome, 'img': f'res://assets/plance/tempio_{id_}.webp', **copy.deepcopy(base), 'ricerca': ric, 'tempio': tem,
                           'esp_percorso': 'spedizione', **kw}
lato('albero', 'Tempio dell\'Albero', albero,
     tempio(c(T, F, G), (27, 25, 24, 23), [c(B, F), c(T, viaggio=['aereo']), c(G)]),
     tempio_anticipato=True, anticipato_qualsiasi=True)
lato('cascata', 'Tempio della Cascata', cascata,
     tempio(c(T, T, G), (20, 18, 17, 16), [c(M, T, T), c(F, viaggio=['stivale']), c(G)]),
     tempio_anticipato=True, anticipato_qualsiasi=True,
     scorciatoia={'riga': 7, 'costo': {F: 1, G: 1}, 'idolo': True, 'pos': P(85, 870)},
     sito_nascosto=P(235, 1640),
     cateratta_img='res://assets/tessere/Misc_Tokens/cascata.webp')
json.dump(t, open(p, 'w'), ensure_ascii=False, indent=1)

D = os.path.join(R, 'assets', 'plance')
S = Image.open(D + '/tempio_serpente.webp').convert('RGB')
for id_, f in (('albero', 'albero'), ('cascata', 'cascata')):
    st = Image.open(f'/home/claude/me/img/{f}.png').convert('RGB')
    st = st.resize((820, round(st.height * 820 / st.width)), Image.LANCZOS)
    im = S.copy(); im.paste(st, (1580, 1044)); im.save(D + f'/tempio_{id_}.webp', quality=84)
wf = Image.open('/home/claude/src/Misc Tokens/fronte/Waterfall.webp').convert('RGBA')
wf.save(os.path.join(R, 'assets', 'tessere', 'Misc_Tokens', 'cascata.webp'), quality=88)
print({k: len(v['ricerca']) for k, v in t['tabellone'].items()})
