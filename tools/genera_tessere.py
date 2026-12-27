# Genera data/tessere.json: guardiani, idoli, assistenti, siti, bonus ricerca, tabellone (lato Uccello).
import json, os
SRC = os.path.join(os.path.dirname(__file__), 'indice_modulo.json')
OUT = os.path.join(os.path.dirname(__file__), '..', 'data', 'tessere.json')
idx = json.load(open(SRC))
def files(mazzo, lato='fronte'):
    return [x['file'] for x in idx if x['mazzo'] == mazzo and x['lato'] == lato]
def G(**k): return {"g": k}
V = lambda *t: {"viaggio": list(t)}   # simboli viaggio che il dono fornisce

# ---------- GUARDIANI: costo, dono ----------
# costo: risorse + simboli viaggio ("viaggio": [..]) + "brucia"
guard_def = [
    ({"moneta":2,"freccia":1}, V("auto")),
    ({"bussola":2,"freccia":1}, V("barca")),
    ({"viaggio":["stivale"],"moneta":1,"freccia":1}, V("auto")),
    ({"viaggio":["stivale"],"gioiello":1}, V("aereo")),
    ({"viaggio":["aereo"],"freccia":1}, {"esilia":1}),
    ({"brucia":1,"moneta":1,"freccia":1}, {"esilia":1}),
    ({"viaggio":["stivale","stivale"],"bussola":1}, {"esilia":1}),
    ({"viaggio":["stivale"],"tavoletta":1,"freccia":1}, {"esilia":1}),
    ({"tavoletta":3}, V("aereo")),
    ({"bussola":1,"moneta":1,"freccia":1}, V("barca")),
    ({"brucia":1,"bussola":1,"freccia":1}, {"pesca":1}),
    ({"moneta":4}, {"migliora":1}),
    ({"viaggio":["aereo"],"freccia":1}, {"esilia":1}),
    ({"viaggio":["auto"],"freccia":1}, V("barca")),
    ({"viaggio":["barca"],"freccia":1}, V("auto")),
]
guard_capi = [
    ({"moneta":1,"gioiello":1}, {"migliora":1}),
    ({"viaggio":["auto"],"tavoletta":2}, {"brucia_per": [G(freccia=1)]}),
    ({"viaggio":["barca"],"freccia":1}, {"brucia_per": [G(tavoletta=2)]}),
    ({"bussola":1,"tavoletta":1,"freccia":1}, {"g_viaggio": {"g": {"moneta":1}, "viaggio": ["stivale"]}}),
    ({"viaggio":["aereo"],"moneta":1,"bussola":1}, {"paga_viaggio": {"paga": ["stivale"], "viaggio": ["aereo","aereo"]}}),
]
guardiani = []
for i, ((c, d), f) in enumerate(zip(guard_def, files('Guardians'))):
    guardiani.append({"id": f"g{i+1:02d}", "costo": c, "dono": d, "img": f, "esp": "base"})
for i, ((c, d), f) in enumerate(zip(guard_capi, files('Guardians Expedition Leaders'))):
    guardiani.append({"id": f"gc{i+1}", "costo": c, "dono": d, "img": f, "esp": "capi"})
RETRO_GUARDIANO = files('Guardians', 'retro')[0]

# ---------- IDOLI (effetto alla scoperta) ----------
idol_def = [[G(tavoletta=1)],[G(moneta=1)],[{"esilia":1}],[G(moneta=1)],[{"esilia":1}],[{"ricarica":1}],[G(bussola=1)],[G(bussola=1)],
            [G(tavoletta=1)],[{"migliora":1}],[G(moneta=1)],[G(bussola=1)],[{"migliora":1}],[{"esilia":1}],[G(tavoletta=1)],[{"ricarica":1}]]
idol_capi = [[{"esilia":1}],[{"paura":1},G(freccia=1)],[{"paura":1},G(freccia=1)],[G(tavoletta=1)]]
idoli = [{"id": f"i{i+1:02d}", "effetto": e, "img": f, "esp": "base"} for i, (e, f) in enumerate(zip(idol_def, files('Idols')))]
idoli += [{"id": f"ic{i+1}", "effetto": e, "img": f, "esp": "capi"} for i, (e, f) in enumerate(zip(idol_capi, files('Idols Expedition Leaders')))]
RETRO_IDOLO = files('Idols', 'retro')[0]

# ---------- ASSISTENTI: argento / oro ----------
O = lambda *opz: {"o": [list(x) for x in opz]}
ass_def = [
    ("Aviatrice", [O([G(bussola=1)],[{"viaggio":["auto"]}])], [O([G(moneta=1,bussola=1)],[{"viaggio":["auto","auto"]}])]),
    ("Infermiera", [{"esilia":1}], [G(bussola=1),{"esilia":1}]),
    ("Gioielliera", [{"scambio":{"paga":{"moneta":1},"poi":[G(freccia=1)]}}], [{"scambio":{"paga":{"moneta":1},"poi":[O([G(freccia=1)],[G(gioiello=1)])]}}]),
    ("Facchino", [{"pesca":1},{"brucia":1}], [{"pesca":1}]),
    ("Studioso", [G(tavoletta=1)], [G(moneta=1,tavoletta=1)]),
    ("Mercante", [{"compra_assistente": {"oggetto":{"moneta":1}, "artefatto":{"bussola":1}}}], [{"compra_assistente": {"oggetto":{"moneta":2}, "artefatto":{"bussola":2}}}]),
    ("Capitano di Mare", [O([G(bussola=1)],[{"viaggio":["barca"]}])], [O([G(moneta=1,bussola=1)],[{"viaggio":["barca","barca"]}])]),
    ("Guida", [G(bussola=1)], [G(bussola=2)]),
    ("Minatore", [{"paga_viaggio_per": {"paga":["stivale"], "poi":[G(freccia=1)]}}], [G(freccia=1)]),
    ("Pilota", [O([G(moneta=1)],[{"viaggio":["aereo"]}])], [O([G(moneta=2)],[{"viaggio":["aereo","aereo"]}])]),
    ("Esperta", [{"migliora":1}], [{"migliora":1},G(bussola=1)]),
    ("Cercatore", [G(moneta=1),{"viaggio":["stivale"]}], [G(moneta=3)]),
    ("Avventuriera", [O([G(moneta=1)],[{"viaggio":["stivale","stivale"]}])], [{"paura":1},G(gioiello=1)]),
    ("Esploratore", [G(bussola=1)], [G(freccia=1)]),
    ("Archivista", [{"paga_viaggio_per": {"paga":["stivale"], "poi":[G(moneta=1,tavoletta=1)]}}], [G(tavoletta=1),{"migliora":1}]),
]
fa = files('Assistants') + files('Assistants Expedition Leaders')
fr = files('Assistants', 'retro') + files('Assistants Expedition Leaders', 'retro')
assistenti = []
for i, ((nome, s, o), f, r) in enumerate(zip(ass_def, fa, fr)):
    assistenti.append({"id": f"a{i+1:02d}", "nome": nome, "argento": s, "oro": o, "img": f, "img_oro": r,
                       "esp": "base" if i < 12 else "capi", "principale": nome == "Mercante"})

# ---------- SITI ----------
s1 = [[{"paura":1},G(tavoletta=1,gioiello=1)],[{"paura":1},G(bussola=1,gioiello=1)],[G(bussola=1,freccia=1)],[{"pesca":1},G(freccia=1)],
      [O([G(moneta=1,bussola=2)],[{"ottieni":{"tipo":"oggetto","dove":"fondo"}}])],[G(moneta=1,tavoletta=2)],[G(moneta=1,freccia=1)],[G(tavoletta=1,freccia=1)],
      [G(gioiello=1)],[{"pesca":1},G(moneta=1,tavoletta=1)],
      [{"paura":1},G(moneta=1,tavoletta=1,freccia=1)],[{"paura":1},{"pesca":1},G(gioiello=1)],[G(bussola=2,tavoletta=1)],[G(tavoletta=2),{"migliora":1}],[G(freccia=1),{"migliora":1}]]
s2 = [[{"paura":1},G(tavoletta=2,freccia=2)],[G(moneta=1,bussola=1,tavoletta=1,freccia=1)],[{"pesca":1},G(tavoletta=1,gioiello=1)],[G(tavoletta=2,gioiello=1)],
      [G(freccia=1,gioiello=1)],[G(bussola=2,gioiello=1)],
      [G(moneta=1,tavoletta=2),{"attiva":{"livello":"campo"}}],[G(moneta=1,freccia=1),{"migliora":1},{"pesca":1}],[{"paura":1},G(bussola=1,freccia=1,gioiello=1)]]
f1 = files('Level 1 Sites') + files('Level 1 Sites Expedition Leaders')
f2 = files('Level 2 Sites') + files('Level 2 Sites Expedition Leaders')
siti1 = [{"id": f"s1_{i+1:02d}", "livello": 1, "effetto": e, "img": f, "esp": "base" if i < 10 else "capi"} for i, (e, f) in enumerate(zip(s1, f1))]
siti2 = [{"id": f"s2_{i+1:02d}", "livello": 2, "effetto": e, "img": f, "esp": "base" if i < 6 else "capi"} for i, (e, f) in enumerate(zip(s2, f2))]

# ---------- BONUS RICERCA ----------
rb_all = files('Research Bonus Tiles')
rb_capi_def = [[O([G(moneta=1)],[G(bussola=1)])],[O([G(moneta=1)],[G(bussola=1)])],[{"assistente_nuovo":1}],[{"assistente_nuovo":1}],[{"speciale":"ricarica_dono"}],[{"speciale":"ricarica_dono"}]]
rb_base_def = [[{"pesca":1}],[G(bussola=1)],[{"pesca":1}],[{"migliora":1}],[G(tavoletta=1)],[{"esilia":1}],[G(moneta=1)],[G(moneta=1)],[{"esilia":1}],
               [G(moneta=1)],[{"esilia":1}],[{"pesca":1}],[{"migliora":1}],[G(bussola=1)],[G(bussola=1)],[{"migliora":1}],[G(tavoletta=1)],[G(tavoletta=1)]]
bonus = [{"id": f"bc{i+1}", "effetto": e, "img": f, "esp": "capi"} for i, (e, f) in enumerate(zip(rb_capi_def, rb_all[:6]))]
bonus += [{"id": f"b{i+1:02d}", "effetto": e, "img": f, "esp": "base"} for i, (e, f) in enumerate(zip(rb_base_def, rb_all[6:]))]

# ---------- TABELLONE, LATO TEMPIO DELL'UCCELLO ----------
W, H = 2400.0, 3377.0
S = 2400 / 1279.0      # scala dall'anteprima 1279px
def P(x, y): return [round(x * S / W, 4), round(y * S / H, 4)]
def R(x, y, ox, oy): return [round((ox + x) / W, 4), round((oy + y) / H, 4)]
campo = [
    {"id": "c1", "effetto": [G(moneta=2)],             "pos": P(95, 1650)},
    {"id": "c2", "effetto": [G(bussola=2)],            "pos": P(262, 1650)},
    {"id": "c3", "effetto": [G(tavoletta=2)],          "pos": P(420, 1650)},
    {"id": "c4", "effetto": [G(freccia=1)],            "pos": P(588, 1650)},
    {"id": "c5", "effetto": [{"brucia":1}, G(gioiello=1)], "pos": P(752, 1650)},
]
# spazi: [costo viaggio]; il secondo spazio è bloccato in 2 giocatori (tutti) o 3 giocatori (3 a caso)
spazi_campo = [["stivale"], ["stivale", "stivale"]]
lvl1 = [
    {"id": "l1a", "riga": 1, "costo": ["auto"],  "pos": P(115, 1440)},
    {"id": "l1b", "riga": 1, "costo": ["auto"],  "pos": P(330, 1385)},
    {"id": "l1c", "riga": 1, "costo": ["barca"], "pos": P(540, 1425)},
    {"id": "l1d", "riga": 1, "costo": ["barca"], "pos": P(745, 1435)},
    {"id": "l1e", "riga": 2, "costo": ["auto"],  "pos": P(110, 1140)},
    {"id": "l1f", "riga": 2, "costo": ["auto"],  "pos": P(320, 1090)},
    {"id": "l1g", "riga": 2, "costo": ["barca"], "pos": P(525, 1158)},
    {"id": "l1h", "riga": 2, "costo": ["barca"], "pos": P(750, 1162)},
]
lvl2 = [
    {"id": "l2a", "riga": 3, "costo": ["auto", "auto"],   "pos": P(110, 825)},
    {"id": "l2b", "riga": 3, "costo": ["auto", "auto"],   "pos": P(320, 810)},
    {"id": "l2c", "riga": 3, "costo": ["barca", "barca"], "pos": P(530, 778)},
    {"id": "l2d", "riga": 3, "costo": ["barca", "barca"], "pos": P(738, 828)},
]
ox1, oy1 = 1584, 1351
ox2, oy2 = 1584, 2364
ricerca = [
    # riga 1..7: caselle con costo d'ingresso, collegamenti alla riga sopra, posizione
    {"riga": 1, "caselle": [
        {"costo": {"bussola":1, "freccia":1}, "pos": R(200, 850, ox2, oy2), "su": [0, 1], "bonus": "2"},
        {"costo": {"gioiello":1},             "pos": R(550, 850, ox2, oy2), "su": [1],    "bonus": "2"}],
     "lente": [G(moneta=1)], "lente_punti": 1, "quaderno": [{"assistente_nuovo":1}], "quaderno_punti": 0},
    {"riga": 2, "caselle": [
        {"costo": {"gioiello":1},               "pos": R(150, 600, ox2, oy2), "su": [0], "bonus": "2"},
        {"costo": {"tavoletta":1, "freccia":1}, "pos": R(480, 600, ox2, oy2), "su": [0], "bonus": "2"}],
     "lente": [G(bussola=1)], "lente_punti": 2, "quaderno": [{"assistente_nuovo":1}], "quaderno_punti": 1},
    {"riga": 3, "caselle": [
        {"costo": {"tavoletta":2, "freccia":1}, "pos": R(350, 340, ox2, oy2), "su": [0, 1, 2], "bonus": "4"}],
     "lente": [G(bussola=1)], "lente_punti": 4, "quaderno": [{"migliora_assistente":1}], "quaderno_punti": 2},
    {"riga": 4, "caselle": [
        {"costo": {"moneta":1, "tavoletta":1, "freccia":1}, "pos": R(130, 110, ox2, oy2), "su": [0], "bonus": "2"},
        {"costo": {"tavoletta":1, "gioiello":1},            "pos": R(360, 110, ox2, oy2), "su": [0], "bonus": "2"},
        {"costo": {"freccia":2},                            "pos": R(580, 110, ox2, oy2), "su": [0], "bonus": "2"}],
     "lente": [G(bussola=1)], "lente_punti": 6, "quaderno": [{"migliora_assistente":1}], "quaderno_punti": 4},
    {"riga": 5, "caselle": [
        {"costo": {"moneta":1, "gioiello":1}, "pos": R(350, 880, ox1, oy1), "su": [0, 1], "bonus": "4"}],
     "lente": [G(bussola=1)], "lente_punti": 9, "quaderno": [G(bussola=3)], "quaderno_punti": 6},
    {"riga": 6, "caselle": [
        {"costo": {"bussola":1, "gioiello":1},  "pos": R(160, 650, ox1, oy1), "su": [0], "bonus": "2"},
        {"costo": {"tavoletta":2, "freccia":1}, "pos": R(500, 650, ox1, oy1), "su": [0, 1], "bonus": "2"}],
     "lente": [{"pesca":1}], "lente_punti": 12, "quaderno": [{"ottieni":{"tipo":"artefatto","dove":"gioco"}}], "quaderno_punti": 8},
    {"riga": 7, "caselle": [
        {"costo": {"moneta":1, "tavoletta":1, "freccia":1}, "pos": R(220, 430, ox1, oy1), "su": [0], "bonus": "3"},
        {"costo": {"tavoletta":1, "gioiello":1},            "pos": R(540, 430, ox1, oy1), "su": [0], "bonus": "3"}],
     "lente": [G(bussola=1)], "lente_punti": 16, "quaderno": [{"sconfiggi":{"gratis":True,"solo_mio_sito":True}}], "quaderno_punti": 10},
]
tempio = {"costo": {"moneta":1, "bussola":1, "gioiello":1},
          "spazi": [{"punti": 23, "pos": R(200, 215, ox1, oy1)}, {"punti": 21, "pos": R(320, 215, ox1, oy1)},
                    {"punti": 20, "pos": R(445, 215, ox1, oy1)}, {"punti": 19, "pos": R(570, 215, ox1, oy1)}],
          "costi_tessere": [{"moneta":1, "tavoletta":2}, {"gioiello":1}, {"bussola":1, "freccia":1}],
          # pile: punti e indici dei costi richiesti
          "pile": [{"punti": 11, "costi": [0, 1, 2]}, {"punti": 6, "costi": [0, 1]}, {"punti": 6, "costi": [1, 2]},
                   {"punti": 2, "costi": [0]}, {"punti": 2, "costi": [1]}, {"punti": 2, "costi": [2]}]}
tabellone = {"uccello": {"img": "tessere/fronte/Bird Temple.webp", "campo": campo, "spazi_campo": spazi_campo,
             "livello1": lvl1, "livello2": lvl2, "scoperta": {"1": {"bussola":3}, "2": {"bussola":6}},
             "ricerca": ricerca, "tempio": tempio}}

dati = {"guardiani": guardiani, "idoli": idoli, "assistenti": assistenti, "siti1": siti1, "siti2": siti2,
        "bonus": bonus, "tabellone": tabellone, "retro_guardiano": RETRO_GUARDIANO, "retro_idolo": RETRO_IDOLO,
        "slot_idolo": {"punti": [1, 2, 3, 4],
                       "opzioni": [[{"scambio":{"paga":{"moneta":1},"poi":[G(gioiello=1)]}}], [G(freccia=1)], [G(tavoletta=2)], [G(moneta=1, bussola=1)], [{"pesca":1}]]}}
json.dump(dati, open(OUT, 'w'), ensure_ascii=False, indent=1)
print({k: len(v) for k, v in dati.items() if isinstance(v, list)})
