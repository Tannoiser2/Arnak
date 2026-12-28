# Aggiunge i due capi della Spedizione Scomparsa (Giornalista e Meccanica) ai dati.
# Idempotente: si può rilanciare. Corregge anche le tessere bonus di Sentieri Tortuosi
# (le 8 tessere a forma di rotella erano in realtà le rotelle d'oro della Meccanica).
import json, os

QUI = os.path.dirname(os.path.abspath(__file__))
DATI = os.path.join(QUI, '..', 'data')
T = 'res://assets/tessere/'

tess = json.load(open(os.path.join(DATI, 'tessere.json')))
carte = json.load(open(os.path.join(DATI, 'carte.json')))

# --- tessere bonus: via le "bt", le 6 tessere rosa in più sono quelle di Sentieri Tortuosi
vecchie_bt = {b['id']: b for b in tess['bonus'] if b['id'].startswith('bt')}
tess['bonus'] = [b for b in tess['bonus'] if not b['id'].startswith('bt')]
for b in tess['bonus']:
    if b['id'].startswith('bc'):
        b['esp'] = 'sentieri'

# --- rotelle d'oro (stessi effetti delle immagini)
ROTELLE = [
    ('r1', 'carta', [{'g': {'moneta': 1}}, {'speciale': 'usa_idolo_scoperto'}]),
    ('r2', 'carta_2', [{'pesca_fondo': 1}]),
    ('r3', 'carta_3', [{'pesca': 1}, {'viaggio': ['stivale']}]),
    ('r4', 'carta_4', [{'g': {'bussola': 1}}, {'migliora': 1}]),
    ('r5', 'carta_5', [{'g': {'tavoletta': 1}}, {'viaggio': ['aereo']}]),
    ('r6', 'carta_6', [{'g': {'bussola': 1, 'tavoletta': 1}}]),
    ('r7', 'carta_7', [{'esilia': 1}, {'g': {'tavoletta': 1}}]),
    ('r8', 'carta_8', [{'g': {'freccia': 1}}]),
]
rotelle = [{'id': i, 'img': T + 'Misc_Tokens/Deck/%s.webp' % f, 'effetto': e} for i, f, e in ROTELLE]

# --- giornali: righe [alto(2), centro(2), basso(1)]; "gratis" = azione gratuita (fulmine)
def a(eff, gratis=True):
    return {'effetto': eff, 'gratis': gratis}

def compra(tipo, n, poi=None):
    q = [{'compra': {'tipo': tipo, 'sconto': {('moneta' if tipo == 'oggetto' else 'bussola'): n}}}]
    return q + (poi or [])

GIORNALI = {
    'g1': {
        'fronte': [[a([{'g': {'bussola': 1}}, {'viaggio': ['stivale']}]), a([{'g': {'moneta': 1}}])],
                   [a([{'speciale': 'ricarica_dono'}]), a([{'brucia': 1}, {'g': {'gioiello': 1}}], False)],
                   [a([{'scambio': {'paga': {'bussola': 1}, 'poi': [{'sconfiggi': {'gratis': True, 'solo_mio_sito': True}}]}}], False)]],
        'retro': [[a([{'g': {'moneta': 1}}, {'viaggio': ['stivale']}]), a([{'g': {'bussola': 1}}])],
                  [a([{'speciale': 'ricarica_dono'}]), a([{'speciale': 'spendi_dono', 'poi': [{'g': {'gioiello': 1}}]}], False)],
                  [a([{'paga_viaggio_per': {'paga': ['stivale'], 'poi': [{'sconfiggi': {'gratis': True, 'solo_mio_sito': True}}]}}], False)]],
    },
    'g2': {
        'fronte': [[a([{'esilia': 1}, {'esilia': 1}]), a(compra('oggetto', 1), False)],
                   [a([{'migliora': 1}]), a([{'pesca_fondo': 1}])],
                   [a([{'g': {'tavoletta': 3}}], False)]],
        'retro': [[a(compra('oggetto', 2), False), a([{'esilia': 1}])],
                  [a([{'pesca': 1}]), a([{'migliora': 1}, {'migliora': 1}])],
                  [a([{'g': {'gioiello': 1}}], False)]],
    },
    'g3': {
        'fronte': [[a([{'pesca_fondo': 1}]), a([{'brucia': 1}, {'g': {'freccia': 1}}], False)],
                   [a([{'g': {'bussola': 1}}]), a([{'g': {'tavoletta': 2}}])],
                   [a(compra('artefatto', 2, [{'pesca': 1}]), False)]],
        'retro': [[a([{'g': {'freccia': 1}}]), a([{'g': {'tavoletta': 1}}])],
                  [a([{'pesca': 1}]), a([{'in_cima': 1}])],
                  [a(compra('artefatto', 3), False)]],
    },
    'g4': {
        'fronte': [[a([{'g': {'moneta': 1, 'tavoletta': 1}}]), a([{'g': {'bussola': 1}}])],
                   [a([{'speciale': 'usa_idolo_scoperto'}]), a(compra('artefatto', 1), False)],
                   [a([{'g': {'bussola': 1, 'freccia': 1}}], False)]],
        'retro': [[a([{'g': {'moneta': 1}}, {'speciale': 'usa_idolo_scoperto'}]), a([{'g': {'tavoletta': 1}}])],
                  [a(compra('artefatto', 1), False), a([{'g': {'bussola': 2}}])],
                  [a([{'scambio': {'paga': {'bussola': 1}, 'poi': [{'g': {'freccia': 2}}]}}], False)]],
    },
}
giornali = {}
for k, (gid, d) in enumerate(GIORNALI.items()):
    suf = '' if k == 0 else '_%d' % (k + 1)
    giornali[gid] = {lato: {'img': T + 'Newspapers/%s/carta%s.webp' % (lato, suf), 'righe': d[lato]} for lato in d}

tess['giornali'] = giornali
tess['articoli'] = [T + 'Articoli/articolo_%d.webp' % i for i in range(1, 16)]
tess['rotelle'] = rotelle

tess['capi']['giornalista'] = {
    'nome': 'Giornalista', 'archeologi': 2, 'slot_punti': [2, 3, 4, 0, 0], 'blu': [2, 3, 4], 'paura_slot': [],
    'slot_chiusi': [3, 4],
    'opzioni_blu': [[{'g': {'tavoletta': 1}}, {'viaggio': ['aereo']}]],
    'img': 'res://assets/plance/giornalista.webp', 'esp': 'spedizione',
    'descrizione': 'Scrive articoli sui siti dove ha un archeologo (azione gratuita pagando un simbolo viaggio del sito) e li pubblica sui due giornali per ottenerne le azioni. Il suo quaderno può salire una riga sopra la lente.',
}
tess['capi']['meccanica'] = {
    'nome': 'Meccanica', 'archeologi': 2, 'slot_punti': [1, 2, 3, 4], 'blu': [2, 3], 'paura_slot': [],
    'opzioni_blu': [[{'g': {'moneta': 1, 'bussola': 1}}, {'speciale': 'ingranaggio', 'tipo': 'argento'}]],
    'img': 'res://assets/plance/meccanica.webp', 'esp': 'spedizione',
    'ruota': 'res://assets/plance/ruota_meccanica.webp',
    # rotelle d'argento in senso orario dall'alto a sinistra
    'argento': [
        {'nome': 'moneta', 'effetto': [{'g': {'moneta': 1}}]},
        {'nome': 'barca', 'effetto': [{'viaggio': ['barca']}]},
        {'nome': 'bussola', 'effetto': [{'g': {'bussola': 1}}]},
        {'nome': 'auto', 'effetto': [{'viaggio': ['auto']}]},
    ],
    'descrizione': 'Costruisce una grande macchina: ogni ingranaggio la fa ruotare e dà l\'effetto delle rotelle che finiscono a destra. Nei round I, III e V aggiunge una rotella d\'oro; dal round III ha la scimmietta Rusty.',
}

# --- Rusty
tess['assistenti'] = [x for x in tess['assistenti'] if x['id'] != 'rusty']
tess['assistenti'].append({'id': 'rusty', 'nome': 'Rusty', 'argento': [{'speciale': 'ingranaggio', 'tipo': 'argento'}],
                           'oro': [{'speciale': 'ingranaggio', 'tipo': 'oro'}],
                           'img': T + 'Misc_Tokens/rusty.webp', 'img_oro': T + 'Misc_Tokens/rusty_oro.webp',
                           'esp': 'capo_meccanica', 'principale': False, 'fisso': True})

# --- carte iniziali
INI = [
    ('2001', 'Auto Mechanics', 'Meccanica d\'Auto', 'meccanica', ['auto'], [{'speciale': 'ingranaggio', 'tipo': 'oro'}],
     'Azione gratuita: ingranaggio d\'oro (ruota la macchina).'),
    ('2002', 'Marine Mechanics', 'Meccanica Navale', 'meccanica', ['barca'], [{'speciale': 'ingranaggio', 'tipo': 'oro'}],
     'Azione gratuita: ingranaggio d\'oro (ruota la macchina).'),
    ('2003', 'Tinkering', 'Armeggiare', 'meccanica', ['stivale'],
     [{'speciale': 'tabella', 'conta': 'rotelle_oro', 'righe': [[1, [{'g': {'moneta': 1}}]], [2, [{'speciale': 'ingranaggio', 'tipo': 'argento'}]], [3, [{'speciale': 'ingranaggio', 'tipo': 'oro'}]]]}],
     'Azione gratuita in base alle rotelle d\'oro nella macchina: 1+ moneta; 2+ ingranaggio d\'argento; 3+ ingranaggio d\'oro.'),
    ('2004', 'Teamwork', 'Lavoro di Squadra', 'meccanica', ['stivale'], [{'speciale': 'lavoro_squadra'}],
     'Azione gratuita: ingranaggio d\'argento. OPPURE, se hai 3 assistenti, esilia questa carta per aggiungere una rotella d\'oro della coppia di riserva.'),
    ('2005', 'Exploration', 'Esplorazione', 'giornalista', ['auto'], [{'g': {'bussola': 1}}],
     'Azione gratuita: guadagna 1 bussola.'),
    ('2006', 'Investigation', 'Inchiesta', 'giornalista', ['barca'], [{'g': {'bussola': 1}}, {'speciale': 'inchiesta'}],
     'Azione gratuita: guadagna 1 bussola. E puoi pagare un Aereo per scrivere un articolo di approfondimento.'),
    ('2007', 'Reporting', 'Cronaca', 'giornalista', ['auto'],
     [{'speciale': 'tabella', 'conta': 'articoli_scritti', 'righe': [[0, [{'g': {'moneta': 1}}]], [2, [{'g': {'tavoletta': 1}}]], [5, [{'g': {'moneta': 1, 'tavoletta': 1}}]]]}],
     'Azione gratuita in base agli articoli scritti: 0+ moneta; 2+ tavoletta; 5+ moneta e tavoletta.'),
    ('2008', 'Interview', 'Intervista', 'giornalista', ['barca'], [{'g': {'moneta': 1}}, {'speciale': 'intervista'}],
     'Azione gratuita: guadagna 1 moneta. E puoi spostare in fondo alla sua pila il primo assistente di una pila della plancia rifornimento.'),
]
for id_, en, nome, capo, viaggio, eff, testo in INI:
    carte['carte'][id_] = {'id': id_, 'tipo': 'iniziale', 'en': en, 'nome': nome, 'testo': testo, 'effetto': eff,
                           'gratis': True, 'capo': capo, 'viaggio': viaggio, 'costo': 0, 'punti': 0,
                           'img': 'res://assets/carte/%s.webp' % en.replace(' ', '_'), 'espansione': 'spedizione'}

json.dump(tess, open(os.path.join(DATI, 'tessere.json'), 'w'), ensure_ascii=False, indent=1)
json.dump(carte, open(os.path.join(DATI, 'carte.json'), 'w'), ensure_ascii=False, indent=1)
print('ok: bt rimosse', len(vecchie_bt), '- capi', list(tess['capi']))
