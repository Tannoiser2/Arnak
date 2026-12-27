// Telefono del giocatore: entra nella stanza (arnak/rooms/<CODICE>), mostra mano e risorse
// e invia le scelte alla TV, che tiene il motore di gioco.
import { creaRete, RADICE } from './rete.js';

const app = document.getElementById('app');
const q = new URLSearchParams(location.search);
let rete, codice = (q.get('s') || '').toUpperCase(), posto = -1, nome = localStorage.getItem('arnak_nome') || '';
let ultimo = null;
const RIS = ['moneta', 'bussola', 'tavoletta', 'freccia', 'gioiello'];

function el(tag, cls, testo) { const e = document.createElement(tag); if (cls) e.className = cls; if (testo != null) e.textContent = testo; return e; }

function schermataIngresso(msg) {
  app.innerHTML = '';
  const b = el('div', 'pergamena');
  b.append(el('h1', null, 'Le Rovine Perdute di Arnak'));
  const p = el('p', null, msg || 'Scrivi il tuo nome per unirti alla spedizione.');
  b.append(p);
  const c = el('input'); c.placeholder = 'Codice stanza'; c.value = codice;
  const n = el('input'); n.placeholder = 'Il tuo nome'; n.value = nome; n.style.marginTop = '8px';
  const ok = el('button', null, 'Entra'); ok.style.marginTop = '10px';
  ok.onclick = () => { codice = c.value.trim().toUpperCase(); nome = n.value.trim() || 'Esploratore'; localStorage.setItem('arnak_nome', nome); entra(); };
  b.append(c, n, ok);
  app.append(b);
}

async function entra() {
  try {
    if (!rete) { rete = creaRete(); await rete.init(); }
    const host = await rete.get(`${RADICE}/${codice}/host`);
    if (!host) { schermataIngresso('Stanza non trovata: controlla il codice sulla TV.'); return; }
    const seats = (await rete.get(`${RADICE}/${codice}/seats`)) || {};
    for (const [k, v] of Object.entries(seats)) if (v && v.uid === rete.uid) posto = Number(k);
    if (posto < 0) {
      for (let i = 0; i < 4 && posto < 0; i++) if (!seats[i]) posto = i;
      if (posto < 0) { schermataIngresso('La stanza è piena.'); return; }
      await rete.set(`${RADICE}/${codice}/seats/${posto}`, { uid: rete.uid, name: nome });
    }
    app.innerHTML = '';
    app.append(el('div', 'attesa', `Sei dentro, ${nome}! Attendi che la TV inizi la spedizione.`));
    rete.on(`${RADICE}/${codice}/game`, (j) => { if (j) { try { ultimo = JSON.parse(j); disegna(); } catch (e) { console.warn(e); } } });
  } catch (e) { schermataIngresso('Errore di collegamento: ' + (e.message || e)); }
}

function invia(id) {
  rete.push(`${RADICE}/${codice}/acts`, { s: posto, k: 'scelta', v: id });
  if (navigator.vibrate) navigator.vibrate(30);
}

function disegna() {
  const s = ultimo; if (!s) return;
  const io = (s.giocatori || []).findIndex((g) => g.posto === posto);
  if (io < 0) { app.innerHTML = ''; app.append(el('div', 'attesa', 'Partita in corso: non hai un posto in questa spedizione.')); return; }
  const g = s.giocatori[io];
  app.innerHTML = '';
  const t = el('div', 'pergamena');
  const testa = el('div', 'testa');
  testa.append(el('span', 'nome', g.nome), el('span', null, `Round ${s.round} · ${g.punti} punti`));
  t.append(testa);
  const ris = el('div', 'ris');
  for (const r of RIS) { const d = el('div'); const i = el('img'); i.src = `gettoni/${r}.webp`; d.append(i, el('span', null, g.ris[r])); ris.append(d); }
  t.append(ris);
  app.append(t);
  const r = s.richiesta;
  const mia = r && r.g === io && !s.finita;
  const opzCarta = {};
  if (mia) for (const o of r.opz) if (o.c) opzCarta[o.c] = o;
  if (s.finita) app.append(el('div', 'attesa', 'La spedizione è conclusa: guarda i punteggi sulla TV.'));
  else if (mia) {
    const d = el('div', 'pergamena domanda', r.menu ? 'Tocca a te! Tocca una carta o scegli un\'azione.' : r.testo);
    app.append(d);
  } else {
    const chi = r ? s.giocatori[r.g] : null;
    app.append(el('div', 'attesa', chi ? `Tocca a ${chi.nome}...` : ''));
  }
  // la mano (le carte sono i comandi)
  app.append(el('div', 'sezione', 'La tua mano'));
  const carte = el('div', 'carte');
  for (const c of g.mano) {
    const d = el('div', 'carta' + (opzCarta[c.u] ? ' attiva' : (mia ? ' spenta' : '')));
    const i = el('img'); i.src = c.img; i.alt = c.n; d.append(i);
    if (opzCarta[c.u]) d.onclick = () => invia(opzCarta[c.u].id);
    carte.append(d);
  }
  // carte proposte che non sono in mano (fila, carte pescate da scegliere)
  if (mia) {
    for (const o of r.opz) {
      if (!o.c || g.mano.some((c) => c.u === o.c)) continue;
      const d = el('div', 'carta attiva');
      const i = el('img'); i.src = o.img; d.append(i);
      d.onclick = () => invia(o.id);
      carte.append(d);
    }
  }
  app.append(carte);
  if (g.ass && g.ass.length) {
    const a = el('div', 'ass');
    for (const x of g.ass) { const i = el('img', x.stanco ? 'stanco' : ''); i.src = x.img; a.append(i); }
    app.append(a);
  }
  if (mia) {
    const p = el('div', 'pulsanti');
    for (const o of r.opz) {
      if (o.c) continue;
      const b = el('button', null, o.t || o.id);
      b.onclick = () => invia(o.id);
      p.append(b);
    }
    app.append(p);
  }
  app.append(el('div', 'diario', (s.log || []).slice(-2).join(' · ')));
}

if (codice) { if (nome) entra(); else schermataIngresso(); } else schermataIngresso();
