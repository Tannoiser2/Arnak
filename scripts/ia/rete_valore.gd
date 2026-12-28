## Valutazione appresa: stima il punteggio FINALE di un giocatore a partire dalla posizione.
## È una piccola rete neurale addestrata su migliaia di partite (tools/addestra_ia.py).
class_name ReteValore
extends RefCounted

static var _pesi: Dictionary = {}
static var _w1: Array = []            # una riga di pesi per ogni caratteristica (ingresso -> nascosti)
static var _b1 := PackedFloat32Array()
static var _w2 := PackedFloat32Array()
static var _b2 := 0.0
static var _nh := 0
static var _caricata := false

## Una rete per ogni tempio: data/ia_valore.json (Uccello) e data/ia_valore_<tempio>.json.
static var _reti: Dictionary = {}
static var _lato := ""

static func carica(file: String = "res://data/ia_valore.json") -> bool:
	if _caricata:
		return _nh > 0
	_caricata = true
	if not FileAccess.file_exists(file):
		return false
	imposta(JSON.parse_string(FileAccess.get_file_as_string(file)))
	_lato = "uccello"
	_reti["uccello"] = [_w1, _b1, _w2, _b2, _nh]
	return true

## Passa alla rete del tempio in gioco (si chiama a ogni decisione, costa pochissimo).
static func usa_lato(lato: String) -> void:
	if _lato == "" or lato == _lato or not carica():
		return
	if not _reti.has(lato):
		var f := "res://data/ia_valore_%s.json" % lato
		if not FileAccess.file_exists(f):
			# gli altri templi usano la rete generale (quella dell'Uccello è allenata apposta per il suo percorso)
			f = "res://data/ia_valore_altri.json"
		if FileAccess.file_exists(f):
			imposta(JSON.parse_string(FileAccess.get_file_as_string(f)))
			_reti[lato] = [_w1, _b1, _w2, _b2, _nh]
		else:
			_reti[lato] = _reti["uccello"]
	var r: Array = _reti[lato]
	_w1 = r[0]
	_b1 = r[1]
	_w2 = r[2]
	_b2 = r[3]
	_nh = r[4]
	_lato = lato

static func imposta(d: Dictionary) -> void:
	_caricata = true
	_w1 = []
	for r in d["w1"]:
		_w1.append(PackedFloat32Array(r))
	_b1 = PackedFloat32Array(d["b1"])
	_w2 = PackedFloat32Array(d["w2"])
	_b2 = float(d["b2"])
	_nh = _b1.size()

static func pronta() -> bool:
	carica()
	return _nh > 0

static func stima(x: PackedFloat32Array) -> float:
	var h := _b1.duplicate()
	var nh := _nh
	for i in min(x.size(), _w1.size()):
		var v := x[i]
		if v == 0.0:
			continue
		var r: PackedFloat32Array = _w1[i]
		for j in nh:
			h[j] += v * r[j]
	var y := _b2
	for j in nh:
		var a := h[j]
		if a > 0.0:
			y += a * _w2[j]
	return y * 100.0

## Posizione di ogni carta, sito e assistente fra gli ingressi "specifici".
static var _pos: Dictionary = {}
static var _n_spec := 0
static func _indicizza() -> void:
	var ids := []
	var carte := Dati.tutte_le_carte()
	for id in carte:
		if carte[id]["tipo"] in ["oggetto", "artefatto"] and carte[id].get("espansione", "base") in ["base", "capi", "promo"]:
			ids.append(str(id))   # la rete è stata addestrata senza le carte delle espansioni successive
	ids.sort()
	var k := 0
	for id in ids:
		_pos["c" + id] = k      # posseduta (mazzo, mano, gioco)
		_pos["m" + id] = k + 1  # in mano adesso
		k += 2
	for id in ["c1", "c2", "c3", "c4", "c5"]:
		_pos["s" + id] = k
		k += 1
	for l in ["siti1", "siti2"]:
		for t in Dati.lista(l):
			if not t.get("esp", "base") in ["base", "capi", "promo"]:
				continue   # la rete è stata addestrata senza i pezzi delle espansioni successive
			_pos["s" + t["id"]] = k
			k += 1
	for t in Dati.lista("assistenti"):
		if not t.get("esp", "base") in ["base", "capi", "promo"]:
			continue   # come per siti e carte: solo i pezzi con cui la rete è stata addestrata
		_pos["a" + t["id"]] = k
		_pos["p" + t["id"]] = k + 1
		k += 2
	_n_spec = k

const FORZA := {"stivale": 0, "auto": 1, "barca": 2, "aereo": 3}

## Caratteristiche della posizione dal punto di vista del giocatore gi.
static func tratti(m: Motore, gi: int) -> PackedFloat32Array:
	var s: Dictionary = m.s
	var g: Dictionary = s["giocatori"][gi]
	var x := PackedFloat32Array()
	var rd: int = s["round"]
	for r in range(1, 6):
		x.append(1.0 if rd == r else 0.0)
	var mio: bool = int(s["turno"]) == gi
	var passato: bool = g["passato"]
	x.append(1.0 if mio else 0.0)
	x.append(1.0 if mio and s["azione_fatta"] else 0.0)
	x.append(1.0 if passato else 0.0)
	x.append(1.0 if int(s["n"]) == 3 else 0.0)
	x.append(1.0 if int(s["n"]) >= 4 else 0.0)
	var attivi := 0
	for i in s["n"]:
		if i != gi and not s["giocatori"][i]["passato"]:
			attivi += 1
	x.append(attivi / 3.0)
	# punti già acquisiti
	var p := m.punteggio(g)
	x.append(p["ricerca"] / 20.0)
	x.append(p["templi"] / 10.0)
	x.append(p["idoli"] / 15.0)
	x.append(p["guardiani"] / 15.0)
	x.append(p["carte"] / 10.0)
	x.append(p["paura"] / 4.0)
	# risorse, con saturazione
	var ris: Dictionary = g["risorse"]
	for r in Motore.RISORSE:
		var q: float = float(ris[r])
		x.append(min(q, 2.0) / 2.0)
		x.append(q / 5.0)
	var fr: float = float(ris["freccia"])
	var tv: float = float(ris["tavoletta"])
	var gm: float = float(ris["gioiello"])
	x.append(min(tv, fr) / 2.0)
	x.append(min(fr + gm, 4.0) / 3.0)
	# ricerca
	var tab: Array = Dati.tabellone(s["lato"])["ricerca"]
	var rl: int = m.riga_esploratori(g)
	var rq: int = int(g["quaderno"]["r"])
	x.append(rl / 4.0)
	x.append(rq / 4.0)
	x.append(max(0, rl - rq) / 4.0)
	x.append(1.0 if rl > tab.size() else 0.0)
	for seg in ["lente", "quaderno"]:
		var ok := 0.0
		var manca := 3.0
		var rr: int = int(g[seg]["r"])
		if rr > tab.size():
			manca = 0.0
		else:
			for c in m.destinazioni_ricerca(g, seg):
				var costo: Dictionary = m.costo_ricerca(g, seg, c)
				var mm := 0.0
				for k in costo:
					mm += max(0.0, float(costo[k]) - float(ris.get(k, 0)))
				manca = min(manca, mm)
			if manca == 0.0:
				ok = 1.0
		x.append(ok)
		x.append(manca / 3.0)
	# assistenti
	var ap := 0.0
	var asd := 0.0
	var op := 0.0
	var od := 0.0
	for a in g["assistenti"]:
		if a["oro"]:
			od += 1.0
			if not a["stanco"]: op += 1.0
		else:
			asd += 1.0
			if not a["stanco"]: ap += 1.0
	x.append_array([asd, od, ap, op])
	# guardiani, idoli, spazi
	var doni := 0.0
	for gg in g["guardiani"]:
		if not gg["usato"]: doni += 1.0
	x.append(doni / 2.0)
	x.append(g["idoli"].size() / 3.0)
	x.append(g["slot"].count(null) / 4.0)
	x.append(min(g["idoli"].size(), g["slot"].count(null)) / 2.0)
	# archeologi e mano
	var liberi: float = 0.0 if passato else float(m.archeologi_liberi(g))
	x.append(liberi / 2.0)
	var mano := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # paure, iniziali, oggetti, costo ogg., artefatti, costo art.
	var via := [0.0, 0.0, 0.0, 0.0]
	if not passato:
		for u in g["mano"]:
			var c := Dati.carta(u)
			match c.get("tipo", ""):
				"paura": mano[0] += 1.0
				"iniziale": mano[1] += 1.0
				"oggetto":
					mano[2] += 1.0
					mano[3] += float(c.get("costo", 0)) / 3.0
				"artefatto":
					mano[4] += 1.0
					mano[5] += float(c.get("costo", 0)) / 3.0
			for v in c.get("viaggio", []):
				if FORZA.has(v): via[FORZA[v]] += 1.0
	for v in mano: x.append(v / 2.0)
	for v in via: x.append(v / 2.0)
	x.append(min(liberi, g["mano"].size()) / 2.0)
	# mazzo completo (mazzo + mano + gioco)
	var maz := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for zona in ["mazzo", "mano", "gioco"]:
		for u in g[zona]:
			var c := Dati.carta(u)
			match c.get("tipo", ""):
				"paura": maz[0] += 1.0
				"iniziale": maz[1] += 1.0
				"oggetto":
					maz[2] += 1.0
					maz[3] += float(c.get("costo", 0)) / 3.0
				"artefatto":
					maz[4] += 1.0
					maz[5] += float(c.get("costo", 0)) / 3.0
	for v in maz: x.append(v / 4.0)
	x.append(g["mazzo"].size() / 6.0)
	x.append(int(g.get("fondo", 0)) / 3.0)
	# tabellone: occasioni e minacce
	var min_batt := 0.0
	var min_no := 0.0
	var preda := 0.0
	var campi := 0.0
	var aperti := 0.0
	var chiusi1 := 0.0
	var chiusi2 := 0.0
	var masch: bool = g["flag"].get("maschera", false)
	for sid in s["siti"]:
		var si: Dictionary = s["siti"][sid]
		if not si["scoperto"]:
			if si["livello"] == 1: chiusi1 += 1.0
			else: chiusi2 += 1.0
			continue
		var qui: bool = si["spazi"].has(gi)
		if si["guardiano"] != "":
			if qui:
				if not passato and m.ha_risorse(g, m.costo_guardiano(si["guardiano"])):
					min_batt += 1.0
				elif not masch:
					min_no += 1.0
			else:
				preda += 1.0
		if m.spazio_libero(sid) >= 0:
			if si["livello"] == 0: campi += 1.0
			else: aperti += 1.0
	x.append_array([min_batt, min_no, preda / 3.0, campi / 5.0, aperti / 4.0, chiusi1 / 8.0, chiusi2 / 4.0])
	x.append(1.0 if float(ris["bussola"]) >= 3.0 and chiusi1 > 0 and liberi > 0 else 0.0)
	x.append(1.0 if float(ris["bussola"]) >= 6.0 and chiusi2 > 0 and liberi > 0 else 0.0)
	# capi spedizione
	for c in ["capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico"]:
		x.append(1.0 if g["capo"] == c else 0.0)
	# ingressi specifici: ogni carta, sito libero e assistente ha il suo
	if _n_spec == 0:
		_indicizza()
	var b: int = x.size()
	x.resize(b + _n_spec)
	for zona in ["mazzo", "gioco", "mano"]:
		for u in g[zona]:
			var id: String = u.get_slice("#", 0)
			var k: int = _pos.get("c" + id, -1)
			if k >= 0:
				x[b + k] = 1.0
				if zona == "mano" and not passato:
					x[b + k + 1] = 1.0
	if not passato:
		for sid in s["siti"]:
			var si: Dictionary = s["siti"][sid]
			if si["scoperto"] and m.spazio_libero(sid) >= 0:
				var k: int = _pos.get("s" + str(si["tessera"]), -1)
				if k >= 0:
					x[b + k] = 1.0
	for a in g["assistenti"]:
		var k: int = _pos.get("a" + str(a["id"]), -1)
		if k >= 0:
			x[b + k] = 2.0 if a["oro"] else 1.0
			if not a["stanco"]:
				x[b + k + 1] = 2.0 if a["oro"] else 1.0
	# quale tempio si sta cercando: i percorsi hanno costi, premi e punti diversi
	for l in ["uccello", "serpente", "scimmia", "lucertola"]:
		x.append(1.0 if s["lato"] == l else 0.0)
	return x
