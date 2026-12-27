# Taratura dei pesi della IA per discesa a coordinate: ogni variazione deve battere
# i pesi correnti in partite IA contro IA (posti alternati, semi diversi).
import json, subprocess, random, os, sys, time
QUI = os.path.dirname(os.path.abspath(__file__))
RADICE = os.path.join(QUI, '..')
DIR = os.path.join(QUI, 'taratura')
GODOT = '/home/claude/tools/godot'
PARTITE = int(sys.argv[1]) if len(sys.argv) > 1 else 24
ORE = float(sys.argv[2]) if len(sys.argv) > 2 else 1.5

BASE = {"moneta": 0.75, "bussola": 0.85, "tavoletta": 1.15, "freccia": 1.6, "gioiello": 2.6,
        "lente": 3.0, "quaderno": 2.0, "tempio": 4.0, "squilibrio": 0.5,
        "oggetto": 0.9, "oggetto_costo": 0.25, "artefatto": 1.0, "artefatto_costo": 0.3,
        "paura": 0.4, "mano": 0.35, "assistente": 2.8, "assistente_oro": 3.6, "pronto": 0.4,
        "dono": 0.8, "idolo_casse": 0.6, "archeologo": 1.2, "minaccia": 1.2, "avversario": 0.15, "scoperta": 2.5, "preda": 0.5, "slancio": 0.0, "coppia": 1.0, "tetto_tavolette": 4.0}

def sfida(pa, pb, n, seme):
    fa, fb = os.path.join(DIR, 'a_%d.json' % seme), os.path.join(DIR, 'b_%d.json' % seme)
    json.dump(pa, open(fa, 'w')); json.dump(pb, open(fb, 'w'))
    met = n // 2
    procs = [subprocess.Popen([GODOT, '--headless', '--path', RADICE, '-s', 'test/sfida_ia.gd', '--', fa, fb, str(met), str(seme + i * 100003)],
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) for i in range(2)]
    va = vb = sa = sb = 0.0
    for p in procs:
        out = p.communicate()[0]
        for riga in out.splitlines():
            if riga.startswith('RISULTATO'):
                x = riga.split()
                va += float(x[1]); vb += float(x[2]); sa += float(x[3]) / 2; sb += float(x[4]) / 2
    return va, vb, sa, sb

def main():
    os.makedirs(DIR, exist_ok=True)
    f_best = os.path.join(DIR, 'migliori.json')
    best = json.load(open(f_best)) if os.path.exists(f_best) else dict(BASE)
    log = open(os.path.join(DIR, 'registro.txt'), 'a')
    fine = time.time() + ORE * 3600
    seme = random.randint(1, 10 ** 6)
    while time.time() < fine:
        chiave = random.choice(list(best.keys()) + ['lente', 'quaderno', 'coppia', 'freccia', 'gioiello', 'oggetto', 'artefatto', 'slancio', 'tetto_tavolette'])
        if best[chiave] == 0:
            best[chiave] = 0.3
        fattore = random.choice([0.6, 0.75, 1.35, 1.7])
        cand = dict(best); cand[chiave] = round(best[chiave] * fattore, 3)
        seme += 1
        va, vb, sa, sb = sfida(cand, best, PARTITE, seme)
        ok = va >= PARTITE * 0.6 or (va >= PARTITE * 0.5 and sa > sb + 2.0)
        riga = '%s %s %.3f->%.3f: %.1f-%.1f punti %.1f/%.1f %s' % (time.strftime('%H:%M'), chiave, best[chiave], cand[chiave], va, vb, sa, sb, 'ACCETTATO' if ok else '')
        print(riga, flush=True); log.write(riga + '\n'); log.flush()
        if ok:
            best = cand
            json.dump(best, open(f_best, 'w'), indent=1)

if __name__ == '__main__':
    main()
