# Angoli stondati (trasparenti) per carte e tessere assistente.
# Uso: python3 arrotonda.py [file o cartelle...]   senza argomenti: tutte le carte e gli assistenti
import os, sys, glob
from PIL import Image, ImageDraw

QUI = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(QUI, '..', 'assets')

def arrotonda(img, frac=0.055):
    img = img.convert('RGBA')
    w, h = img.size
    r = max(2, round(w * frac))
    s = 4  # maschera sovracampionata per un bordo morbido
    m = Image.new('L', (w * s, h * s), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, w * s - 1, h * s - 1), r * s, fill=255)
    m = m.resize((w, h), Image.LANCZOS)
    a = img.getchannel('A')
    from PIL import ImageChops
    img.putalpha(ImageChops.multiply(a, m))
    return img

def file_predefiniti():
    f = glob.glob(os.path.join(A, 'carte', '*.webp'))
    for d in glob.glob(os.path.join(A, 'tessere', 'Assistants*')):
        f += glob.glob(os.path.join(d, '*.webp'))
    f += glob.glob(os.path.join(A, 'tessere', 'Misc_Tokens', 'rusty*.webp'))
    return f

if __name__ == '__main__':
    files = []
    for x in sys.argv[1:] or []:
        files += glob.glob(os.path.join(x, '*.webp')) if os.path.isdir(x) else [x]
    files = files or file_predefiniti()
    for f in files:
        frac = 0.07 if 'Assistants' in f or 'rusty' in f else 0.055
        arrotonda(Image.open(f), frac).save(f, 'WEBP', quality=88)
    print('arrotondate:', len(files))
