# Addestra la rete di valutazione dell'IA (data/ia_valore.json) con partite fra IA.
# Ciclo: genera partite con la rete migliore -> riaddestra -> scontro diretto -> si tiene solo se vince.
# Rete = piccola rete neurale sui primi 80 tratti + correzione lineare prudente per carta/sito/assistente.
# Uso: python3 addestra_ia.py <giri> <partite per giro>   (banco veloce in /home/claude/allena)
import json, os, subprocess, sys, time, glob, warnings
import numpy as np
from sklearn.neural_network import MLPRegressor
warnings.filterwarnings('ignore')
A = '/home/claude/allena'; D = A + '/dati'; NC = 355; NB = 80

def banco(args):
    return subprocess.Popen(['./banco', '--headless', '--'] + [str(x) for x in args], cwd=A + '/gira', stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

def esiti(ps, chiave):
    return [l for p in ps for l in p.communicate()[0].splitlines() if l.startswith(chiave) or 'SCRIPT ERROR' in l]

def scontro(a, b, n, seme):
    c = lambda f: json.dumps({'livello': 2, 'profondita': 1, 'peso_avv': 0.0, 'pesi': f})
    r = esiti([banco(['sfida', c(a), c(b), n // 2, seme + 50000 * j]) for j in (0, 1)], 'RISULTATO')
    v = sum(float(x.split()[1].split('/')[0]) for x in r)
    pa = np.mean([float(x.split()[3]) for x in r]); pb = np.mean([float(x.split()[4]) for x in r])
    return v / n, pa, pb

def addestra(gen, out, nh=40, lam=20000., seme=0):
    files = [f for g in gen for f in sorted(glob.glob('%s/g%d_*.bin' % (D, g)))]
    # i giri 3-5 hanno solo gli 80 tratti di base: servono per la varietà delle partite
    col = lambda f: NB if int(os.path.basename(f)[1:].split('_')[0]) < 6 else NC
    tutti = [np.memmap(f, np.float32, 'r').reshape(-1, col(f) + 1) for f in files]
    X = np.concatenate([m[:, :NB] for m in tutti]); y = np.concatenate([m[:, -1] for m in tutti]) / 100
    mm = [m for m in tutti if m.shape[1] == NC + 1]
    net = MLPRegressor(hidden_layer_sizes=(nh,), alpha=3e-4, batch_size=2048, learning_rate_init=2e-3, max_iter=20, random_state=seme).fit(X, y)
    n = NC - NB; C = np.zeros((n, n)); v = np.zeros(n); mu = np.zeros(n); tot = 0; sr = 0.
    for m in mm:
        for i in range(0, len(m), 100000):
            S = np.array(m[i:i + 100000, NB:NC], np.float32); r = m[i:i + 100000, NC] / 100 - net.predict(np.array(m[i:i + 100000, :NB]))
            C += (S.T @ S).astype(np.float64); v += S.T @ r; mu += S.sum(0); tot += len(S); sr += r.sum()
    mu /= tot; C -= tot * np.outer(mu, mu); v -= mu * sr
    w = np.linalg.solve(C + lam * np.eye(n), v)
    W1 = np.zeros((NC, nh + 1)); W1[:NB, :nh] = net.coefs_[0]; W1[NB:, nh] = w
    json.dump({'w1': np.round(W1, 4).tolist(), 'b1': np.round(np.append(net.intercepts_[0], 5.), 4).tolist(),
               'w2': np.round(np.append(net.coefs_[1][:, 0], 1.), 4).tolist(), 'b2': float(net.intercepts_[1][0] - 5. - mu @ w)}, open(out, 'w'))
    return tot

if __name__ == '__main__':
    giri, np_ = int(sys.argv[1]), int(sys.argv[2])
    best = D + '/best.json'
    i = max([6] + [int(os.path.basename(f)[1:].split('_')[0]) for f in glob.glob(D + '/g*_*.bin')]) + 1
    for i in range(i, i + giri):
        t = time.time()
        r = esiti([banco(['dati', np_ // 2, 1000 * i + 17 * j + 1, D + '/g%d_%d.bin' % (i, j), 0.07, best]) for j in (0, 1)], 'FATTO')
        gen = sorted({int(os.path.basename(f)[1:].split('_')[0]) for f in glob.glob(D + '/g*_*.bin')})
        
        out = D + '/n%d.json' % i
        n = addestra(gen, out, seme=i)
        q, pa, pb = scontro(out, best, 120, 9000 + 13 * i)
        ok = q >= 0.54
        print('giro %d media %s | dati %s righe %d | nuova contro migliore %.0f%% punti %.1f-%.1f %s %.0fs' % (i, [x.split()[2] for x in r], gen, n, q * 100, pa, pb, 'TENUTA' if ok else '', time.time() - t), flush=True)
        if ok:
            json.dump(json.load(open(out)), open(best, 'w'))
