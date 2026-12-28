# Ricompone in italiano le 24 carte iniziali dei Capi Spedizione.
# Cancella solo le parti in inglese (titolo, "OR", frasi) e le riscrive in italiano,
# lasciando intatte icone e illustrazioni.
# Uso: python3 ricomponi_capi.py [cartella_originali] [cartella_icone] [anteprima.jpg]
import json, os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont

QUI = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/All Cards/fronte/'
ICONE = sys.argv[2] if len(sys.argv) > 2 else os.path.join(QUI, 'icone')
sys.argv = [sys.argv[0], SRC, ICONE]
sys.path.insert(0, QUI)
import ricomponi_carte as rc  # noqa: E402

OUT = os.path.join(QUI, '..', 'assets', 'carte')
F_SC = rc.F_SC
CHIARO = (246, 240, 226)

def cancella_chiaro(img_rgb, box, soglia=150):
    """Cancella testo chiaro su fondo scuro (inpainting)."""
    a = np.array(img_rgb)
    x0, y0, x1, y1 = box
    zona = a[y0:y1, x0:x1]
    g = cv2.cvtColor(zona, cv2.COLOR_RGB2GRAY)
    m = (g > soglia).astype(np.uint8) * 255
    m = cv2.dilate(m, np.ones((5, 5), np.uint8))
    full = np.zeros(a.shape[:2], np.uint8)
    full[y0:y1, x0:x1] = m
    out = cv2.inpaint(a, full, 9, cv2.INPAINT_TELEA)
    return Image.fromarray(out)

def scrivi(img, cx, cy, testo, dim, colore, font=None, maxw=None):
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(font or rc.F_TESTO, dim)
    while maxw and f.getlength(testo) > maxw and dim > 12:
        dim -= 1
        f = ImageFont.truetype(font or rc.F_TESTO, dim)
    d.text((cx, cy), testo, font=f, fill=colore, anchor='mm')

def oppure(img, y, chiaro=False):
    """Sostituisce la parola OR centrata alla quota y."""
    box = (236, y - 17, 396, y + 17)
    rgb = img.convert('RGB')
    rgb = cancella_chiaro(rgb, box) if chiaro else rc.cancella(rgb, box, soglia=60)
    img = rgb.convert('RGBA')
    scrivi(img, 316, y, 'OPPURE', 27, CHIARO if chiaro else rc.INCHIOSTRO, F_SC)
    return img

def paragrafo(img, box, testo, soglia=60, base=36):
    rgb = rc.cancella(img.convert('RGB'), box, soglia=soglia)
    rgb = rc.cancella(rgb, box, soglia=30)
    img = rgb.convert('RGBA')
    rc.componi(img, box, testo, base=base)
    return img

def esilia_per(img):
    box = (130, 628, 502, 676)
    img = cancella_chiaro(img.convert('RGB'), box).convert('RGBA')
    scrivi(img, 316, 652, 'Esilia questa carta per', 30, CHIARO, maxw=360)
    return img

def tappa(img, box):
    """Inpainting dell'intero rettangolo (icone colorate da togliere)."""
    a = np.array(img.convert('RGB'))
    m = np.zeros(a.shape[:2], np.uint8)
    x0, y0, x1, y1 = box
    m[y0:y1, x0:x1] = 255
    return Image.fromarray(cv2.inpaint(a, m, 11, cv2.INPAINT_TELEA)).convert('RGBA')

def speciale(img, y_tit, box_testo, testo, soglia=60):
    # il riquadro SPECIALE ha un fondo uniforme: lo si ridipinge col suo colore
    a = np.array(img.convert('RGB'))
    x0, y0, x1, y1 = box_testo
    col = np.median(a[y0:y1, x0:x1].reshape(-1, 3), axis=0)
    a[y_tit - 16:y1, x0:x1] = col
    a[y_tit - 16:y_tit + 16, 196:436] = col
    img = Image.fromarray(a).convert('RGBA')
    d = ImageDraw.Draw(img)
    d.line((x0 + 30, y_tit, 250, y_tit), fill=rc.INCHIOSTRO, width=1)
    d.line((382, y_tit, x1 - 30, y_tit), fill=rc.INCHIOSTRO, width=1)
    scrivi(img, 316, y_tit, 'SPECIALE', 22, rc.INCHIOSTRO, F_SC)
    rc.componi(img, (x0, y_tit + 14, x1, y1), testo, base=26)
    return img

FRASE_SITO = 'E se in questo turno scopri|un nuovo sito, puoi pescare|%s e sceglierne 1.'

# id -> lista di operazioni
LAVORI = {
    '1001': [('or', 430)],
    '1002': [('par', (50, 428, 582, 612), FRASE_SITO % '2 {guardiano}')],
    '1005': [('par', (50, 428, 582, 612), FRASE_SITO % '2 siti')],
    '1006': [('or', 376)],
    '1007': [('or', 380)],
    '1009': [('tappa', (488, 418, 546, 472)), ('par', (50, 410, 582, 604), 'E puoi scambiare un {artefatto}|del tuo archivio con uno|della fila.')],
    '1010': [('or', 424)],
    '1013': [('or', 354), ('or_chiaro', 584), ('esilia',)],
    '1014': [('tappa', (440, 368, 534, 442)), ('tappa', (340, 446, 432, 522)), ('par', (44, 308, 588, 512), 'E se in questo turno scopri un|nuovo sito, puoi {esilia}|invece dell\'effetto {idolo}.'), ('or_chiaro', 584), ('esilia',)],
    '1015': [('or', 358), ('or_chiaro', 584), ('esilia',)],
    '1016': [('or', 358), ('or_chiaro', 584), ('esilia',)],
    '1017': [('or', 430)],
    '1019': [('par', (70, 316, 562, 512), 'Gioca questo effetto quando|compri un {oggetto} per|metterlo direttamente in mano.'),
             ('spec', 624, (176, 638, 590, 712), 'Questa carta torna in mano|all\'inizio di ogni round.')],
    '1020': [('par', (56, 424, 576, 596), 'E puoi esiliare l\'{oggetto}|più a sinistra della fila|e rimpiazzarlo.')],
    '1021': [('or', 430)],
    '1024': [('spec', 618, (60, 636, 572, 715), 'Se viene esiliata, guadagni {paura} e {bussola}.')],
    # Spedizione Scomparsa: Meccanica e Giornalista
    '2004': [('or', 432), ('tappa', (412, 546, 496, 620)), ('tappa', (318, 480, 384, 556)), ('par', (60, 470, 572, 628), 'Se hai 3 {assistente} puoi|esiliare questa carta|per {rotella}.')],
    '2006': [('par', (40, 432, 592, 552), 'E puoi pagare {aereo} per scrivere|un articolo di approfondimento.')],
    '2008': [('par', (40, 446, 592, 616), 'E puoi spostare in fondo il primo|assistente di una pila della|plancia rifornimento.')],
}

def titolo_capo(img, nome):
    box = (112, 58, 452, 106)
    rgb = rc.cancella(img.convert('RGB'), box, soglia=70)
    img = rgb.convert('RGBA')
    d = ImageDraw.Draw(img)
    dim = 34
    f = ImageFont.truetype(rc.F_TITOLO, dim)
    while f.getlength(nome) > box[2] - box[0] - 14 and dim > 16:
        dim -= 1
        f = ImageFont.truetype(rc.F_TITOLO, dim)
    d.text(((box[0] + box[2]) / 2, (box[1] + box[3]) / 2 + 1), nome, font=f, fill=rc.INCHIOSTRO, anchor='mm')
    return img

def sorgente(c):
    b = os.path.basename(c['img']).lower()
    return [x for x in os.listdir(SRC) if x.replace("'", '').replace(' ', '_').lower() == b][0]

def ricomponi(id_, c):
    img = Image.open(os.path.join(SRC, sorgente(c))).convert('RGBA').resize((632, 882), Image.LANCZOS)
    img = titolo_capo(img, c['nome'])
    for op in LAVORI.get(id_, []):
        if op[0] == 'or':
            img = oppure(img, op[1])
        elif op[0] == 'or_chiaro':
            img = oppure(img, op[1], True)
        elif op[0] == 'par':
            img = paragrafo(img, op[1], op[2])
        elif op[0] == 'tappa':
            img = tappa(img, op[1])
        elif op[0] == 'esilia':
            img = esilia_per(img)
        elif op[0] == 'spec':
            img = speciale(img, op[1], op[2], op[3])
    return img

def main():
    dati = json.load(open(os.path.join(QUI, '..', 'data', 'carte.json')))
    capi = sorted((k, c) for k, c in dati['carte'].items() if c.get('capo'))
    imgs = []
    for k, c in capi:
        img = ricomponi(k, c)
        from arrotonda import arrotonda
        arrotonda(img.convert('RGB').resize((520, round(520 * 882 / 632)), Image.LANCZOS)).save(
            os.path.join(OUT, os.path.basename(c['img'])), 'WEBP', quality=88)
        imgs.append(img)
    if len(sys.argv) > 3 or os.environ.get('ANTEPRIMA'):
        W = 6
        S = Image.new('RGB', (316 * W, 441 * ((len(imgs) + W - 1) // W)))
        for i, im in enumerate(imgs):
            S.paste(im.convert('RGB').resize((316, 441)), ((i % W) * 316, (i // W) * 441))
        S.save(os.environ.get('ANTEPRIMA', '/tmp/capi_it.jpg'), quality=85)
    print('carte dei capi ricomposte:', len(imgs))

if __name__ == '__main__':
    main()
