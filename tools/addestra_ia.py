# Addestra la rete di valutazione dell'IA (data/ia_valore.json) con partite fra IA.
# Ciclo: genera partite con la rete corrente -> addestra a prevedere il punteggio finale -> misura.
# Uso: python3 addestra_ia.py <giri> <partite per giro>   (usa il banco veloce in /home/claude/allena)
import json, os, subprocess, sys, time, glob
import numpy as np
from sklearn.neural_network import MLPRegressor
GIRA = '/home/claude/allena/gira'; D = '/home/claude/allena/dati'
os.makedirs(D, exist_ok=True)
NH = int(os.environ.get('NH', 32))

def banco(args):
    return subprocess.Popen(['./banco', '--headless', '--'] + [str(x) for x in args], cwd=GIRA, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
def esito(ps, chiave):
    r = []
    for p in ps:
        o = p.communicate()[0]
        r += [l for l in o.splitlines() if l.startswith(chiave) or 'SCRIPT ERROR' in l][:3]
    return r

def leggi(files):
    X = []
    for f in files:
        a = np.fromfile(f, np.float32); X.append(a.reshape(-1, NC + 1))
    return np.concatenate(X)

def addestra(files, out):
    # le ultime righe di ogni file (partite intere) servono da verifica
    tr, va = [], []
    for f in files:
        a = leggi([f]); k = int(len(a) * .93); tr.append(a[:k]); va.append(a[k:]); del a
    tr, va = np.concatenate(tr), np.concatenate(va)
    net = MLPRegressor(hidden_layer_sizes=(NH,), activation='relu', alpha=2e-3, batch_size=1024, learning_rate_init=2e-3, max_iter=14, random_state=1)
    net.fit(tr[:, :-1], tr[:, -1] / 100)
    e = net.predict(va[:, :-1]) * 100 - va[:, -1]
    json.dump({'w1': np.round(net.coefs_[0], 4).tolist(), 'b1': np.round(net.intercepts_[0], 4).tolist(),
               'w2': np.round(net.coefs_[1][:, 0], 4).tolist(), 'b2': float(net.intercepts_[1][0])}, open(out, 'w'))
    return len(tr), float(np.sqrt((e ** 2).mean())), float(va[:, -1].std())

if __name__ == '__main__':
    NC = int(os.environ.get('NC', 80))
    giri, np_ = int(sys.argv[1]), int(sys.argv[2])
    i0 = len(glob.glob(D + '/pesi_*.json'))
    for i in range(i0, i0 + giri):
        t = time.time(); pesi = D + '/pesi_%d.json' % (i - 1) if i > 0 else '-'
        ps = [banco(['dati', np_ // 2, 1000 * i + 17 * j + 1, D + '/g%d_%d.bin' % (i, j), 0.06, pesi]) for j in (0, 1)]
        print(i, esito(ps, 'FATTO'), flush=True)
        files = [f for g in range(max(int(os.environ.get('DA', 0)), i - 3), i + 1) for f in sorted(glob.glob(D + '/g%d_*.bin' % g))]
        n, rmse, sd = addestra(files, D + '/pesi_%d.json' % i)
        ps = [banco(['sfida', '{"livello":2,"profondita":1,"peso_avv":0.0}', '{"livello":2,"profondita":1,"usa_rete":false}', 30, 5000 + 999 * j, D + '/pesi_%d.json' % i]) for j in (0, 1)]
        print(i, 'righe %d rmse %.2f (dev %.2f)' % (n, rmse, sd), 'contro pesi a mano:', esito(ps, 'RISULTATO'), '%.0fs' % (time.time() - t), flush=True)
