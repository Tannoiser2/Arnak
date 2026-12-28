## Intelligenza artificiale per i posti non occupati da umani.
## Per ogni richiesta valuta le opzioni simulandole su una copia dello stato:
## applica l'opzione, completa le sotto-decisioni in modo goloso e valuta lo stato
## raggiunto alla fine della propria sequenza (quando torna il menu o tocca ad altri).
## Livelli: 1 = facile (pesi a mano e un po' di casualità), 2 = normale (rete di valutazione),
## 3 = esperto (rete + simulazione dei turni seguenti, miei e degli avversari).
class_name IA
extends RefCounted

# Valore delle risorse (da guide strategiche: gioielli e frecce sono i più scarsi,
# le tavolette servono per ricerca e artefatti, le bussole per scoperte e artefatti).
const VALORE := {"moneta": 0.75, "bussola": 0.85, "tavoletta": 1.15, "freccia": 1.6, "gioiello": 2.6}

## Pesi della valutazione (tarati con partite IA contro IA, vedi tools/tara_ia.gd).
var P := {
	"moneta": 0.75, "bussola": 1.95, "tavoletta": 1.15, "freccia": 2.16, "gioiello": 2.6, "lente": 3.0,
	"quaderno": 2.04, "tempio": 4.0, "squilibrio": 0.85, "oggetto": 0.405, "oggetto_costo": 0.25, "artefatto": 0.75,
	"artefatto_costo": 0.3, "paura": 0.729, "mano": 0.35, "assistente": 1.26, "assistente_oro": 3.6, "pronto": 0.4,
	"dono": 0.8, "idolo_casse": 0.81, "archeologo": 1.62, "minaccia": 0.72, "avversario": 0.203, "scoperta": 1.875,
	"preda": 0.5, "slancio": 0.225, "coppia": 1.0, "tetto_tavolette": 3.0, "q_riga": 4.0, "q_distacco": 1.5, "q_modo": 1.0,
}
var livello := 2
var rng := RandomNumberGenerator.new()
var usa_rete := true          # falso: solo la valutazione a pesi (livello facile)
var peso_avv := 0.5           # quanto conta danneggiare l'avversario più forte
var profondita := 2           # quante azioni gratuite di fila si provano dopo l'azione principale
var eps := 0.0                # esplorazione casuale (solo per generare partite d'addestramento)

func _init(liv: int = 2) -> void:
	livello = liv
	profondita = min(liv, 2)
	rng.randomize()
	usa_rete = liv >= 2 and ReteValore.pronta()

# --- sguardo in avanti (livello 3)
var candidate := 3            # mosse migliori da approfondire
var margine := 2.5            # mosse più lontane di così dalla migliore non si approfondiscono
var mondi := 6                # futuri diversi simulati per ogni mossa
var orizzonte := 6            # turni (di tutti i giocatori) giocati in ogni futuro
var ms_max := 3000            # tempo massimo per decisione
var _m: Motore
var _l: Array = []
var _stat: Array = []         # [somma, quanti, id, valore immediato]
var _mondo := 0
var _k := 0
var _base: Motore
var _usati := 0
var _interna: IA

## Prepara la decisione; poi si chiama pensa(ms) finché restituisce vero e si legge scelta().
func inizia(m: Motore) -> void:
	_m = m
	_l = classifica_opzioni(m)
	_stat = []
	_mondo = 0
	_k = 0
	_usati = 0
	_corrente = null
	if livello < 3 or not usa_rete or _l.size() < 2 or m.richiesta()["gestore"] != "menu":
		return
	for x in _l.slice(0, candidate):
		if x[0] > _l[0][0] - margine:
			_stat.append([0.0, 0, x[1], x[0]])
	if _stat.size() < 2:
		_stat = []
		return
	if _interna == null:
		_interna = IA.new(2)
		_interna.profondita = 1
		_interna.peso_avv = 0.0
		_interna.rng.seed = rng.randi()

## Simula futuri per al massimo ms millisecondi; vero quando la decisione è pronta.
## Un futuro può restare a metà e riprendere alla chiamata dopo, così il gioco non si blocca.
func pensa(ms: int) -> bool:
	var t0 := Time.get_ticks_usec()
	while _stat.size() > 1 and _mondo < mondi and _usati < ms_max * 1000:
		var t1 := Time.get_ticks_usec()
		if _corrente == null:
			if _k == 0:
				_base = _m.clona()
				_base.nascondi(int(_m.richiesta()["giocatore"]), rng.randi())
			_apri_futuro(_base, _stat[_k][2])
		if _avanza_futuro():
			var x: Array = _stat[_k]
			x[0] += _valuta(_corrente, _f_gi)
			x[1] += 1
			_corrente = null
			_k += 1
			if _k >= _stat.size():
				_k = 0
				_mondo += 1
				# a metà strada restano solo le due mosse più promettenti
				if _mondo == mondi / 2 and _stat.size() > 2:
					_stat.sort_custom(func(p, q): return _media(p) > _media(q))
					_stat = _stat.slice(0, 2)
		var ora := Time.get_ticks_usec()
		_usati += ora - t1
		if ora - t0 >= ms * 1000:
			break
	if _stat.size() < 2 or _mondo >= mondi or _usati >= ms_max * 1000:
		_corrente = null
		return true
	return false

## Media dei futuri, con la valutazione immediata che pesa come un futuro.
func _media(x: Array) -> float:
	return (x[0] + x[3]) / (x[1] + 1.0)

func scelta() -> String:
	if _stat.is_empty():
		return _l[0][1]
	var best: Array = _stat[0]
	for x in _stat:
		if _media(x) > _media(best):
			best = x
	return best[2]

## Futuro: la mossa e poi i turni seguenti, miei e degli avversari.
var _corrente: Motore
var _f_gi := 0
var _f_turni := 0
var _f_turno := 0
var _f_round := 0
var _f_passi := 0

func _apri_futuro(base: Motore, id: String) -> void:
	_f_gi = base.richiesta()["giocatore"]
	_corrente = base.clona()
	_corrente.applica(id)
	_f_turni = 0
	_f_turno = _corrente.s["turno"]
	_f_round = _corrente.s["round"]
	_f_passi = 0

## Una decisione in più; vero quando si è arrivati all'orizzonte.
func _avanza_futuro() -> bool:
	var c := _corrente
	if c.s["finita"] or _f_passi >= 80:
		return true
	if c.richiesta()["gestore"] == "menu" and not c.s["azione_fatta"] \
			and (int(c.s["turno"]) != _f_turno or int(c.s["round"]) != _f_round):
		_f_turno = c.s["turno"]
		_f_round = c.s["round"]
		_f_turni += 1
		if _f_turni >= orizzonte and _f_turno == _f_gi:
			return true
	c.applica(_interna.scegli(c))
	_f_passi += 1
	return c.s["finita"]

## Restituisce l'id dell'opzione scelta per la richiesta corrente del motore.
func scegli(m: Motore) -> String:
	if livello >= 3 and eps <= 0.0:
		inizia(m)
		while not pensa(100000):
			pass
		return scelta()
	var l := classifica_opzioni(m)
	if eps > 0.0 and l.size() > 1 and rng.randf() < eps:
		return l[rng.randi() % min(4, l.size())][1]
	return l[0][1]

## Tutte le opzioni con la loro valutazione immediata, dalla migliore: [[valore, id], ...]
func classifica_opzioni(m: Motore) -> Array:
	if usa_rete:
		ReteValore.usa_lato(m.s["lato"])
	var r := m.richiesta()
	var opz: Array = r["opzioni"]
	if opz.size() == 1:
		return [[0.0, str(opz[0]["id"])]]
	var gi: int = r["giocatore"]
	var base := m.clona()
	base.nascondi(gi, rng.randi())
	var l := []
	var visti := {}
	for o in opz:
		var id := str(o["id"])
		if id == "annulla":
			continue
		# carte uguali: basta valutarne una
		var chiave: String = id.get_slice("#", 0)
		if visti.has(chiave):
			continue
		visti[chiave] = true
		var v := _valuta_opzione(base, gi, id, profondita)
		if livello == 1:
			v += rng.randf_range(-2.0, 2.0)
		if id in ["fine", "no"]:
			v += 0.05
		l.append([v, id])
	if l.is_empty():
		return [[0.0, str(opz[0]["id"])]]
	l.sort_custom(func(x, y): return x[0] > y[0])
	return l

func _valuta(m: Motore, gi: int) -> float:
	if not usa_rete:
		return _valuta_pesi(m, gi)
	var mio: float
	var alt := -INF
	if m.s["finita"]:
		mio = float(m.punteggio(m.s["giocatori"][gi])["totale"])
	else:
		mio = ReteValore.stima(ReteValore.tratti(m, gi)) + valore_capo(m, gi)
	if peso_avv <= 0.0:
		return mio
	if m.s.get("solo", false):
		return mio
	for i in m.s["n"]:
		if i != gi:
			if m.s["finita"]:
				alt = max(alt, float(m.punteggio(m.s["giocatori"][i])["totale"]))
			else:
				alt = max(alt, ReteValore.stima(ReteValore.tratti(m, i)) + valore_capo(m, i))
	return mio - peso_avv * alt

func _clona(m: Motore) -> Motore:
	return m.clona()

func _valuta_opzione(m: Motore, gi: int, id: String, prof: int) -> float:
	var c := _clona(m)
	var turno_iniziale: int = c.s["turno"]
	var round_iniziale: int = c.s["round"]
	c.applica(id)
	# completa la sequenza di decisioni dello stesso giocatore in modo goloso semplice
	var passi := 0
	while not c.s["finita"] and passi < 30:
		var r := c.richiesta()
		if r.is_empty() or int(r["giocatore"]) != gi:
			break
		if r["gestore"] == "menu":
			# di nuovo al menu: se l'azione principale è fatta, valuta anche il proseguire
			if prof > 1 and c.s["azione_fatta"]:
				var best := _valuta(c, gi)
				for o in r["opzioni"]:
					if o.get("gratis", false):
						best = max(best, _valuta_opzione(c, gi, str(o["id"]), prof - 1))
				return best
			break
		# pagamenti e scarti: regola fissa, senza simulare ogni carta (tanto poi si decide davvero)
		if usa_rete and r["gestore"] in ["pagamento", "brucia"]:
			c.applica(_euristica_immediata(c, gi, r))
		else:
			c.applica(_scelta_rapida(c, gi, r))
		passi += 1
	if c.s["round"] != round_iniziale and not c.s["finita"]:
		pass
	return _valuta(c, gi)

## Scelta veloce per le sotto-decisioni: valuta l'effetto immediato di ogni opzione.
func _scelta_rapida(m: Motore, gi: int, r: Dictionary) -> String:
	var opz: Array = r["opzioni"]
	if opz.size() == 1:
		return str(opz[0]["id"])
	var best := -INF
	var scelta := str(opz[0]["id"])
	for o in opz:
		var c := _clona(m)
		c.applica(str(o["id"]))
		# completa eventuali ulteriori sotto-scelte prendendo la prima opzione non negativa
		var k := 0
		while not c.s["finita"] and k < 10:
			var rr := c.richiesta()
			if rr.is_empty() or int(rr["giocatore"]) != gi or rr["gestore"] == "menu":
				break
			c.applica(_euristica_immediata(c, gi, rr))
			k += 1
		var v := _valuta(c, gi)
		if v > best:
			best = v
			scelta = str(o["id"])
	return scelta

## Euristica senza simulazione per decisioni annidate profonde.
func _euristica_immediata(m: Motore, gi: int, r: Dictionary) -> String:
	var opz: Array = r["opzioni"]
	match r["gestore"]:
		"esilio":
			# esilia le Paure per prime, poi le carte iniziali deboli
			for o in opz:
				if o.has("carta") and Dati.carta(o["carta"]).get("tipo", "") == "paura":
					return str(o["id"])
			for o in opz:
				if o.get("id") == "tessera":
					return "tessera"
			return "no"
		"brucia":
			var peggiore := str(opz[0]["id"])
			var pv := INF
			for o in opz:
				var v := _valore_carta(Dati.carta(o["carta"]), m)
				if v < pv:
					pv = v
					peggiore = str(o["id"])
			return peggiore
		"pagamento":
			# spendi la carta meno preziosa che serve; il pilota solo se necessario
			var best := str(opz[0]["id"])
			var bv := INF
			for o in opz:
				var v: float = 1.5 if o["id"] == "pilota" else _valore_carta(Dati.carta(o["carta"]), m)
				if v < bv:
					bv = v
					best = str(o["id"])
			return best
	for o in opz:
		if str(o["id"]) not in ["no", "annulla"]:
			return str(o["id"])
	return str(opz[0]["id"])

func _valore_carta(c: Dictionary, m: Motore) -> float:
	match c.get("tipo", ""):
		"paura": return -1.0
		"iniziale": return 0.6
		"oggetto": return 1.0 + float(c.get("costo", 0)) * 0.35
		"artefatto": return 1.2 + float(c.get("costo", 0)) * 0.4
	return 0.5

## Funzione di valutazione dello stato dal punto di vista del giocatore gi.
func _valuta_pesi(m: Motore, gi: int) -> float:
	var g: Dictionary = m.s["giocatori"][gi]
	var p := m.punteggio(g)
	var v: float = float(p["totale"])
	var round_rim: float = 5.0 - float(m.s["round"]) + (0.0 if m.s["finita"] else 1.0)
	var futuro: float = clamp(round_rim / 5.0, 0.0, 1.0)
	if m.s["finita"]:
		# vittoria relativa
		return v * 1.0 - _miglior_avversario(m, gi) * 0.6
	# risorse: valgono di più finché c'è tempo per spenderle; a fine partita poco
	for r in VALORE:
		var q: float = float(g["risorse"][r])
		var val: float = float(P[r]) * (0.15 + 0.85 * clamp((round_rim - 1.0) / 4.0, 0.0, 1.0) + 0.15)
		# rendimenti decrescenti sull'accumulo eccessivo
		var tetto: float = P["tetto_tavolette"] if r == "tavoletta" else 6.0
		v += val * min(q, tetto) + val * 0.4 * max(0.0, q - tetto)
	# (registri BGA) la ricerca si paga quasi sempre con tavolette + punte di freccia o gioielli:
	# conta le coppie spendibili, senza le quali le tavolette restano ferme
	var rr: Dictionary = g["risorse"]
	var coppie: float = min(float(rr["tavoletta"]), float(rr["freccia"])) + float(rr["gioiello"])
	v += P["coppia"] * min(coppie, 4.0) * clamp(round_rim / 3.0, 0.3, 1.0)
	# potenziale di ricerca: ogni riga in più apre punti futuri
	var righe_lente: int = m.riga_esploratori(g)
	var righe_quad: int = int(g["quaderno"]["r"])
	v += futuro * (righe_lente * P["lente"] + righe_quad * P["quaderno"])
	if int(g.get("lanterna", {"r": -1})["r"]) >= 0:
		v += futuro * int(g["lente"]["r"]) * P["lente"] * 0.8
	if int(g["lente"]["r"]) > m.Dati_righe(m):
		v += P["tempio"] * futuro
	# la ricerca rende sempre di più salendo: conta metà del passo successivo (punti convessi)
	var tab_r: Array = Dati.tabellone(m.s["lato"])["ricerca"]
	var vicino: float = clamp(round_rim / 2.0, 0.0, 1.0)
	if righe_lente < tab_r.size():
		v += P["slancio"] * vicino * float(tab_r[righe_lente]["lente_punti"])
	if righe_quad < tab_r.size():
		v += P["slancio"] * vicino * float(tab_r[righe_quad]["quaderno_punti"])
	if righe_lente > righe_quad + 2:
		v -= P["squilibrio"] * (righe_lente - righe_quad - 2)
	# qualità del mazzo: carte comprate hanno valore d'uso futuro
	var paure := 0
	var buone := 0.0
	for zona in ["mazzo", "mano", "gioco"]:
		for u in g[zona]:
			var c := Dati.carta(u)
			match c.get("tipo", ""):
				"paura": paure += 1
				"oggetto": buone += P["oggetto"] + float(c.get("costo", 0)) * P["oggetto_costo"]
				"artefatto": buone += P["artefatto"] + float(c.get("costo", 0)) * P["artefatto_costo"]
	# (guida BGA) il mazzo conta soprattutto nei round 1-2: il valore d'uso cala in fretta
	var fattore_mazzo: float = clamp((round_rim - 1.0) / 4.0, 0.0, 1.0)
	v += fattore_mazzo * buone
	# (guida BGA) le Paure non vanno esiliate in fretta: penalità moderata
	v -= fattore_mazzo * paure * P["paura"]
	# carte ancora in mano dopo aver agito valgono qualcosa nel turno (viaggio)
	v += g["mano"].size() * P["mano"] * (1.0 if not g["passato"] else 0.0)
	# assistenti e doni
	for a in g["assistenti"]:
		# (guida BGA) assistenti presto e potenziati appena possibile
		v += futuro * (P["assistente_oro"] if a["oro"] else P["assistente"]) + (P["pronto"] if not a["stanco"] else 0.0)
	for gg in g["guardiani"]:
		if not gg["usato"]:
			v += P["dono"]
	# idoli non ancora usati negli spazi: opzione flessibile
	v += g["idoli"].size() * P["idolo_casse"] * futuro
	# archeologi ancora da usare in questo round
	if not g["passato"]:
		v += m.archeologi_liberi(g) * P["archeologo"]
	# guardiani sui propri siti a fine round = paura
	for sid in m.siti_occupati_da(gi):
		var gid: String = m.s["siti"][sid]["guardiano"]
		if gid == "":
			continue
		# un guardiano che si può già sconfiggere è un'occasione, altrimenti una minaccia
		var costo: Dictionary = m.costo_guardiano(gid)
		var ok := true
		for k in costo:
			if g["risorse"].has(k) and int(g["risorse"][k]) < int(costo[k]):
				ok = false
		if ok and not g["passato"]:
			v += P["preda"]
		elif not g["flag"].get("maschera", false):
			v -= P["minaccia"]
	# siti scoperti da questo giocatore: idoli già presi e nuovi luoghi da scavare (guida BGA)
	for sid in m.s["siti"]:
		if int(m.s["siti"][sid].get("scopritore", -1)) == gi:
			v += P["scoperta"] * futuro
	v += valore_capo(m, gi)
	# confronto con gli avversari
	v -= _miglior_avversario(m, gi) * P["avversario"]
	return v

## Valore delle risorse dei capi che la rete non conosce (articoli, rotelle d'oro, spazi blu aperti).
func valore_capo(m: Motore, gi: int) -> float:
	var g: Dictionary = m.s["giocatori"][gi]
	if m.s["finita"]:
		return 0.0
	var round_rim: float = 6.0 - float(m.s["round"])
	var futuro: float = clamp(round_rim / 5.0, 0.0, 1.0)
	var v := 0.0
	# (partite BGA) il quaderno va portato avanti con la lente: dà assistenti, potenziamenti,
	# un artefatto gratis e molti punti; la rete da sola lo trascura
	var righe_t: float = float(Dati.tabellone(m.s["lato"])["ricerca"].size())
	var avanti: float = clamp(float(m.riga_esploratori(g)) / righe_t, 0.25, 1.0) if float(P.get("q_modo", 0.0)) > 0.0 else (0.4 + 0.6 * futuro)
	v += float(P.get("q_riga", 0.0)) * avanti * float(g["quaderno"]["r"])
	var distacco: float = float(m.riga_esploratori(g)) - float(g["quaderno"]["r"])
	if distacco > 3.0:
		v -= float(P.get("q_distacco", 0.0)) * (distacco - 3.0) * (0.3 + 0.7 * futuro)
	match g["capo"]:
		"giornalista":
			# un articolo è un'azione pronta da pubblicare; scriverne fa crescere Cronaca
			v += float(g["articoli"]) * (1.2 + 0.8 * futuro)
			v += float(g["scritti"]) * 0.3 * futuro
			v += float(2 - g["slot_chiusi"].size()) * 1.5 * futuro
		"meccanica":
			v += float(m.rotelle_oro(g)) * 2.0 * futuro
	return v

func _miglior_avversario(m: Motore, gi: int) -> float:
	var best := 0.0
	for i in m.s["n"]:
		if i != gi:
			best = max(best, float(m.punteggio(m.s["giocatori"][i])["totale"]))
	if m.s.get("solo", false):
		best = float(m.punteggio_rivale()["totale"])
	return best
