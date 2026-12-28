# Ricompone in italiano le carte di Arnak mantenendo la grafica originale:
# - titolo: cancella il nome inglese dal cartiglio e scrive il nome italiano;
# - riquadro dell'effetto: cancella il testo inglese (inpainting sulla pergamena) e
#   compone il testo italiano con le icone originali in linea.
# Uso: python3 ricomponi_carte.py <cartella_originali_700px> <cartella_icone>
import json, os, re, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont

QUI = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/All Cards/fronte/'
ICONE = sys.argv[2] if len(sys.argv) > 2 else '/home/claude/icone/'
OUT = os.path.join(QUI, '..', 'assets', 'carte')
FONT = os.path.join(QUI, '..', 'assets', 'font')
F_TITOLO = os.path.join(FONT, 'Alegreya-Bold.ttf')
F_TESTO = os.path.join(FONT, 'Alegreya-Medium.ttf')
F_SC = os.path.join(FONT, 'AlegreyaSC-Bold.ttf')
INCHIOSTRO = (44, 30, 18)

# Testo delle facce: {icona} in linea, | = a capo, {o} = riga "OPPURE"
FACCE = {
 # --- oggetti base
 'Ostrich': '{pesca}|{archeologo} con uno sconto di {auto}.',
 'Watch': '{lampo}{moneta}{moneta}|{o}|Passa per ottenere {moneta}{moneta}{moneta}.',
 'Chronometer': '{lampo}{moneta}{bussola}|{o}|Passa per ottenere {bussola}{bussola}{bussola}.',
 'Binoculars': 'Attiva un qualsiasi sito {liv1}.',
 'Flask': 'Esilia questa carta per|{pesca}{pesca}{pesca}.',
 'Journal': 'Esilia questa carta per far|avanzare gratis il tuo {quaderno}.',
 'Dog': '{bussola}|Attiva un sito {campo} non occupato.',
 'Precision Compass': 'Compra un {artefatto} con uno sconto|di {bussola}{bussola}{bussola}; puoi prendere anche|la prima carta del mazzo artefatti.',
 'Rough Map': 'Esilia questa carta per|ottenere {bussola}{bussola}{bussola}.',
 'Sturdy Boots': '{bussola}|{archeologo} con uno sconto di {stivale}{stivale}.',
 'Airdrop': 'Esilia questa carta per|prendere un {oggetto} in mano.',
 'Large Backpack': '{moneta}|Pesca una carta dal fondo|del tuo mazzo.',
 'Sea Turtle': '{pesca}|{archeologo} con uno sconto di {barca}.',
 'Bow and Arrows': 'Ottieni {bussola} per ogni {guardiano} sui siti|che occupi e per ogni {guardiano}|sconfitto, fino a 3.',
 'Lantern': 'Attiva un qualsiasi sito {campo}.',
 'Brush': 'Ottieni {bussola} per ogni {idolo}|che possiedi, fino a 3.',
 'Army Knife': 'Scegli due opzioni diverse:|{esilia}{moneta}{bussola}{tavoletta}',
 'Theodolite': '{moneta}|Ottieni {bussola} per ogni tuo {archeologo}|già piazzato sul tabellone.',
 'Whip': 'Esilia questa carta per comprare|un {artefatto} con uno sconto|di {bussola}{bussola}{bussola}{bussola}.',
 'Fishing Rod': 'Compra un {oggetto} con uno sconto|di {moneta}{moneta}{moneta}; puoi prendere anche|la prima carta del mazzo oggetti.',
 'Bear Trap': 'Esilia questa carta per sconfiggere|un {guardiano} su un sito non|occupato da altri giocatori.',
 'Tent': 'Attiva un sito che occupi.|Se è un sito {liv2}, devi prima|pagare {bussola}{bussola}.',
 'Hot Air Balloon': 'Esilia questa carta per {archeologo}|con uno sconto di {aereo}; se scopri|un nuovo sito, anche di {bussola}{bussola}{bussola}.',
 'Aeroplane': '{archeologo} con uno sconto di {aereo};|se scopri un nuovo sito, hai|anche uno sconto di {bussola}{bussola}.',
 # --- artefatti base
 'Stone Key': 'Riporta un {idolo} da uno spazio|della tua plancia alle casse|dei rifornimenti.',
 'Ornate Hammer': "Esilia l'{oggetto} più a destra della fila.|Prendi un {oggetto} dall'esilio e|mettilo in fondo al tuo mazzo.",
 'Star Charts': 'Paga {moneta} per attivare|2 diversi siti {campo}.',
 'Crystal Earring': 'Pesca fino a 3 carte e tienine 1.|Puoi rimetterne 1 in cima al mazzo;|{brucia} le altre.',
 "Pathfinder's Staff": 'Ricolloca un tuo {archeologo} piazzato|su un sito {campo} o {liv1} e attivalo.',
 "Pathfinder's Sandals": 'Ricolloca un tuo {archeologo} piazzato|su un sito {campo} e attivalo.',
 'Tigerclaw Hairpin': '{esilia}|Attiva un sito {campo}|non occupato.',
 "Guardian's Ocarina": 'Riporta sulla plancia un {archeologo}|piazzato. Ogni tuo simbolo viaggio|vale come {aereo} in questo round.',
 'Passage Shell': '{archeologo} su un sito {campo} gratis.|Puoi attivarlo due volte|invece di una.',
 'Sundial': '{tavoletta}{tavoletta}|{o}|Passa per ottenere {gioiello}.',
 'Decorated Horn': 'Scambia un tuo {assistente} con uno|della plancia rifornimento: il nuovo|è dello stesso livello e pronto.',
 'Guiding Stone': 'Rivela la prima tessera della|pila {liv1}, attivala e|mettila in fondo.',
 "Guardian's Crown": 'Sposta un {guardiano} da un sito che occupi|a un sito {campo} o {liv1} non occupato|e senza guardiano. Attiva quel sito.',
 'Obsidian Earring': 'Pesca fino a 2 carte dal fondo|del mazzo. Tienine 1,|{brucia} l\'altra.',
 'Monkey Medallion': 'Prendi un {oggetto} e mettilo|in cima al tuo mazzo.',
 'War Mask': '{freccia}|Non prendi {paura} dai {guardiano}|in questo round.',
 'Inscribed Blade': 'Fai avanzare la ricerca con uno|sconto di {freccia} oppure {tavoletta}{tavoletta}.',
 'Guiding Skull': 'Paga {bussola} per rivelare la prima|tessera della pila {liv2}, attivarla|e metterla in fondo.',
 'Ancient Wine': '{moneta}|Usa il lato oro di un {assistente}|della plancia rifornimento.',
 'Coconut Flask': '{moneta}{moneta}|Usa il lato argento di un {assistente}|della plancia rifornimento.',
 'Idol of Ara-Anu': 'Fai avanzare la ricerca|con uno sconto di {gioiello}.',
 # --- oggetti Capi Spedizione
 'Army Belt': 'Scegli due opzioni diverse:|compra un {oggetto} con sconto {moneta}{moneta},|{pesca}, {ricarica}',
 'Parachute': '{bussola}|Puoi esiliare questa carta per {archeologo}|con uno sconto di {aereo}{aereo}.',
 'Cat': '{moneta}|Puoi attivare un sito {campo}|occupato.',
 'Goat': '{pesca}|{archeologo} con uno sconto di {stivale}.',
 'Little Monkey': '{lampo}{moneta}{moneta}|Puoi esiliare un {oggetto} dalla|fila e rimpiazzarlo.',
 'Landing Net': '{lampo}{moneta}{moneta}|Per il resto del round, gli {oggetto}|che compri puoi metterli in cima al mazzo.',
 'Sieve': '{moneta}|Puoi {pesca}{brucia}|fino a due volte.',
 'Hammock': 'Ricolloca un tuo {archeologo} da un sito {liv1}|a un sito {campo} e attivalo.',
 'Camera': 'Attiva un qualsiasi sito {liv1}|in una fila dove hai|un {archeologo} piazzato.',
 'Iron Rations': '{ricarica}|{o}|{moneta}  e un dono di {guardiano} di nuovo usabile',
 'Shovel': 'Compra un {artefatto} con uno sconto|di {bussola}{bussola} ed esilialo dopo|averne risolto l\'effetto.',
 'First Aid Kit': 'Guarda le prime 4 carte del mazzo.|Esiliane fino a 2 oppure tienine 1.|Rimetti le altre nell\'ordine che vuoi.',
 'Hand Lens': 'Scegli 1, 2 o tutte e 3 fra:|{pesca}{moneta}{tavoletta}|se la lente è avanzata di 2, 4 o 7 righe.',
 'Crowbar': 'Esilia una carta dalla fila|e rimpiazzala. Poi compra un {oggetto}|o un {artefatto} con uno sconto di 2.',
 'Tool Box': 'Usa l\'effetto di un {oggetto} della fila.|(Se quell\'oggetto dice di esiliarsi,|esilia invece la Cassetta.)',
 # --- artefatti Capi Spedizione
 'Divine Riders': '{tavoletta}{tavoletta}|In questo round puoi usare il dono|di un {guardiano} come {lampo}{migliora}.',
 "Pathfinder's Hat": 'Ricolloca un tuo {archeologo} da un sito {campo}|a un altro sito {campo}|e attivalo.',
 'Cursed Idol': '{paura}|Usa uno qualsiasi degli effetti|degli spazi idolo della tua plancia.',
 'Rod of Division': '{pesca}{pesca}|Puoi {brucia} una delle carte|pescate per {esilia}{moneta}.',
 'Pedestal': 'Rimuovi dal gioco un tuo {idolo}|in uno spazio della plancia|per ottenere {moneta}{moneta}{moneta}.',
 'Cape of Dawn': "Se nell'area di gioco non c'è nessun'altra|carta, {pesca}{pesca}.|Altrimenti {moneta}{moneta}{moneta}.",
 'Friendship Medallion': 'Prendi un {assistente} e migliorane uno,|in qualsiasi ordine.|Devono essere 2 assistenti diversi.',
 'Ruby Candleholder': '{esilia}{moneta}|{o}|Se la giochi dalla mano, puoi|esiliarla per ottenere {gioiello}.',

 # --- Rifornimento Inaspettato
 'Calendar': 'In base al round:|I {moneta}{esilia}   II {bussola}{esilia}   III {bussola}{tavoletta}|IV {pesca}{tavoletta}   V {pesca} e un dono di|{guardiano} di nuovo usabile',
 'Crossbow': 'Ottieni {esilia} o {bussola} per ogni {guardiano}|sui siti che occupi e per ogni|{guardiano} sconfitto, fino a 3.',
 'Fancy Tea Set': 'Rimetti in cima al mazzo una|carta che hai giocato.|Chi possiede questa carta vince i pareggi.',
 'Idol Research': 'Usa uno qualsiasi degli effetti|degli spazi idolo della tua plancia.',
 'Kitty': 'Attiva un sito {campo} occupato.',
 'Metal Detector': '{lampo}{moneta}{moneta}{moneta}|{o}|Compra un {artefatto} con uno|sconto di {bussola}{bussola}.',
 'Plaster Casting': '{bussola}{tavoletta}|Per il resto del round, ottieni {tavoletta}|ogni volta che sconfiggi un {guardiano}.',
 'Puppy': 'Attiva un sito {campo} non occupato.',
 'Rope Ladder': 'Attiva un sito nella riga subito sopra|un tuo {archeologo}. Se è un sito {liv2},|prendi {paura}{paura}.',
 'Shipping Crate': 'Compra un {oggetto} con uno sconto|di {moneta}{moneta}. Pesca una carta|dal fondo del tuo mazzo.',
 'Stew Pot': "Usa il lato oro di un {assistente}|tuo o di un avversario.",
 "Surveyor's Set": 'Scopri un sito con uno|sconto di {bussola}{bussola}.',
 'Thermometer': 'Scegli in base alle altre carte|nella tua area di gioco:|0+ {pesca}   3+ {bussola}{migliora}   8+ {bussola}{bussola}{migliora}',
 'Lesser Tribute Altar': 'Pesca una carta dal fondo|del tuo mazzo.|SPECIALE: il costo si paga con {bussola}|e {moneta} in qualsiasi combinazione.',
 'Alabaster Statue': 'Fai avanzare la ricerca con uno|sconto di {tavoletta}{tavoletta}. Poi, se hai scelto|la lente, {esilia}; altrimenti {pesca}.',
 'Beads of Mourning': 'Prendi in mano una {paura}.|Ottieni {migliora} per ogni {paura} in mano|e in gioco, fino a 3.',
 "Charmer's Flute": 'Rimetti in cima al mazzo una|carta che hai giocato.|{o}|Attiva un sito {liv1} occupato|da un altro giocatore.',
 'Coins of Mourning': 'Prendi in mano una {paura}.|Ottieni {moneta} per ogni {paura} in mano|e in gioco, fino a 3.',
 'Cursed Runes': '{tavoletta}{tavoletta}|Puoi riprendere in mano una {paura}|dalla tua area di gioco.',
 'Fins of Tekal': '{barca}{barca}|Fai un\'altra azione principale|in questo turno.',
 'Footprints of Artan': '{auto}{auto}|Fai un\'altra azione principale|in questo turno.',
 'Grand Tribute Altar': '{gioiello}|SPECIALE: il costo si paga con {bussola}|e {moneta} in qualsiasi combinazione.',
 'Greater Tribute Altar': '{freccia}|SPECIALE: il costo si paga con {bussola}|e {moneta} in qualsiasi combinazione.',
 "Guardian's Maw": 'Gira a faccia in giù il dono non usato|di un tuo {guardiano} per ottenere|{freccia}{freccia}.',
 'Mirror Stone': 'Attiva un sito {campo}|o {liv1} occupato.',
 'Obsidian Feathers': '{pesca}|Metti una {freccia} sul tuo {quaderno}:|la ottieni dopo la prossima|ricerca col {quaderno}.',
 'Ominous Chalice': '{moneta}{migliora}|SPECIALE: se esili questa carta,|ottieni {paura} e {moneta}.',
 'Ominous Medallion': '{esilia}|SPECIALE: se esili questa carta,|ottieni {paura}.',
 'Ominous Warpaint': '{sconfiggi}|SPECIALE: se esili questa carta,|ottieni {paura}{paura}.',
 "Pathfinder's Mantle": 'Ricolloca un tuo {archeologo} piazzato|su un sito {liv1} o {liv2}|e attivalo.',
 'Ritual Incense': '{pesca} e lato argento di un {assistente}|{o}|Se la giochi dalla mano, puoi esiliarla|per {pesca} e lato oro di un {assistente}.',
 'Ruby Pedestal': 'Togli dal gioco un tuo {idolo}|da uno spazio della plancia|per ottenere {gioiello}.',
 'Runechime': '{tavoletta}|Un dono di {guardiano}|di nuovo usabile.',
 'Sistrum': '{freccia}|Un dono di {guardiano}|di nuovo usabile.',
 'Stones of Mourning': 'Prendi in mano una {paura}.|Ottieni {tavoletta} per ogni {paura} in mano|e in gioco, fino a 3.',
 'Sunstone Amulet': 'Compra un {artefatto} con sconto|di {bussola}{bussola}{bussola} e mettilo in mano|senza usarne l\'effetto.',
 'The Golden Wing': '{moneta}{moneta}{moneta}|Per questo round puoi comprare|un {aereo} per {moneta}.',
 'Twin-faced Oracle': '{pesca}|Pesca una carta dal fondo|del tuo mazzo.',
 'Untainted Ruby': 'Se non hai {paura} nella tua|area di gioco, ottieni {gioiello}.',
 'Waystones': 'Scambia di posto due tessere|sito {liv1} sulla mappa.|Attivane una.',
 'Wings of Ara-Anu': '{aereo}{aereo}|Fai un\'altra azione principale|in questo turno.',

 # --- La Spedizione Scomparsa
 'Cursed Coin': '{moneta}{moneta}|Puoi riprendere in mano una {paura}|dalla tua area di gioco.',
 'Confused Compass': '{archeologo} su un sito {campo} gratis. Invece|di attivarlo, attiva la tessera in fondo|alla pila {liv1}.',
 'Improvised Weapon': '{esilia}{esilia}|{o}|Esilia questa carta per ottenere {freccia}.',
 'Thoughtful Gift': 'Esilia questa carta e {brucia}|per prendere in mano un {oggetto}.',
 'Soda Pop': 'Esilia questa carta per ottenere {bussola}|e rimettere in cima al mazzo|una carta che hai giocato.',
 'Dinghy': '{lampo}{bussola}|E un\'altra {bussola} se hai un {archeologo}|su un sito che richiede {barca}.',
 'Map to the Temple': 'Esilia questa carta per pescare|una carta dal fondo del mazzo|e ottenere {bussola}{bussola}.',
 'Calming Extract': 'Rimetti in cima una carta giocata, {esilia}|{o}|Esilia questa carta per {sconfiggi}.',
 'Notes on Guardians': 'Ottieni {tavoletta} per ogni {guardiano} sui siti|che occupi e per ogni {guardiano}|sconfitto, fino a 3.',
 'Flare Gun': '{lampo} Esilia questa carta per|{esilia}{bussola}{aereo}',
 'Radio Tranceiver': 'Usa il lato oro di un {assistente}|della riserva, poi mettilo in fondo|alla sua pila.',
 "Prof. Kutil's Diary": 'Scegli 1, 2 o tutte e 3 fra:|{pesca}{esilia}{bussola}|se il {quaderno} è avanzato di 1, 3 o 5 righe.',
 'Motorcycle': '{lampo}{bussola}|E un\'altra {bussola} se hai un {archeologo}|su un sito che richiede {auto}.',
 'Saddle': 'Un dono di {guardiano} di nuovo usabile, {esilia}|{o}|Gira un dono non usato per {bussola}{bussola}{bussola}.',
 'Wicker Cart': 'Scegli 1, 2, 3 o tutte e 4 fra: dono di|{guardiano} di nuovo usabile, {esilia}{moneta}{bussola}|secondo i {guardiano} sconfitti: 0, 1, 2, 3+.',
 'Spectacles': '{bussola}{tavoletta}|In questo round puoi comprare|anche gli artefatti esiliati.',
 'Repaired Plane': 'Riporta sulla plancia un tuo|{archeologo} piazzato.',
 "Miner's Helmet": '{lampo}{moneta}{bussola}|In questo round ignori le {paura}|negli effetti delle tessere sito.',
 "Jeweler's Loupe": 'Metti un {gioiello} sulla tua lente:|lo ottieni dopo la prossima|ricerca con la lente.',
 'Walking Stick': '{archeologo} su un sito {campo} con sconto|di {stivale}. Puoi attivare anche|un sito {campo} vicino.',
 'Owl Idol': '{tavoletta}{tavoletta}{tavoletta}|{o}|{migliora} per ogni tuo spazio con un {idolo}.',
 'Tale of the Origin': '{gioiello}|In questo round puoi usare il dono|di un {guardiano} come {lampo}{tavoletta}.',
 'Mantle of Dusk': 'Se non hai carte in mano, {pesca}{pesca}.|Altrimenti ottieni {gioiello}.',
 'Dark Statuette': 'Guarda tutto il tuo mazzo. Lascia le {paura},|tieni fino a 2 carte e {brucia} le altre.',
 'Sacred Branch': 'Gira un dono di {guardiano} per ottenere|il suo costo: per ogni viaggio {bussola},|per una carta {pesca}.',
 'Magnetic Ore': '{freccia}|Puoi cambiare {moneta} in {bussola}|fino a 3 volte.',
 "Guardian's Blessing": 'Se hai un dono di {guardiano} non usato,|ottieni {gioiello}. Altrimenti {freccia}|e un dono di nuovo usabile.',
 'Stone Calendar': 'Attiva un sito {campo}.|Puoi passare per iniziare il prossimo|round con una carta in più.',
 'Stone Feather': '{pesca}{tavoletta}|Metti una {tavoletta} sul tuo {quaderno}:|la ottieni dopo la prossima|ricerca col {quaderno}.',
 'Scepter of Kar-Kal': '{freccia}|{o}|Se lo giochi dalla mano, puoi esiliarlo|per prendere un {artefatto} della fila.',
 'Guardian Hatchling': '{bussola}{bussola}|{o}|Attiva un sito {liv1} con un {guardiano}.',
 'Gong of Awakening': '{moneta}{moneta}|{o}|Se lo giochi dalla mano, fino a 3 doni|di {guardiano} di nuovo usabili.',
 'Peculiar Egg': 'Nessun effetto.|{o}|Se lo giochi dalla mano, puoi|esiliarlo per {moneta}{sconfiggi}.',
 # --- promo
 'Saxophone': 'Usa il lato argento di fino a tre|{assistente} della plancia rifornimento.',
 "Soothsayer's Runes": "Scegli il mazzo di un avversario, prendi|una carta e copiane l'effetto. Poi|rimettila in cima al suo mazzo.",
 'Rat': 'Riporta sulla plancia un tuo|{archeologo} piazzato su un sito {campo}.',
 'Alicorn': '{moneta}{triangolo}{sconfiggi}|Poi gira il guardiano a faccia|in giù senza usarne il dono.',
}

_icone = {}
def icona(nome, h):
    if nome not in _icone:
        im = Image.open(os.path.join(ICONE, nome + '.png')).convert('RGBA')
        if nome in ('barca', 'auto', 'aereo', 'stivale'):
            m = Image.new('L', im.size, 0)
            ImageDraw.Draw(m).ellipse((4, 4, im.width - 4, im.height - 4), fill=255)
            im.putalpha(m)
        bb = im.getchannel('A').getbbox()
        _icone[nome] = im.crop(bb) if bb else im
    im = _icone[nome]
    w = max(1, round(im.width * h / im.height))
    return im.resize((w, h), Image.LANCZOS)

def tokenizza(riga):
    return [t for t in re.split(r'(\{[a-z0-9]+\})', riga) if t != '']

def misura_riga(riga, font, hi):
    w = 0
    for t in tokenizza(riga):
        if t.startswith('{'):
            w += icona(t[1:-1], hi).width + 4
        else:
            w += font.getlength(t)
    return w

def componi(img, box, testo, base=34):
    x0, y0, x1, y1 = box
    righe = testo.split('|')
    for dim in range(base, 13, -1):
        font = ImageFont.truetype(F_TESTO, dim)
        solo_icone = lambda r: all(t.startswith('{') for t in tokenizza(r))
        alt = []
        for r in righe:
            if r == '{o}':
                alt.append(int(dim * 1.1))
            elif solo_icone(r):
                alt.append(int(dim * 2.3))
            else:
                alt.append(int(dim * 1.42))
        if sum(alt) > (y1 - y0):
            continue
        larg = []
        for r, a in zip(righe, alt):
            hi = int(a * 0.92) if solo_icone(r) else int(dim * 1.3)
            larg.append(0 if r == '{o}' else misura_riga(r, font, hi))
        if max(larg) <= (x1 - x0):
            break
    d = ImageDraw.Draw(img)
    y = y0 + ((y1 - y0) - sum(alt)) / 2
    for r, a, lw in zip(righe, alt, larg):
        if r == '{o}':
            fo = ImageFont.truetype(F_SC, int(dim * 0.9))
            t = 'oppure'
            tw = fo.getlength(t)
            cx = (x0 + x1) / 2
            d.line((cx - tw / 2 - 70, y + a / 2, cx - tw / 2 - 12, y + a / 2), fill=INCHIOSTRO, width=2)
            d.line((cx + tw / 2 + 12, y + a / 2, cx + tw / 2 + 70, y + a / 2), fill=INCHIOSTRO, width=2)
            d.text((cx, y + a / 2), t, font=fo, fill=INCHIOSTRO, anchor='mm')
            y += a
            continue
        hi = int(a * 0.92) if all(t.startswith('{') for t in tokenizza(r)) else int(dim * 1.3)
        x = x0 + ((x1 - x0) - lw) / 2
        cy = y + a / 2
        for t in tokenizza(r):
            if t.startswith('{'):
                ic = icona(t[1:-1], hi)
                img.alpha_composite(ic, (int(x), int(cy - ic.height / 2)))
                x += ic.width + 4
            else:
                d.text((x, cy), t, font=font, fill=INCHIOSTRO, anchor='lm')
                x += font.getlength(t)
        y += a

def cancella(img_rgb, box, soglia=60):
    x0, y0, x1, y1 = box
    a = np.array(img_rgb)
    roi = a[y0:y1, x0:x1].astype(np.int16)
    sfondo = cv2.medianBlur(roi.astype(np.uint8), 31).astype(np.int16)
    diff = np.abs(roi - sfondo).sum(axis=2)
    mask = (diff > soglia).astype(np.uint8) * 255
    mask = cv2.dilate(mask, np.ones((9, 9), np.uint8))
    full = np.zeros(a.shape[:2], np.uint8)
    full[y0:y1, x0:x1] = mask
    out = cv2.inpaint(a, full, 9, cv2.INPAINT_TELEA)
    # leggera uniformazione del riquadro per eliminare aloni
    blur = cv2.GaussianBlur(out, (0, 0), 3)
    sel = cv2.dilate(full, np.ones((9, 9), np.uint8)) > 0
    out[sel] = blur[sel]
    return Image.fromarray(out)

def cancella_forte(img_rgb, box, soglia=28):
    """Per i riquadri con icone grandi e tabelle: sfondo stimato su una finestra molto ampia."""
    x0, y0, x1, y1 = box
    a = np.array(img_rgb)
    roi = a[y0:y1, x0:x1]
    small = cv2.resize(roi, (max(1, roi.shape[1] // 4), max(1, roi.shape[0] // 4)), interpolation=cv2.INTER_AREA)
    sf = cv2.medianBlur(small, 25)
    sf = cv2.resize(sf, (roi.shape[1], roi.shape[0]), interpolation=cv2.INTER_LINEAR)
    diff = np.abs(roi.astype(np.int16) - sf.astype(np.int16)).sum(axis=2)
    mask = (diff > soglia).astype(np.uint8) * 255
    mask = cv2.dilate(mask, np.ones((15, 15), np.uint8))
    full = np.zeros(a.shape[:2], np.uint8)
    full[y0:y1, x0:x1] = mask
    out = cv2.inpaint(a, full, 15, cv2.INPAINT_TELEA)
    blur = cv2.GaussianBlur(out, (0, 0), 5)
    sel = cv2.dilate(full, np.ones((15, 15), np.uint8)) > 0
    out[sel] = blur[sel]
    return Image.fromarray(out)

def titolo(img, nome_it, tipo):
    # cartiglio del titolo: x 120-462, y 52-104 (carta 632x882)
    box = (124, 54, 458, 102)
    rgb = cancella(img.convert('RGB'), (124, 54, 474, 102) if tipo == 'artefatto' else box, soglia=70)
    img = rgb.convert('RGBA')
    d = ImageDraw.Draw(img)
    for dim in range(36, 16, -1):
        f = ImageFont.truetype(F_TITOLO, dim)
        if f.getlength(nome_it) <= box[2] - box[0] - 10:
            break
    d.text(((box[0] + box[2]) / 2, (box[1] + box[3]) / 2 + 1), nome_it, font=f, fill=INCHIOSTRO, anchor='mm')
    return img

def applica_faccia(img, tipo, faccia, forte=False):
    if forte:
        zone = [(14, 500, 614, 758)] if tipo == 'oggetto' else [(80, 480, 604, 556), (44, 548, 604, 768)]
        rgb = img.convert('RGB')
        for z in zone:
            rgb = cancella_forte(rgb, z)
            rgb = cancella_forte(rgb, z, 18)
        img = rgb.convert('RGBA')
        componi(img, (40, 504, 592, 744) if tipo == 'oggetto' else (80, 500, 596, 750), faccia)
        return img
    if tipo == 'oggetto':
        zone = [(26, 496, 606, 664), (58, 658, 562, 750)]
        comp = (40, 504, 592, 732)
    else:
        zone = [(78, 490, 604, 560), (50, 552, 604, 664), (58, 658, 562, 750)]
        comp = (80, 500, 596, 732)
    rgb = img.convert('RGB')
    for z in zone:
        rgb = cancella(rgb, z, soglia=42)
    for z in zone:
        rgb = cancella(rgb, z, soglia=26)
    img = rgb.convert('RGBA')
    componi(img, comp, faccia)
    return img

def main():
    dati = json.load(open(os.path.join(QUI, '..', 'data', 'carte.json')))
    fatte = 0
    solo = os.environ.get('SOLO_PREFISSO', '')
    for id_, c in dati['carte'].items():
        if solo and not id_.startswith(solo):
            continue
        if c['tipo'] not in ('oggetto', 'artefatto', 'paura') and not c['id'].startswith('00'):
            continue
        nome_file = os.path.basename(c['img']).replace('_', ' ').replace('.webp', '')
        src = os.path.join(SRC, nome_file + '.webp')
        if not os.path.exists(src):
            src = os.path.join(SRC, nome_file.replace(' ', "'", 0) + '.webp')
        if not os.path.exists(src):
            alt = [f for f in os.listdir(SRC) if f.replace("'", '').replace(' ', '_').lower() == os.path.basename(c['img']).lower()]
            if not alt:
                print('manca', c['en']); continue
            src = os.path.join(SRC, alt[0])
        img = Image.open(src).convert('RGBA')
        if img.size != (632, 882):
            img = img.resize((632, 882), Image.LANCZOS)
        img = titolo(img, c['nome'], c['tipo'])
        faccia = FACCE.get(c['en'])
        if faccia:
            img = applica_faccia(img, c['tipo'], faccia, c['id'][0] in '32')
        out = os.path.join(OUT, os.path.basename(c['img']))
        from arrotonda import arrotonda
        arrotonda(img.convert('RGB').resize((520, round(520 * 882 / 632)), Image.LANCZOS)).save(out, 'WEBP', quality=88)
        fatte += 1
    print('carte ricomposte:', fatte)

if __name__ == '__main__':
    if len(sys.argv) > 3:
        # anteprima di alcune carte
        nomi = sys.argv[3].split(',')
        dati = json.load(open(os.path.join(QUI, '..', 'data', 'carte.json')))
        imgs = []
        for c in dati['carte'].values():
            if c['en'] in nomi:
                f = [x for x in os.listdir(SRC) if x.replace("'", '').replace(' ', '_').lower() == os.path.basename(c['img']).lower()][0]
                img = Image.open(os.path.join(SRC, f)).convert('RGBA').resize((632, 882))
                img = titolo(img, c['nome'], c['tipo'])
                if c['en'] in FACCE:
                    img = applica_faccia(img, c['tipo'], FACCE[c['en']], c['id'][0] in '32')
                imgs.append(img)
        S = Image.new('RGB', (632 * min(4, len(imgs)), 882 * ((len(imgs) + 3) // 4)))
        for i, im in enumerate(imgs):
            S.paste(im.convert('RGB'), ((i % 4) * 632, (i // 4) * 882))
        S.thumbnail((1800, 1800))
        S.save('/home/claude/sheets/ricomposte.jpg', quality=85)
    else:
        main()
