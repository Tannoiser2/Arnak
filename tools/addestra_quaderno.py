# Riaddestra la rete dell'Uccello aggiungendo le partite in cui il quaderno viene portato avanti (dati/Q*.bin).
# Uso: python3 quaderno.py <uscita.json> <ripetizioni dei dati Q> <semi>
import sys, json, glob, os, numpy as np, warnings
warnings.filterwarnings('ignore')
from sklearn.neural_network import MLPRegressor
D = '/home/claude/allena/dati/'; NB, NC = 80, 355
out, rip, semi = sys.argv[1], int(sys.argv[2]), [int(x) for x in sys.argv[3].split(',')]
base, spec, ys = [], [], []
for f in sorted(glob.glob(D + 'g*_*.bin')):
    n = int(os.path.basename(f)[1:].split('_')[0]); nc = NB if n < 6 else NC
    m = np.memmap(f, np.float32, 'r').reshape(-1, nc + 1)[::2]
    base.append(np.array(m[:, :NB])); ys.append(np.array(m[:, -1]))
    if nc == NC: spec.append((np.array(m[:, NB:NC]), len(base) - 1))
for f in sorted(glob.glob(D + 'Q*_*.bin')):
    m = np.fromfile(f, np.float32).reshape(-1, 360)
    for _ in range(rip):
        base.append(m[:, :NB]); ys.append(m[:, -1]); spec.append((m[:, NB:NC], len(base) - 1))
X = np.concatenate(base); y = np.concatenate(ys) / 100
print('righe', len(X), flush=True)
reti = []
for sd in semi:
    net = MLPRegressor(hidden_layer_sizes=(40,), alpha=3e-4, batch_size=2048, learning_rate_init=2e-3, max_iter=18, random_state=sd).fit(X, y)
    n = NC - NB; C = np.zeros((n, n)); v = np.zeros(n); mu = np.zeros(n); tot = 0; sr = 0.
    for S, i in spec:
        r = ys[i] / 100 - net.predict(base[i]); S = S.astype(np.float64)
        C += S.T @ S; v += S.T @ r; mu += S.sum(0); tot += len(S); sr += r.sum()
    mu /= tot; C -= tot * np.outer(mu, mu); v -= mu * sr
    w = np.linalg.solve(C + 20000 * np.eye(n), v)
    W1 = np.zeros((NC, 41)); W1[:NB, :40] = net.coefs_[0]; W1[NB:, 40] = w
    reti.append((W1, np.append(net.intercepts_[0], 5.), np.append(net.coefs_[1][:, 0], 1.), net.intercepts_[1][0] - 5. - mu @ w))
    print('seme', sd, 'fatto', flush=True)
k = len(reti)
json.dump({'w1': np.round(np.concatenate([r[0] for r in reti], 1), 4).tolist(), 'b1': np.round(np.concatenate([r[1] for r in reti]), 4).tolist(),
           'w2': np.round(np.concatenate([r[2] for r in reti]) / k, 5).tolist(), 'b2': float(sum(r[3] for r in reti) / k)}, open(out, 'w'))
print('salvata', out)
