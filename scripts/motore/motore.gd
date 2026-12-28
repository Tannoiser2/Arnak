## Motore di regole di Le Rovine Perdute di Arnak.
## Lo stato è un Dictionary serializzabile in JSON (per salvataggi, rete e IA).
## Il flusso è guidato da "richieste": quando serve una decisione il motore espone
## una richiesta con le opzioni possibili; il controllore (GUI, telefono, IA o rete)
## risponde con applica(id_opzione).
class_name Motore
extends RefCounted

const RISORSE := ["moneta", "bussola", "tavoletta", "freccia", "gioiello"]
const COLORI := ["rosso", "blu", "verde", "giallo"]
const INIZIALI := [{"moneta": 2}, {"moneta": 1, "bussola": 1}, {"moneta": 2, "bussola": 1}, {"moneta": 1, "bussola": 2}]
const VIAGGI := ["aereo", "auto", "barca", "stivale"]

var s: Dictionary = {}
signal cambiato
signal evento(testo: String)

# --------------------------------------------------------------------- casuale
func _rand() -> int:
	var x: int = s["rng"]
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= (x >> 17)
	x ^= (x << 5) & 0xFFFFFFFF
	x &= 0xFFFFFFFF
	if x == 0:
		x = 2463534242
	s["rng"] = x
	return x

func _randi(n: int) -> int:
	return _rand() % max(1, n)

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _randi(i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

# --------------------------------------------------------------------- preparazione
## opzioni: {giocatori:[{nome, ia, capo}], lato:"uccello", seme:int, espansioni:["capi","promo"]}
func nuova_partita(opzioni: Dictionary) -> void:
	Dati.carica()
	s = {}
	s["rng"] = int(opzioni.get("seme", Time.get_ticks_usec() & 0xFFFFFF)) | 1
	var gioc: Array = opzioni.get("giocatori", [{"nome": "Giocatore", "ia": false}])
	var n: int = gioc.size()
	var solo: bool = n == 1
	s["solo"] = solo
	s["n"] = n
	s["lato"] = opzioni.get("lato", "uccello")
	s["esp"] = opzioni.get("espansioni", ["capi", "promo", "rifornimento", "spedizione"]).duplicate()
	if s["lato"] in ["gufo", "ragno"] and not s["esp"].has("sentieri"):
		s["esp"].append("sentieri")
	s["round"] = 1
	s["primo"] = 0
	s["turno"] = 0
	s["azione_fatta"] = false
	s["coda"] = []
	s["richiesta"] = {}
	s["log"] = []
	s["finita"] = false
	s["uid"] = 0
	# registro per il LOG della partita (rigiocabile: opzioni, seme e scelte)
	s["opzioni_partita"] = opzioni.duplicate(true)
	s["opzioni_partita"]["seme"] = s["rng"]
	s["mosse"] = []
	var esp: Array = s["esp"]
	var ok_esp = func(e: String) -> bool: return e == "base" or esp.has(e)
	# --- mazzi
	var artef := []
	var ogg := []
	for id in Dati.tutte_le_carte():
		var c: Dictionary = Dati.carta(id)
		if not ok_esp.call(c.get("espansione", "base")):
			continue
		if c["tipo"] == "artefatto":
			artef.append(_nuova_istanza(id))
		elif c["tipo"] == "oggetto":
			ogg.append(_nuova_istanza(id))
	_mescola(artef)
	_mescola(ogg)
	s["pile"] = {"artefatti": artef, "oggetti": ogg, "paura": 19 if n > 0 else 19}
	s["esilio"] = {"oggetti": [], "artefatti": []}
	s["fila"] = {"artefatti": [], "oggetti": []}
	# --- tessere
	var f = func(lista: String) -> Array:
		var r := []
		for t in Dati.lista(lista):
			if ok_esp.call(t.get("esp", "base")):
				r.append(t["id"])
		return r
	var s1: Array = f.call("siti1"); _mescola(s1)
	var s2: Array = f.call("siti2"); _mescola(s2)
	var gu: Array = f.call("guardiani"); _mescola(gu)
	var idoli: Array = f.call("idoli")
	if Dati.tabellone(s["lato"]).has("passaggi"):
		# Gufo: niente idoli che danno tessere tempio
		idoli = idoli.filter(func(x): return not Dati.per_id("idoli", x)["effetto"].any(func(q): return q.get("speciale", "") == "tessera_tempio_2"))
	_mescola(idoli)
	s["pile"]["siti1"] = s1
	s["pile"]["siti2"] = s2
	s["pile"]["guardiani"] = gu
	# --- Albero: pile coperte di idoli (uno per giocatore) prima di distribuirli ai siti
	var tab0 := Dati.tabellone(s["lato"])
	var ng0: int = 2 if solo else n
	s["pile_idoli"] = {}
	s["camere"] = {}
	s["cateratte"] = {}
	for rr in tab0["ricerca"]:
		if rr.has("pila_idoli"):
			var pila := []
			for i in ng0:
				if idoli.size() > 0:
					pila.append(idoli.pop_back())
			s["pile_idoli"][str(int(rr["riga"]))] = pila
		if rr.has("camera"):
			s["camere"][str(int(rr["riga"]))] = rr["camera"].map(func(_x): return -1)
		for ci in rr["caselle"].size():
			if rr["caselle"][ci].get("cateratta", false):
				s["cateratte"]["%d_%d" % [int(rr["riga"]), ci]] = 0
	# --- Cascata: siti di livello I nascosti dietro la cascata, uno per giocatore
	s["sito_nascosto"] = []
	if tab0.has("sito_nascosto"):
		for i in ng0:
			if s1.size() > 0:
				s["sito_nascosto"].append(s1.pop_back())
	# --- siti sul tabellone
	var tab := Dati.tabellone(s["lato"])
	s["siti"] = {}
	var ngioc: int = 2 if solo else n
	var bloccati_campo := []
	if ngioc == 2:
		bloccati_campo = ["c1", "c2", "c3", "c4", "c5"]
	elif ngioc == 3:
		var cc := ["c1", "c2", "c3", "c4", "c5"]
		_mescola(cc)
		bloccati_campo = cc.slice(0, 3)
	for c in tab["campo"]:
		s["siti"][c["id"]] = {"livello": 0, "scoperto": true, "tessera": c["id"], "guardiano": "", "idoli": [],
			"spazi": [-1, -1], "bloccati": [false, bloccati_campo.has(c["id"])]}
	for c in tab["livello1"]:
		var id1: String = idoli.pop_back() if idoli.size() > 0 else ""
		var lid := [id1]
		if c.get("idolo_coperto", false) and idoli.size() > 0:
			lid.append(idoli.pop_back())
		s["siti"][c["id"]] = {"livello": 1, "scoperto": false, "tessera": "", "guardiano": "", "idoli": lid,
			"spazi": [-1], "bloccati": [false], "coperto": c.get("idolo_coperto", false)}
	for c in tab["livello2"]:
		var a: String = idoli.pop_back() if idoli.size() > 0 else ""
		var b: String = idoli.pop_back() if idoli.size() > 0 else ""
		s["siti"][c["id"]] = {"livello": 2, "scoperto": false, "tessera": "", "guardiano": "", "idoli": [a, b],
			"spazi": [-1], "bloccati": [false]}
	s["idoli_avanzati"] = idoli
	# --- assistenti: 3 pile (4 ciascuna nel base, 5 con i Capi)
	var ass: Array = f.call("assistenti"); _mescola(ass)
	var per_pila: int = 5 if esp.has("capi") else 4
	ass = ass.slice(0, per_pila * 3)   # tre pile: gli assistenti in più restano nella scatola
	s["soccorso"] = []
	if tab.has("soccorso"):
		# Serpente: un assistente per giocatore da soccorrere sul percorso; una pila è più bassa o più alta
		s["soccorso"] = ass.slice(0, ngioc)
		ass = ass.slice(ngioc)
		per_pila -= 1
	s["assistenti"] = [ass.slice(0, per_pila), ass.slice(per_pila, per_pila * 2), ass.slice(per_pila * 2)]
	# --- bonus ricerca
	var bon := []
	for b in Dati.lista("bonus"):
		if b["esp"] == "base" or esp.has(b["esp"]):
			bon.append(b["id"])
	_mescola(bon)
	s["bonus"] = {}
	for r in tab["ricerca"]:
		for ci in r["caselle"].size():
			if r["caselle"][ci].has("tessere"):
				# percorsi avanzati: più tessere a scelta, o una pila segreta con una tessera a giocatore
				var lista := []
				for t in r["caselle"][ci]["tessere"]:
					for k in ngioc if r["caselle"][ci].get("segrete", false) else 1:
						lista.append(bon.pop_back() if ngioc >= int(t["gioc"]) and bon.size() > 0 else "")
				if lista.size() > 0:
					s["bonus"]["%d_%d" % [r["riga"], ci]] = lista
				continue
			var q: String = r["caselle"][ci]["bonus"]
			if q == "2" or (q == "3" and ngioc >= 3) or (q == "4" and ngioc >= 4):
				if bon.size() > 0:
					s["bonus"]["%d_%d" % [r["riga"], ci]] = bon.pop_back()
	s["bonus_tempio"] = []
	for i in ngioc:
		if bon.size() > 0:
			s["bonus_tempio"].append(bon.pop_back())
	# --- Lucertola: un guardiano nascosto sbarra il percorso
	s["guardiano_ricerca"] = {}
	if tab.has("guardiano"):
		s["guardiano_ricerca"] = {"id": gu.pop_back(), "rivelato": false, "sconfitto": false}
	# --- Scimmia: un artefatto da 3 bussole custodito sul percorso
	s["artefatto_ricerca"] = ""
	if tab.has("artefatto"):
		for u in s["pile"]["artefatti"]:
			if int(Dati.carta(u).get("costo", 0)) == int(tab["artefatto"]["costo"]):
				s["artefatto_ricerca"] = u
				s["pile"]["artefatti"].erase(u)
				break
	# --- tessere tempio: pile con tante tessere quanti i giocatori
	s["tempio"] = {"pile": [], "arrivi": 0}
	for p in tab["tempio"]["pile"]:
		s["tempio"]["pile"].append(int(p["num"][clampi(ngioc - 2, 0, 2)]) if p.has("num") else ngioc)
	# --- Ragno: riserva delle tavolette oscure e altari
	s["oscure"] = []
	s["altari"] = []
	if tab.has("oscure"):
		for v in tab["oscure"]["valori"]:
			s["oscure"].append(ngioc)
		for a in tab["altari"]:
			s["altari"].append({"carta": "", "pile": _lista_zero(n)})
	# --- Gufo: tessere tempio lungo il percorso e passaggi segreti
	s["gufo"] = {}
	s["passaggi"] = []
	if tab.has("passaggi"):
		for r in tab["ricerca"]:
			for ci in r["caselle"].size():
				var gd: Dictionary = r["caselle"][ci].get("gufo", {})
				if not gd.is_empty() and ngioc >= int(gd["gioc"]):
					s["gufo"]["%d_%d" % [r["riga"], ci]] = int(gd["punti"])
		for pa in tab["passaggi"]:
			var premio := {}
			if ngioc >= int(pa.get("gioc", 2)):
				premio = pa["premio"].duplicate()
				if premio.has("idolo"):
					premio["idolo"] = idoli.pop_back() if s["idoli_avanzati"].size() > 0 else ""
			s["passaggi"].append({"da": -1, "premio": premio})
	# --- giocatori
	s["giocatori"] = []
	for i in n:
		var g: Dictionary = gioc[i]
		var colore: String = g.get("colore", COLORI[i % 4])
		var mazzo := []
		var capo: String = g.get("capo", "")
		if capo != "":
			for id in Dati.tutte_le_carte():
				if Dati.carta(id).get("capo", "") == capo:
					mazzo.append(_nuova_istanza(id))
		else:
			for id in Dati.mazzo_iniziale(colore):
				mazzo.append(_nuova_istanza(id))
		mazzo.append(_nuova_istanza("0000"))
		mazzo.append(_nuova_istanza("0000"))
		s["pile"]["paura"] -= 2
		_mescola(mazzo)
		var ris := {}
		for r in RISORSE:
			ris[r] = 0
		var ordine: int = 1 if solo else i
		for k in INIZIALI[ordine]:
			ris[k] = INIZIALI[ordine][k]
		s["giocatori"].append({
			"nome": g.get("nome", "Giocatore %d" % (i + 1)), "colore": colore, "ia": g.get("ia", false),
			"livello_ia": g.get("livello_ia", 2), "capo": g.get("capo", ""),
			"mazzo": mazzo, "mano": [], "gioco": [], "risorse": ris,
			"archeologi": _lista_null(_dati_capo(g.get("capo", "")).get("archeologi", 2)), "idoli": [],
			"slot": _lista_null(_dati_capo(g.get("capo", "")).get("slot_punti", [1, 2, 3, 4]).size()),
			"aquila": 0, "valigetta": {"bussola": 0, "tavoletta": 0}, "archivio": [], "archivio_rifatto": false,
			"spuntini": 0, "siti_spuntino": [], "rituali": 0, "specialista": false,
			"guardiani": [], "assistenti": [], "lente": {"r": 0, "c": -1}, "quaderno": {"r": 0, "c": -1},
			"tempio_pos": -1, "templi": [], "passato": false, "lanterna": {"r": -1, "c": 0}, "gufi": 0, "slot_gufo": [], "oscure": 0, "viaggio": [], "flag": {}, "tessere_paura": 0,
			"esiliate": 0, "articoli": 0, "scritti": 0, "speciali": 0, "giornali": [],
			"slot_chiusi": _dati_capo(g.get("capo", "")).get("slot_chiusi", []).map(func(x): return int(x)),
			"macchina": {"rot": 0, "oro": [null, null, null, null]}, "rotelle_round": {}, "rotelle_squadra": []})
	for g in s["giocatori"]:
		if g["capo"] == "baronessa":
			for u in g["mazzo"]:
				if Dati.carta(u).get("consegna", false):
					g["mazzo"].erase(u)
					g["mano"].append(u)
					break
		if g["capo"] == "giornalista":
			_prepara_giornalista(g, ngioc)
		if g["capo"] == "meccanica":
			_prepara_meccanica(g)
		if g["capo"] == "professore":
			for k in 3:
				if s["pile"]["artefatti"].size() > 0:
					g["archivio"].append(s["pile"]["artefatti"].pop_front())
		_pesca_round(g)
		_inizio_round(g)
	# --- fila delle carte
	_riempi_fila()
	if solo:
		_prepara_rivale(opzioni.get("difficolta_rivale", 2))
	_log("Inizia la partita. Round I.")
	_nuovo_turno(s["primo"])
	_esegui()

func _nuova_istanza(id: String) -> String:
	s["uid"] = int(s.get("uid", 0)) + 1
	return "%s#%d" % [id, s["uid"]]

# --------------------------------------------------------------------- utilità
func _log(t: String) -> void:
	s["log"].append(t)
	if s["log"].size() > 300:
		s["log"].pop_front()
	evento.emit(t)

## Copia per le simulazioni dell'IA: tutto lo stato tranne il diario.
func clona() -> Motore:
	var c := Motore.new()
	for k in s:
		var v = s[k]
		if k == "log" or k == "mosse" or k == "opzioni_partita":
			c.s[k] = []
		elif v is Dictionary or v is Array:
			c.s[k] = v.duplicate(true)
		else:
			c.s[k] = v
	c._ultimo_g = _ultimo_g
	return c

## Rimescola ciò che il giocatore gi non può conoscere (mazzi, pile, mano degli avversari),
## così l'IA non vede in anticipo pescate, siti, guardiani e carte altrui.
func nascondi(gi: int, seme: int) -> void:
	s["rng"] = (seme & 0xFFFFFFF) | 1
	# a metà di un effetto alcune carte in cima possono essere già state guardate: non si toccano
	var al_menu: bool = s.get("richiesta", {}).get("gestore", "") == "menu"
	for k in ["artefatti", "oggetti", "siti1", "siti2", "guardiani"] if al_menu else ["siti1", "siti2", "guardiani"]:
		_mescola(s["pile"][k])
	var gr: Dictionary = s.get("guardiano_ricerca", {})
	if not gr.is_empty() and not gr["rivelato"]:
		s["pile"]["guardiani"].append(gr["id"])
		_mescola(s["pile"]["guardiani"])
		gr["id"] = s["pile"]["guardiani"].pop_back()
	for i in s["n"]:
		var g: Dictionary = s["giocatori"][i]
		if not al_menu and i == gi:
			continue
		var fondo: int = min(int(g.get("fondo", 0)), g["mazzo"].size())
		var noti: Array = g["mazzo"].slice(g["mazzo"].size() - fondo)
		var ignoti: Array = g["mazzo"].slice(0, g["mazzo"].size() - fondo)
		if i != gi:
			var nm: int = g["mano"].size()
			ignoti.append_array(g["mano"])
			_mescola(ignoti)
			g["mano"] = ignoti.slice(0, nm)
			ignoti = ignoti.slice(nm)
		else:
			_mescola(ignoti)
		g["mazzo"] = ignoti + noti

func g_corrente() -> Dictionary:
	return s["giocatori"][s["turno"]]

func giocatore(i: int) -> Dictionary:
	return s["giocatori"][i]

func indice(g: Dictionary) -> int:
	for i in s["giocatori"].size():
		if is_same(s["giocatori"][i], g):
			return i
	return s["giocatori"].find(g)

func richiesta() -> Dictionary:
	return s.get("richiesta", {})

func nome_ris(r: String, q: int = 1) -> String:
	var nomi := {"moneta": ["moneta", "monete"], "bussola": ["bussola", "bussole"], "tavoletta": ["tavoletta", "tavolette"],
		"freccia": ["punta di freccia", "punte di freccia"], "gioiello": ["gioiello", "gioielli"]}
	return "%d %s" % [q, nomi[r][0] if q == 1 else nomi[r][1]]

func testo_ris(d: Dictionary) -> String:
	var p := []
	for r in RISORSE:
		if int(d.get(r, 0)) > 0:
			p.append(nome_ris(r, int(d[r])))
	return ", ".join(p) if p.size() > 0 else "niente"

func nome_carta(uid: String) -> String:
	return Dati.carta(uid).get("nome", uid)

func _pesca(g: Dictionary, n: int) -> int:
	var k := 0
	for i in n:
		if g["mazzo"].size() == 0:
			break
		g["mano"].append(g["mazzo"].pop_front())
		k += 1
	return k

func ha_risorse(g: Dictionary, costo: Dictionary) -> bool:
	for r in costo:
		if RISORSE.has(r) and int(g["risorse"].get(r, 0)) < int(costo[r]):
			return false
	return true

func _paga(g: Dictionary, costo: Dictionary) -> void:
	for r in costo:
		if RISORSE.has(r):
			g["risorse"][r] = int(g["risorse"][r]) - int(costo[r])
	_normalizza_oscure(g)

func _lista_zero(n: int) -> Array:
	var l := []
	for i in n:
		l.append(0)
	return l

## Le tavolette oscure fanno parte delle tavolette del giocatore: si spendono per ultime
## e, quando servono come tavolette normali, tornano nella riserva (da destra a sinistra).
func _normalizza_oscure(g: Dictionary) -> void:
	var extra: int = int(g.get("oscure", 0)) - int(g["risorse"]["tavoletta"])
	if extra > 0:
		g["oscure"] = int(g["risorse"]["tavoletta"])
		_rendi_oscure(extra)

func _rendi_oscure(n: int) -> void:
	for k in n:
		for i in range(s["oscure"].size() - 1, -1, -1):
			if int(s["oscure"][i]) < _capienza_oscure():
				s["oscure"][i] += 1
				break

func _capienza_oscure() -> int:
	return 2 if s["solo"] else int(s["n"])

func _prendi_oscura(g: Dictionary) -> void:
	for i in s["oscure"].size():
		if int(s["oscure"][i]) > 0:
			s["oscure"][i] -= 1
			g["oscure"] = int(g["oscure"]) + 1
			g["risorse"]["tavoletta"] += 1
			_log("%s prende una tavoletta oscura." % g["nome"])
			return
	g["risorse"]["tavoletta"] += 1
	_log("Le tavolette oscure sono finite: %s prende una tavoletta normale." % g["nome"])

## Penalità per ogni tavoletta oscura sugli altari: lo spazio vuoto più a destra della riserva,
## dopo aver rimesso a posto quelle non usate.
func penalita_oscure() -> int:
	var tab := Dati.tabellone(s["lato"])
	if not tab.has("oscure"):
		return 0
	var ris: Array = s["oscure"].duplicate()
	var da_rendere := 0
	for g in s["giocatori"]:
		da_rendere += int(g.get("oscure", 0))
	for k in da_rendere:
		for i in range(ris.size() - 1, -1, -1):
			if int(ris[i]) < _capienza_oscure():
				ris[i] += 1
				break
	for i in range(ris.size() - 1, -1, -1):
		if int(ris[i]) == 0:
			return int(tab["oscure"]["valori"][i])
	return 0

## Punti degli altari: chi ha più tavolette sotto un altare con artefatto prende i suoi punti (a pari merito tutti).
func punti_altari(gi: int) -> int:
	var tab := Dati.tabellone(s["lato"])
	var tot := 0
	for k in s.get("altari", []).size():
		var a: Dictionary = s["altari"][k]
		if a["carta"] == "":
			continue
		var mx := 0
		for v in a["pile"]:
			mx = maxi(mx, int(v))
		if s["solo"]:
			mx = maxi(mx, int(a.get("rivale", 0)))
		if mx > 0 and gi >= 0 and int(a["pile"][gi]) == mx:
			tot += int(tab["altari"][k]["punti"])
		elif mx > 0 and gi < 0 and int(a.get("rivale", 0)) == mx:
			tot += int(tab["altari"][k]["punti"])
	return tot

func oscure_usate(gi: int) -> int:
	var t := 0
	for a in s.get("altari", []):
		t += int(a["pile"][gi])
	return t

## Altari che il giocatore può invocare: ha una tavoletta oscura, un segnalino più in alto, meno di 3 tavolette lì.
func opzioni_altari(g: Dictionary) -> Array:
	var r := []
	var tab := Dati.tabellone(s["lato"])
	if not tab.has("altari") or int(g.get("oscure", 0)) <= 0:
		return r
	var gi := indice(g)
	var alto: int = maxi(int(g["lente"]["r"]), int(g["quaderno"]["r"]))
	for k in tab["altari"].size():
		var a: Dictionary = s["altari"][k]
		if alto <= int(tab["altari"][k]["riga"]) or int(a["pile"][gi]) >= 3:
			continue
		if a["carta"] == "" and s["fila"]["artefatti"].is_empty() and (g["capo"] != "professore" or g["archivio"].is_empty()):
			continue
		var testo: String = "Invoca l'altare da %d punti" % int(tab["altari"][k]["punti"])
		testo += (" (scegli un artefatto da mettere sull'altare)" if a["carta"] == "" else " (effetto di %s)" % Dati.carta(a["carta"])["nome"])
		r.append({"id": "altare:%d" % k, "testo": testo, "tipo": "altare", "altare": k})
	return r

func _azione_altare(gi: int, k: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var a: Dictionary = s["altari"][k]
	g["oscure"] -= 1
	g["risorse"]["tavoletta"] -= 1
	a["pile"][gi] += 1
	_log("%s invoca un altare e vi lascia una tavoletta oscura." % g["nome"])
	if a["carta"] != "":
		var uid: String = a["carta"]
		_chiedi(gi, "Vuoi usare l'effetto di %s, l'artefatto sull'altare?" % Dati.carta(uid)["nome"],
			[{"id": "si", "testo": "Sì, usa l'effetto", "carta": uid}, {"id": "no", "testo": "No"}], "effetto_artefatto", {"carta": uid})
		return
	var opz := []
	for uid in s["fila"]["artefatti"]:
		opz.append({"id": "art:" + uid, "testo": Dati.carta(uid)["nome"], "carta": uid})
	if g["capo"] == "professore":
		for uid in g["archivio"]:
			opz.append({"id": "arc:" + uid, "testo": "%s (dal tuo archivio)" % Dati.carta(uid)["nome"], "carta": uid})
	_chiedi(gi, "Scegli l'artefatto da mettere sull'altare", opz, "altare_carta", {"altare": k})

func _r_altare_carta(d: Dictionary, o: Dictionary) -> void:
	var gi := _ultimo_g
	var g: Dictionary = s["giocatori"][gi]
	var uid: String = o["carta"]
	if str(o["id"]).begins_with("arc:"):
		g["archivio"].erase(uid)
	else:
		_togli_dalla_fila(uid)
		_riempi_fila()
	s["altari"][int(d["altare"])]["carta"] = uid
	_log("%s mette %s sull'altare." % [g["nome"], Dati.carta(uid)["nome"]])
	_chiedi(gi, "Vuoi usare subito l'effetto di %s?" % Dati.carta(uid)["nome"],
		[{"id": "si", "testo": "Sì, usa l'effetto", "carta": uid}, {"id": "no", "testo": "No"}], "effetto_artefatto", {"carta": uid})

func _guadagna(g: Dictionary, d: Dictionary) -> void:
	for r in d:
		if RISORSE.has(r):
			g["risorse"][r] = int(g["risorse"][r]) + int(d[r])

func _sconta(costo: Dictionary, sconto: Dictionary) -> Dictionary:
	var c := costo.duplicate()
	for r in sconto:
		if c.has(r):
			c[r] = max(0, int(c[r]) - int(sconto[r]))
	return c

func _prendi_paura(g: Dictionary) -> void:
	if int(s["pile"]["paura"]) > 0:
		s["pile"]["paura"] -= 1
		g["gioco"].append(_nuova_istanza("0000"))
	else:
		g["tessere_paura"] += 1
	_log("%s prende una carta Paura." % g["nome"])

func archeologi_liberi(g: Dictionary) -> int:
	var k := 0
	for a in g["archeologi"]:
		if a == null:
			k += 1
	return k

func archeologi_piazzati(g: Dictionary) -> int:
	var k := 0
	for a in g["archeologi"]:
		if a != null and a != "specialista":
			k += 1
	return k

func _lista_null(n: int) -> Array:
	var a := []
	for i in n:
		a.append(null)
	return a

func _dati_capo(capo: String) -> Dictionary:
	if capo == "":
		return {}
	return Dati.tessere().get("capi", {}).get(capo, {})

## Pesca fino a 5 carte; il Mistico aggiunge una Paura alla mano (Sussurri dall'Aldilà).
func _pesca_round(g: Dictionary) -> void:
	_pesca(g, max(0, 5 + int(g.get("carta_extra", 0)) - g["mano"].size()))
	g["carta_extra"] = 0
	if g["capo"] == "mistico" and int(s["pile"]["paura"]) > 0:
		s["pile"]["paura"] -= 1
		g["mano"].append(_nuova_istanza("0000"))

## Effetti dei capi all'inizio di ogni round.
func _inizio_round(g: Dictionary) -> void:
	var r: int = s["round"]
	match g["capo"]:
		"falconiera":
			g["aquila"] = min(int(g["aquila"]) + 1, 5)
		"baronessa":
			if r >= 2:
				g["risorse"]["moneta"] += 1
		"professore":
			if r >= 2:
				g["valigetta"]["bussola" if r % 2 == 0 else "tavoletta"] += 1
		"esploratrice":
			g["spuntini"] = 0
		"meccanica":
			if r == 3 and not g["assistenti"].any(func(a): return a["id"] == "rusty"):
				g["assistenti"].append({"id": "rusty", "oro": false, "stanco": false})
				_log("%s riceve la scimmietta Rusty." % g["nome"])
			if g["rotelle_round"].has(str(r)):
				_spingi([{"speciale": "_nuova_rotella", "coppia": g["rotelle_round"][str(r)]}], {"g": indice(g)})
				g["rotelle_round"].erase(str(r))

func spuntini_disponibili(g: Dictionary) -> int:
	if g["capo"] != "esploratrice":
		return 0
	var tot: int = 3 if int(s["round"]) >= 3 else 2
	return tot - int(g["spuntini"])

## Costo del prossimo spuntino: i primi due sono gratis, il terzo costa una bussola.
func costo_spuntino(g: Dictionary) -> Dictionary:
	return {"bussola": 1} if int(g["spuntini"]) >= 2 else {}

func punti_slot(g: Dictionary) -> Array:
	return _dati_capo(g["capo"]).get("slot_punti", Dati.tessere()["slot_idolo"]["punti"])

func siti_occupati_da(pi: int) -> Array:
	var r := []
	for sid in s["siti"]:
		if s["siti"][sid]["spazi"].has(pi):
			r.append(sid)
	return r

func sito_occupato(sid: String) -> bool:
	for o in s["siti"][sid]["spazi"]:
		if o >= 0:
			return true
	return false

func spazio_libero(sid: String) -> int:
	var si: Dictionary = s["siti"][sid]
	for k in si["spazi"].size():
		if si["spazi"][k] < 0 and not si["bloccati"][k]:
			return k
	return -1

func costo_spazio(sid: String, k: int) -> Array:
	var tab := Dati.tabellone(s["lato"])
	var si: Dictionary = s["siti"][sid]
	if si["livello"] == 0:
		var dc := dati_sito(sid)
		return dc["spazi"][k] if dc.has("spazi") else tab["spazi_campo"][k]
	for lst in [tab["livello1"], tab["livello2"]]:
		for c in lst:
			if c["id"] == sid:
				return c["costo"]
	return []

func dati_sito(sid: String) -> Dictionary:
	var tab := Dati.tabellone(s["lato"])
	for lst in [tab["campo"], tab["livello1"], tab["livello2"]]:
		for c in lst:
			if c["id"] == sid:
				return c
	return {}

func effetto_sito(sid: String) -> Array:
	var si: Dictionary = s["siti"][sid]
	if si["livello"] == 0:
		return dati_sito(sid)["effetto"]
	if si["tessera"] == "":
		return []
	return Dati.per_id("siti1" if si["livello"] == 1 else "siti2", si["tessera"])["effetto"]

## Effetto di un sito per un giocatore: con l'Elmetto da Minatore le Paure delle tessere sito si ignorano.
func effetto_sito_per(g: Dictionary, sid: String) -> Array:
	var e := effetto_sito(sid)
	if g["flag"].get("niente_paura_siti", false) and int(s["siti"][sid]["livello"]) > 0:
		return e.filter(func(q): return not q.has("paura"))
	return e

func guardiani_tot(g: Dictionary) -> int:
	var pi := indice(g)
	var k: int = g["guardiani"].size()
	for sid in siti_occupati_da(pi):
		if s["siti"][sid]["guardiano"] != "":
			k += 1
	return k

func idoli_tot(g: Dictionary) -> int:
	var k: int = g["idoli"].size() + g.get("slot_gufo", []).size()
	for x in g["slot"]:
		if x != null:
			k += 1
	return k

func righe_lente(g: Dictionary) -> int:
	return int(g["lente"]["r"])

# --------------------------------------------------------------------- fila delle carte
func slot_artefatti() -> int:
	return int(s["round"])

func slot_oggetti() -> int:
	return 6 - int(s["round"])

func _riempi_fila() -> void:
	while s["fila"]["artefatti"].size() < slot_artefatti() and s["pile"]["artefatti"].size() > 0:
		s["fila"]["artefatti"].append(s["pile"]["artefatti"].pop_front())
	while s["fila"]["oggetti"].size() < slot_oggetti() and s["pile"]["oggetti"].size() > 0:
		s["fila"]["oggetti"].append(s["pile"]["oggetti"].pop_front())

func _togli_dalla_fila(uid: String) -> void:
	for t in ["artefatti", "oggetti"]:
		var i: int = s["fila"][t].find(uid)
		if i >= 0:
			s["fila"][t].remove_at(i)

# --------------------------------------------------------------------- turni e round
func _nuovo_turno(i: int) -> void:
	s["turno"] = i
	s["azione_fatta"] = false
	var g := g_corrente()
	g["viaggio"] = []
	g["flag"].erase("scoperto_nel_turno")
	g["flag"].erase("tracce")
	g["flag"].erase("ricognizione")
	g["flag"].erase("vista_interiore")

func _fine_turno() -> void:
	var g := g_corrente()
	g["viaggio"] = []
	_riempi_fila()
	if _tutti_passati():
		_fine_round()
		return
	var n: int = s["n"]
	var i: int = s["turno"]
	if s["solo"]:
		_turno_rivale()
		if s["finita"]:
			return
		if not g["passato"]:
			_nuovo_turno(0)
			return
		while not s["rivale"]["finito"]:
			_turno_rivale()
		_fine_round()
		return
	for k in range(1, n + 1):
		var j: int = (i + k) % n
		if not s["giocatori"][j]["passato"]:
			_nuovo_turno(j)
			return
	_fine_round()

func _tutti_passati() -> bool:
	for g in s["giocatori"]:
		if not g["passato"]:
			return false
	if s["solo"] and not s["rivale"]["finito"]:
		return false
	return true

func _fine_round() -> void:
	_log("Fine del round %d." % s["round"])
	for pi in s["n"]:
		var g: Dictionary = s["giocatori"][pi]
		if _guardiano_ric_attivo() and not g["flag"].get("maschera", false):
			for k in _segnalini_sul_guardiano(g):
				_prendi_paura(g)
		for k in g["archeologi"].size():
			var sid = g["archeologi"][k]
			if sid == "specialista":
				g["archeologi"][k] = null
			elif sid != null:
				var si: Dictionary = s["siti"][sid]
				if si["guardiano"] != "" and not g["flag"].get("maschera", false):
					_prendi_paura(g)
				var j: int = si["spazi"].find(pi)
				if j >= 0:
					si["spazi"][j] = -1
				g["archeologi"][k] = null
	if s["solo"]:
		for sid in s["siti"]:
			var si: Dictionary = s["siti"][sid]
			for j in si["spazi"].size():
				if si["spazi"][j] == 99:
					si["spazi"][j] = -1
	if s["round"] >= 5:
		_fine_partita()
		return
	for g in s["giocatori"]:
		# le carte rimaste in mano vanno nell'area di gioco
		g["gioco"].append_array(g["mano"])
		g["mano"] = []
		var consegna := ""
		for u in g["gioco"]:
			if Dati.carta(u).get("consegna", false):
				consegna = u
		if consegna == "" and g.has("consegna_esiliata"):
			consegna = g["consegna_esiliata"]
			g.erase("consegna_esiliata")
		if consegna != "":
			g["gioco"].erase(consegna)
			g["mano"].append(consegna)
		var area: Array = g["gioco"]
		g["fondo"] = 0
		_mescola(area)
		g["mazzo"].append_array(area)
		g["gioco"] = []
		for a in g["assistenti"]:
			a["stanco"] = false
		g["passato"] = false
		g["flag"] = {}
		g["siti_spuntino"] = []
		g["specialista"] = false
	# fila: esilia le due carte vicine al bastone della luna
	if s["fila"]["artefatti"].size() > 0:
		s["esilio"]["artefatti"].append(s["fila"]["artefatti"].pop_front())
	if s["fila"]["oggetti"].size() > 0:
		s["esilio"]["oggetti"].append(s["fila"]["oggetti"].pop_front())
	s["round"] += 1
	_riempi_fila()
	if not s["solo"]:
		s["primo"] = (int(s["primo"]) + 1) % int(s["n"])
	for g in s["giocatori"]:
		_pesca_round(g)
		_inizio_round(g)
	if s["solo"]:
		_rivale_nuovo_round()
	_log("Inizia il round %s." % ["I", "II", "III", "IV", "V"][s["round"] - 1])
	if s["solo"]:
		_turno_rivale()
	_nuovo_turno(s["primo"] if not s["solo"] else 0)

func _fine_partita() -> void:
	s["finita"] = true
	s["richiesta"] = {}
	s["coda"] = []
	s["punteggi"] = []
	for g in s["giocatori"]:
		s["punteggi"].append(punteggio(g))
	if s["solo"]:
		s["punteggio_rivale"] = punteggio_rivale()
	_log("Fine della partita!")

# --------------------------------------------------------------------- ciclo di esecuzione
## Esegue la coda degli effetti finché serve una decisione o la coda è vuota.
func _esegui() -> void:
	var guardia := 0
	while not s["finita"]:
		guardia += 1
		if guardia > 5000:
			push_error("Ciclo infinito nel motore")
			return
		if not s["richiesta"].is_empty():
			cambiato.emit()
			return
		if s["coda"].is_empty():
			if s.get("fine_turno_richiesta", false):
				s["fine_turno_richiesta"] = false
				_fine_turno()
				continue
			_menu()
			cambiato.emit()
			return
		var fr: Dictionary = s["coda"].back()
		if fr["i"] >= fr["passi"].size():
			s["coda"].pop_back()
			continue
		var passo: Dictionary = fr["passi"][fr["i"]]
		fr["i"] += 1
		var esito: String = _passo(passo, fr["ctx"])
		if esito == "interrompi":
			# abbandona il resto di questo frame (costo non pagabile)
			s["coda"].erase(fr)
	cambiato.emit()

func _spingi(passi: Array, ctx: Dictionary = {}) -> void:
	if passi.is_empty():
		return
	var c := ctx.duplicate()
	if not c.has("g"):
		c["g"] = s["turno"]
	s["coda"].append({"passi": passi.duplicate(true), "i": 0, "ctx": c})

func _chiedi(g: int, testo: String, opzioni: Array, gestore: String, dati: Dictionary = {}) -> void:
	if opzioni.is_empty():
		return
	s["richiesta"] = {"giocatore": g, "testo": testo, "opzioni": opzioni, "gestore": gestore, "dati": dati}

## Risponde alla richiesta corrente con l'id di un'opzione.
func applica(id_opz) -> bool:
	var r: Dictionary = s.get("richiesta", {})
	if r.is_empty():
		return false
	var scelta := {}
	for o in r["opzioni"]:
		if str(o["id"]) == str(id_opz):
			scelta = o
			break
	if scelta.is_empty():
		return false
	s["richiesta"] = {}
	_ultimo_g = int(r["giocatore"])
	if s.has("mosse"):
		s["mosse"].append([_ultimo_g, r["gestore"], str(id_opz)])
	call("_r_" + r["gestore"], r["dati"], scelta)
	_esegui()
	return true

func termina_turno_dopo() -> void:
	s["fine_turno_richiesta"] = true

# --------------------------------------------------------------------- viaggio
func _paga_icona(token: String, icona: String, tutto_aereo: bool) -> bool:
	if tutto_aereo or token == "aereo":
		return true
	if token == icona:
		return true
	if icona == "stivale" and (token == "auto" or token == "barca"):
		return true
	return false

## Abbina i gettoni viaggio alle icone del costo; restituisce le icone non coperte.
func _abbina(costo: Array, pool: Array, tutto_aereo: bool, consuma: bool = false) -> Array:
	var resto := []
	if costo.is_empty():
		return resto
	var p := pool.duplicate()
	var ordine := costo
	if costo.size() > 1:
		ordine = costo.duplicate()
		ordine.sort_custom(func(a, b): return VIAGGI.find(a) < VIAGGI.find(b))
	for ic in ordine:
		var scelto := -1
		# usa il gettone più debole che paga l'icona
		for forza in ["stivale", "auto", "barca", "aereo"]:
			var k := p.find(forza)
			if k >= 0 and _paga_icona(forza, ic, tutto_aereo):
				scelto = k
				break
		if scelto >= 0:
			p.remove_at(scelto)
		else:
			resto.append(ic)
	if consuma:
		pool.clear()
		pool.append_array(p)
	return resto

func _sconta_icone(costo: Array, sconto: Array) -> Array:
	var c := costo.duplicate()
	for sc in sconto:
		# lo sconto copre un'icona che potrebbe pagare
		var ordine := c.duplicate()
		var tolto := false
		for ic in ["aereo", "auto", "barca", "stivale"]:
			if c.has(ic) and _paga_icona(sc, ic, false):
				c.erase(ic)
				tolto = true
				break
		if not tolto:
			pass
	return c

func viaggio_disponibile(g: Dictionary) -> Array:
	var pool: Array = g["viaggio"].duplicate()
	for uid in g["mano"]:
		pool.append_array(Dati.carta(uid).get("viaggio", []))
	return pool

func costo_pilota(g: Dictionary) -> int:
	return 1 if g["flag"].get("aereo_moneta", false) else 2

func puo_pagare_viaggio(g: Dictionary, costo: Array, monete_extra: int = 0, pool = null) -> bool:
	if costo.is_empty():
		return true
	var tutto_aereo: bool = g["flag"].get("tutto_aereo", false)
	var resto := _abbina(costo, pool if pool != null else viaggio_disponibile(g), tutto_aereo)
	var aerei_pagabili: int = (int(g["risorse"]["moneta"]) - monete_extra) / costo_pilota(g)
	return resto.size() <= aerei_pagabili

## Avvia il pagamento interattivo; al termine spinge i passi "poi".
func _avvia_pagamento(gi: int, costo: Array, poi: Array, ctx: Dictionary, testo: String) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var resto := _abbina(costo, g["viaggio"], g["flag"].get("tutto_aereo", false), true)
	if resto.is_empty():
		_spingi(poi, ctx)
		return
	var opz := []
	var tutto_aereo: bool = g["flag"].get("tutto_aereo", false)
	for uid in g["mano"]:
		var v: Array = Dati.carta(uid).get("viaggio", [])
		var utile := false
		for t in v:
			for ic in resto:
				if _paga_icona(t, ic, tutto_aereo):
					utile = true
		if utile:
			opz.append({"id": "c:" + uid, "testo": "Spendi %s (%s)" % [nome_carta(uid), ", ".join(v)], "carta": uid, "tipo": "spendi"})
	if int(g["risorse"]["moneta"]) >= costo_pilota(g):
		opz.append({"id": "pilota", "testo": "Assumi un pilota: %d monet%s per un Aereo" % [costo_pilota(g), "a" if costo_pilota(g) == 1 else "e"], "tipo": "pilota"})
	_chiedi(gi, "%s – mancano: %s" % [testo, ", ".join(resto)], opz, "pagamento",
		{"costo": resto, "poi": poi, "ctx": ctx, "testo": testo})

func _r_pagamento(d: Dictionary, o: Dictionary) -> void:
	var gi: int = d["ctx"].get("g", s["turno"])
	var g: Dictionary = s["giocatori"][gi]
	if o["id"] == "pilota":
		g["risorse"]["moneta"] -= costo_pilota(g)
		g["viaggio"].append("aereo")
	else:
		var uid: String = o["carta"]
		g["mano"].erase(uid)
		g["gioco"].append(uid)
		g["viaggio"].append_array(Dati.carta(uid).get("viaggio", []))
	_avvia_pagamento(gi, d["costo"], d["poi"], d["ctx"], d["testo"])

# --------------------------------------------------------------------- menu del turno
func _menu() -> void:
	var gi: int = s["turno"]
	var g := g_corrente()
	var opz := []
	var principale_ok: bool = not s["azione_fatta"]
	# carte in mano
	for uid in g["mano"]:
		if puo_giocare_carta(g, uid, principale_ok):
			var c := Dati.carta(uid)
			opz.append({"id": "c:" + uid, "testo": "Gioca %s" % c["nome"], "tipo": "carta", "carta": uid,
				"gratis": _carta_gratis(c)})
	# assistenti
	for k in g["assistenti"].size():
		var a: Dictionary = g["assistenti"][k]
		if a["stanco"]:
			continue
		var da := Dati.per_id("assistenti", a["id"])
		if da.get("principale", false) and not principale_ok:
			continue
		if _effetto_usabile(g, da["oro" if a["oro"] else "argento"]):
			opz.append({"id": "a:%d" % k, "testo": "Usa assistente %s" % da["nome"], "tipo": "assistente", "indice": k,
				"gratis": not da.get("principale", false)})
	# idoli negli spazi
	if g["idoli"].size() > 0 and (slot_libero(g) or slot_gufo_liberi(g) > 0):
		opz.append({"id": "idolo", "testo": "Metti un idolo in uno spazio della plancia", "tipo": "idolo", "gratis": true})
	# doni dei guardiani
	for k in g["guardiani"].size():
		var gg: Dictionary = g["guardiani"][k]
		if not gg["usato"]:
			opz.append({"id": "d:%d" % k, "testo": "Usa il dono del guardiano", "tipo": "dono", "indice": k, "gratis": true})
	# capi spedizione
	if g["capo"] == "capitano" and principale_ok and not g["specialista"] and archeologi_liberi(g) > 0:
		opz.append({"id": "specialista", "testo": "Chiama uno specialista (lato argento di un assistente della plancia rifornimento)", "tipo": "capo"})
	if g["capo"] == "falconiera" and int(g["aquila"]) > 0:
		opz.append({"id": "aquila", "testo": "Richiama l'aquila (casella %d)" % g["aquila"], "tipo": "capo", "gratis": true})
	if g["capo"] == "giornalista":
		opz.append_array(opzioni_articoli(g))
		opz.append_array(opzioni_pubblica(g, principale_ok))
	if principale_ok:
		opz.append_array(opzioni_scava(g, []))
		opz.append_array(opzioni_scopri(g, [], {}))
		opz.append_array(opzioni_sconfiggi(g))
		opz.append_array(opzioni_compra(g, "qualsiasi", {}))
		opz.append_array(opzioni_ricerca(g, {}, "qualsiasi", false))
		opz.append_array(opzioni_altari(g))
		opz.append({"id": "passa", "testo": "Passa (non giochi più in questo round)", "tipo": "passa"})
	else:
		opz.append({"id": "fine", "testo": "Termina il turno", "tipo": "fine"})
	_chiedi(gi, "Tocca a %s" % g["nome"], opz, "menu")

func _carta_gratis(c: Dictionary) -> bool:
	if c.get("gratis", false):
		return true
	return false

func puo_giocare_carta(g: Dictionary, uid: String, principale_ok: bool) -> bool:
	var c := Dati.carta(uid)
	if c.is_empty() or c["tipo"] == "paura" or c.get("paura_celata", false) or c.get("consegna", false):
		return false
	var eff: Array = c["effetto"]
	if eff.is_empty():
		return false
	if c["tipo"] == "artefatto":
		if not principale_ok:
			return false
		if int(g["risorse"]["tavoletta"]) + int(g["valigetta"].get("tavoletta", 0)) < 1:
			return false
		return true
	if c.get("gratis", false):
		return _effetto_usabile(g, eff)
	if principale_ok:
		return true
	# senza azione principale: solo opzioni gratuite
	if eff.size() > 0 and eff[0].has("o"):
		for alt in eff[0]["o"]:
			if alt.size() > 0 and alt[0].get("gratis", false):
				return true
	return false

## Controllo approssimato che un effetto abbia senso ora (evita opzioni inutili nel menu).
func _effetto_usabile(g: Dictionary, eff: Array) -> bool:
	if eff.is_empty():
		return false
	var p: Dictionary = eff[0]
	if p.has("scambio"):
		return ha_risorse(g, p["scambio"]["paga"])
	if p.has("migliora"):
		return int(g["risorse"]["tavoletta"]) > 0 or int(g["risorse"]["freccia"]) > 0
	if p.has("compra_assistente"):
		return true
	if p.has("paga_viaggio_per"):
		return puo_pagare_viaggio(g, p["paga_viaggio_per"]["paga"])
	if p.has("brucia"):
		return g["mano"].size() > 1
	return true

func _r_menu(_d: Dictionary, o: Dictionary) -> void:
	var g := g_corrente()
	var gi: int = s["turno"]
	var id: String = o["id"]
	match o["tipo"]:
		"carta":
			_gioca_carta(gi, o["carta"])
		"assistente":
			_usa_assistente(gi, o["indice"])
		"idolo":
			_chiedi_slot_idolo(gi)
		"dono":
			_usa_dono(gi, o["indice"])
		"scava":
			s["azione_fatta"] = true
			_azione_scava(gi, o["sito"], o.get("sconto", []), {})
		"scopri":
			s["azione_fatta"] = true
			_azione_scopri(gi, o["sito"], o.get("sconto", []), o.get("sconto_scoperta", {}))
		"sconfiggi":
			s["azione_fatta"] = true
			_azione_sconfiggi(gi, o["sito"], false)
		"compra":
			s["azione_fatta"] = true
			_azione_compra(gi, o["carta"], o.get("sconto", {}), {})
		"ricerca":
			s["azione_fatta"] = true
			s["ultimo_seg"] = o["segnalino"]
			_azione_ricerca(gi, o["segnalino"], int(o["casella"]), {}, false, [], int(o.get("ponte", 0)))
		"altare":
			s["azione_fatta"] = true
			_azione_altare(gi, int(o["altare"]))
		"capo":
			if id == "specialista":
				s["azione_fatta"] = true
				g["specialista"] = true
				g["archeologi"][g["archeologi"].find(null)] = "specialista"
				_chiedi_assistente_rifornimento(gi, "argento", 1, [])
			elif id == "aquila":
				_chiedi_aquila(gi)
			elif id.begins_with("articolo:"):
				var ic: String = id.get_slice(":", 2)
				_avvia_pagamento(gi, [ic], [{"speciale": "_scrivi_articolo", "sito": id.get_slice(":", 1)}], {"g": gi}, "Scrivi l'articolo")
			elif id.begins_with("pubblica:"):
				_pubblica(gi, int(id.get_slice(":", 1)), int(id.get_slice(":", 2)), int(id.get_slice(":", 3)))
		"passa":
			s["azione_fatta"] = true
			g["passato"] = true
			_log("%s passa." % g["nome"])
			termina_turno_dopo()
		"fine":
			termina_turno_dopo()

# --------------------------------------------------------------------- opzioni delle azioni principali
func _puo_mandare(g: Dictionary) -> bool:
	if archeologi_liberi(g) > 0:
		return true
	return spuntini_disponibili(g) > 0 and ha_risorse(g, costo_spuntino(g))

func opzioni_scava(g: Dictionary, sconto: Array, livello: String = "qualsiasi", gratis: bool = false) -> Array:
	var r := []
	if not _puo_mandare(g):
		return r
	var pool := viaggio_disponibile(g)
	var gi_ := indice(g)
	var liberi_ := archeologi_liberi(g)
	for sid in s["siti"]:
		var si: Dictionary = s["siti"][sid]
		if not si["scoperto"]:
			continue
		if livello != "qualsiasi" and str(si["livello"]) != livello.replace("campo", "0"):
			continue
		var k := spazio_libero(sid)
		if k < 0 or g["siti_spuntino"].has(sid) or si["spazi"].has(gi_) and liberi_ == 0:
			continue
		var costo := [] if gratis else _sconta_icone(costo_spazio(sid, k), sconto)
		if puo_pagare_viaggio(g, costo, 0, pool):
			r.append({"id": "scava:" + sid, "testo": "Scava al sito %s" % nome_sito(sid), "tipo": "scava", "sito": sid,
				"sconto": sconto, "gratis_v": gratis})
	return r

func costo_scoperta(sid: String) -> Dictionary:
	var c := {}
	for k in Dati.tabellone(s["lato"])["scoperta"][str(s["siti"][sid]["livello"])]:
		c[k] = int(Dati.tabellone(s["lato"])["scoperta"][str(s["siti"][sid]["livello"])][k])
	for k in dati_sito(sid).get("scoperta_extra", {}):
		c[k] = int(c.get(k, 0)) + int(dati_sito(sid)["scoperta_extra"][k])
	return c

func opzioni_scopri(g: Dictionary, sconto: Array, sconto_scop: Dictionary) -> Array:
	var r := []
	if not _puo_mandare(g):
		return r
	var tab := Dati.tabellone(s["lato"])
	var pool := viaggio_disponibile(g)
	for sid in s["siti"]:
		var si: Dictionary = s["siti"][sid]
		if si["scoperto"] or si["livello"] == 0:
			continue
		var pila: String = "siti1" if si["livello"] == 1 else "siti2"
		if s["pile"][pila].is_empty():
			continue
		var costo_b: Dictionary = _sconta(costo_scoperta(sid), sconto_scop)
		var con_spuntino: Dictionary = costo_b.duplicate()
		if archeologi_liberi(g) == 0:
			# l'Esploratrice riusa l'archeologo con uno spuntino: il terzo costa una bussola
			for k in costo_spuntino(g):
				con_spuntino[k] = int(con_spuntino.get(k, 0)) + int(costo_spuntino(g)[k])
		if not ha_risorse(g, con_spuntino):
			continue
		var costo := _sconta_icone(costo_spazio(sid, 0), sconto)
		if puo_pagare_viaggio(g, costo, 0, pool):
			r.append({"id": "scopri:" + sid, "testo": "Scopri un nuovo sito (livello %s, %s)" % ["I" if si["livello"] == 1 else "II", testo_ris(costo_b)],
				"tipo": "scopri", "sito": sid, "sconto": sconto, "sconto_scoperta": sconto_scop})
	return r

func nome_sito(sid: String) -> String:
	if sid == "ric":
		return "sul percorso di ricerca"
	var si: Dictionary = s["siti"].get(sid, {})
	if si.is_empty():
		return sid
	if si["livello"] == 0:
		return "di campo " + sid.substr(1)
	return ("di livello I" if si["livello"] == 1 else "di livello II") + (" (" + sid.substr(2).to_upper() + ")")

func costo_guardiano(gid: String) -> Dictionary:
	return Dati.per_id("guardiani", gid)["costo"]

func puo_sconfiggere(g: Dictionary, gid: String) -> bool:
	var c := costo_guardiano(gid)
	if not ha_risorse(g, c):
		return false
	var mano_min: int = 1 if c.has("brucia") else 0
	if g["mano"].size() < mano_min:
		return false
	return puo_pagare_viaggio(g, c.get("viaggio", []))

func opzioni_sconfiggi(g: Dictionary) -> Array:
	var r := []
	for sid in siti_occupati_da(indice(g)):
		var gid: String = s["siti"][sid]["guardiano"]
		if gid != "" and puo_sconfiggere(g, gid):
			r.append({"id": "sconfiggi:" + sid, "testo": "Sconfiggi il guardiano al sito %s" % nome_sito(sid), "tipo": "sconfiggi", "sito": sid})
	if _guardiano_ric_attivo() and _segnalini_sul_guardiano(g) > 0 and puo_sconfiggere(g, s["guardiano_ricerca"]["id"]):
		r.append({"id": "sconfiggi:ric", "testo": "Sconfiggi il guardiano sul percorso di ricerca", "tipo": "sconfiggi", "sito": "ric"})
	return r

func _guardiano_ric_attivo() -> bool:
	var gr: Dictionary = s.get("guardiano_ricerca", {})
	return not gr.is_empty() and gr["rivelato"] and not gr["sconfitto"]

func _segnalini_sul_guardiano(g: Dictionary) -> int:
	var n := 0
	for seg in ["lente", "quaderno"]:
		if _sbarrato(int(g[seg]["r"])):
			n += 1
	return n

func guardiano_di(sid: String) -> String:
	return s["guardiano_ricerca"]["id"] if sid == "ric" else s["siti"][sid]["guardiano"]

func costo_carta(uid: String, sconto: Dictionary) -> Dictionary:
	var c := Dati.carta(uid)
	var ris: String = "moneta" if c["tipo"] == "oggetto" else "bussola"
	return _sconta({ris: int(c.get("costo", 0))}, sconto)

func opzioni_compra(g: Dictionary, tipo: String, sconto: Dictionary, cima: bool = false, gratis: bool = false) -> Array:
	var r := []
	var lista := []
	if tipo != "artefatto":
		lista.append_array(s["fila"]["oggetti"])
		if cima and tipo == "oggetto" and s["pile"]["oggetti"].size() > 0:
			lista.append(s["pile"]["oggetti"][0])
	if tipo != "oggetto":
		lista.append_array(s["fila"]["artefatti"])
		lista.append_array(g.get("archivio", []))
		if g["flag"].get("compra_esilio", false):
			lista.append_array(s["esilio"]["artefatti"])
		if cima and tipo == "artefatto" and s["pile"]["artefatti"].size() > 0:
			lista.append(s["pile"]["artefatti"][0])
	for uid in lista:
		var costo := {} if gratis else costo_carta(uid, sconto)
		var ok_c: bool = ha_risorse(g, _togli_valigetta(g, costo, "bussola"))
		if not ok_c and Dati.carta(uid).get("costo_misto", false):
			var cc: Dictionary = _togli_valigetta(g, costo, "bussola")
			ok_c = int(g["risorse"]["bussola"]) + int(g["risorse"]["moneta"]) >= int(cc.get("bussola", 0))
		if ok_c:
			r.append({"id": "compra:" + uid, "testo": "%s %s (%s)" % ["Prendi" if gratis else "Compra", nome_carta(uid), testo_ris(costo)],
				"tipo": "compra", "carta": uid, "sconto": sconto, "gratis_c": gratis})
	return r

func _casella(r: int, c: int) -> Dictionary:
	return Dati.tabellone(s["lato"])["ricerca"][r - 1]["caselle"][c]

## Riga raggiunta con il prossimo passo (alcune righe sono solo per il quaderno o solo per la lente).
func riga_dopo(g: Dictionary, seg: String) -> int:
	var tab := Dati.tabellone(s["lato"])
	var r: int = int(g[seg]["r"]) + 1
	while r <= tab["ricerca"].size() and tab["ricerca"][r - 1].get("solo", seg) != seg:
		r += 1
	return r

## Il guardiano della Lucertola non è ancora sconfitto e il segnalino è fermo davanti a lui.
func _sbarrato(r: int) -> bool:
	var gr: Dictionary = s.get("guardiano_ricerca", {})
	return not gr.is_empty() and not gr["sconfitto"] and r == int(Dati.tabellone(s["lato"])["guardiano"]["riga"])

## Passi possibili: [[casella, ponte], ...]; casella -1 = Tempio Perduto.
func passi_ricerca(g: Dictionary, seg: String) -> Array:
	var pos: Dictionary = g[seg]
	var r: int = pos["r"]
	var tab := Dati.tabellone(s["lato"])
	var righe: int = tab["ricerca"].size()
	if r >= righe + 1 or _sbarrato(r):
		return []
	if seg == "lente" and pos.has("pass") or seg == "lanterna" and r < 0:
		return []
	var nuova := riga_dopo(g, seg)
	if seg == "quaderno" and nuova > riga_esploratori(g) + (1 if g["capo"] == "giornalista" else 0) + _oltre_sito_nascosto(g):
		return []
	if nuova > righe:
		return [] if seg == "quaderno" or tab["tempio"].get("senza_arrivo", false) else [[-1, 0]]
	var caselle: Array = tab["ricerca"][nuova - 1]["caselle"]
	var su: Array = range(caselle.size()) if r == 0 else _casella(r, pos["c"])["su"]
	var dest := []
	for x in su:
		var c: int = int(x[0]) if x is Array else int(x)
		if caselle[c].get("solo", seg) != seg:
			continue
		for v in caselle[c]["costi"].size() if caselle[c].has("costi") else 1:
			if caselle[c].get("cateratta", false) and v != int(s.get("cateratte", {}).get("%d_%d" % [nuova, c], 0)):
				continue   # la tessera cascata copre l'altro costo
			if not (x is Array) or x[1].any(func(y): return int(y) == v):
				dest.append([c, v])
	return dest

## Cascata: con la lente sul sito nascosto il quaderno può salire nella riga accanto.
func _oltre_sito_nascosto(g: Dictionary) -> int:
	var r: int = int(g["lente"]["r"])
	if r <= 0 or r > Dati.tabellone(s["lato"])["ricerca"].size():
		return 0
	return 1 if _casella(r, int(g["lente"]["c"])).get("sito_nascosto", false) else 0

## Riga più alta raggiunta da lente o lanterna (il quaderno non può superarla).
func riga_esploratori(g: Dictionary) -> int:
	return maxi(int(g["lente"]["r"]), int(g.get("lanterna", {"r": -1})["r"]))

## Segnalini che il giocatore può muovere sul percorso.
func segnalini(g: Dictionary) -> Array:
	return ["lente", "quaderno", "lanterna"] if int(g.get("lanterna", {"r": -1})["r"]) >= 0 else ["lente", "quaderno"]

## Tessere del Gufo che il giocatore può comprare: dove ha un segnalino.
func tessere_gufo_raggiungibili(g: Dictionary) -> Array:
	var r := []
	for seg in segnalini(g):
		var pos: Dictionary = g[seg]
		if pos.has("pass") or int(pos["r"]) <= 0:
			continue
		var k := "%d_%d" % [pos["r"], pos["c"]]
		if s.get("gufo", {}).has(k) and not r.has(k):
			r.append(k)
	return r

func ponte_tessera_gufo(k: String) -> Dictionary:
	var gu: Dictionary = _casella(int(k.get_slice("_", 0)), int(k.get_slice("_", 1)))["gufo"]
	var p := {"costo": gu.get("costo", {})}
	for x in ["viaggio", "brucia", "idolo", "dono"]:
		if gu.has(x):
			p[x] = gu[x]
	return p

func destinazioni_ricerca(g: Dictionary, seg: String) -> Array:
	var dest := []
	for x in passi_ricerca(g, seg):
		if not dest.has(x[0]):
			dest.append(x[0])
	return dest

func costo_ricerca(g: Dictionary, seg: String, c: int, v: int = 0) -> Dictionary:
	if c == -1:
		return Dati.tabellone(s["lato"])["tempio"]["costo"]
	return ponte_ricerca(g, seg, c, v)["costo"]

## Costo completo di un ponte: risorse e, sui percorsi avanzati, viaggio, carta dalla mano o idolo.
func ponte_ricerca(g: Dictionary, seg: String, c: int, v: int = 0) -> Dictionary:
	var ca := _casella(riga_dopo(g, seg), c)
	return ca["costi"][v] if ca.has("costi") else {"costo": ca["costo"]}

func _extra_ricerca_ok(g: Dictionary, p: Dictionary) -> bool:
	if p.has("idolo") and g["idoli"].is_empty():
		return false
	if p.has("dono") and not g["guardiani"].any(func(x): return not x["usato"]):
		return false
	if p.has("brucia") and g["mano"].is_empty():
		return false
	if p.has("artefatto") and not artefatti_esiliabili(g).size() > 0:
		return false
	return not p.has("viaggio") or puo_pagare_viaggio(g, p["viaggio"], int(p["costo"].get("moneta", 0)))

func testo_ponte(p: Dictionary) -> String:
	var t := [testo_ris(p["costo"])] if not p["costo"].is_empty() else []
	for v in p.get("viaggio", []):
		t.append("viaggio in " + str(v) if v != "stivale" else "uno stivale")
	if p.has("brucia"):
		t.append("una carta dalla mano")
	if p.has("idolo"):
		t.append("un idolo delle casse")
	if p.has("dono"):
		t.append("il dono di un guardiano")
	if p.has("artefatto"):
		t.append("esiliare un artefatto dalla mano o dall'area di gioco")
	return ", ".join(t)

## Costo completo di una tessera tempio, compreso l'eventuale viaggio (Albero, Cascata).
func ponte_tessera_tempio(pi: int) -> Dictionary:
	var tab := Dati.tabellone(s["lato"])
	var p := {"costo": _costo_tessera_tempio(pi)}
	var vt: Array = tab["tempio"].get("viaggi_tessere", [])
	var v := []
	for ci in tab["tempio"]["pile"][pi]["costi"]:
		if int(ci) < vt.size():
			v.append_array(vt[int(ci)])
	if v.size() > 0:
		p["viaggio"] = v
	return p

func _costo_tessera_tempio(pi: int) -> Dictionary:
	var tab := Dati.tabellone(s["lato"])
	var costo := {}
	for ci in tab["tempio"]["pile"][pi]["costi"]:
		for k in tab["tempio"]["costi_tessere"][ci]:
			costo[k] = int(costo.get(k, 0)) + int(tab["tempio"]["costi_tessere"][ci][k])
	return costo

func opzioni_ricerca(g: Dictionary, sconto: Dictionary, seg_ok: String, gratis: bool, sconto_alt: Array = []) -> Array:
	var r := []
	var tab := Dati.tabellone(s["lato"])
	var righe: int = tab["ricerca"].size()
	var acc: Dictionary = tab["tempio"].get("accesso", {})
	if not acc.is_empty() and seg_ok in ["qualsiasi", "lente"]:
		# Gufo: tessere in cima al tempio secondo la riga raggiunta; tessere e passaggi lungo il percorso
		var rr := riga_esploratori(g)
		for pi in tab["tempio"]["pile"].size():
			var pd: Dictionary = tab["tempio"]["pile"][pi]
			if int(s["tempio"]["pile"][pi]) <= 0 or rr < int(acc[str(int(pd["punti"]))]):
				continue
			var costo := _costo_tessera_tempio(pi)
			if _paga_ricerca_ok(g, costo, sconto, gratis, sconto_alt):
				r.append({"id": "tempio:%d" % pi, "testo": ("Idolo dalla cima del tempio (%s)" if pd.get("idolo", false) else "Tessera del Gufo da %d punti dalla cima del tempio (%%s)" % pd["punti"]) % testo_ris(costo),
					"tipo": "ricerca", "segnalino": "lente", "casella": 100 + pi, "ponte": 0})
		for k in tessere_gufo_raggiungibili(g):
			var p := ponte_tessera_gufo(k)
			if _paga_ricerca_ok(g, p["costo"], sconto, gratis, sconto_alt) and (gratis or _extra_ricerca_ok(g, p)):
				r.append({"id": "gufo:" + k, "testo": "Compra la tessera del Gufo da %d punti (%s)" % [s["gufo"][k], testo_ponte(p)],
					"tipo": "ricerca", "segnalino": "lente", "casella": 300 + int(k.get_slice("_", 0)) * 10 + int(k.get_slice("_", 1)), "ponte": 0})
		for pa in passaggi_aperti(g):
			var p: Dictionary = tab["passaggi"][pa]["costo"]
			if _paga_ricerca_ok(g, p["costo"], sconto, gratis, sconto_alt) and (gratis or _extra_ricerca_ok(g, p)):
				r.append({"id": "passaggio:%d" % pa, "testo": "Entra con la lente nel passaggio segreto (%s)" % testo_ponte(p),
					"tipo": "ricerca", "segnalino": "lente", "casella": 200 + pa, "ponte": 0})
	for seg in segnalini(g):
		if seg_ok != "qualsiasi" and seg_ok != seg and not (seg_ok == "lente" and seg == "lanterna"):
			continue
		if seg == "lente" and acc.is_empty():
			# nel tempio si comprano le tessere; sui percorsi nuovi le più piccole anche da una o due righe sotto
			var manca: int = righe + 1 - int(g["lente"]["r"])
			var tetto: int = 99 if manca == 0 else 0
			var manca_a: int = manca
			if tab.get("anticipato_qualsiasi", false) and manca > 0:
				# Albero e Cascata: basta un segnalino qualsiasi nella riga
				manca_a = mini(manca, righe + 1 - int(g["quaderno"]["r"]))
			if tab.get("tempio_anticipato", false) and manca_a in [1, 2]:
				tetto = maxi(tetto, 6 if manca_a == 1 else 2)
			for pi in tab["tempio"]["pile"].size():
				if int(s["tempio"]["pile"][pi]) <= 0 or int(tab["tempio"]["pile"][pi]["punti"]) > tetto:
					continue
				var costo := _costo_tessera_tempio(pi)
				var pt := ponte_tessera_tempio(pi)
				if _paga_ricerca_ok(g, costo, sconto, gratis, sconto_alt) and (gratis or _extra_ricerca_ok(g, pt)):
					r.append({"id": "tempio:%d" % pi, "testo": "Tessera tempio da %d punti (%s)" % [tab["tempio"]["pile"][pi]["punti"], testo_ponte(pt)],
						"tipo": "ricerca", "segnalino": "lente", "casella": 100 + pi, "ponte": 0})
			if manca == 0:
				continue
			var sc: Dictionary = tab.get("scorciatoia", {})
			if not sc.is_empty() and int(g["lente"]["r"]) == int(sc["riga"]):
				var psc := {"costo": sc["costo"], "idolo": true}
				if _paga_ricerca_ok(g, psc["costo"], sconto, gratis, sconto_alt) and (gratis or _extra_ricerca_ok(g, psc)):
					r.append({"id": "ricerca:lente:-2", "testo": "Scorciatoia: la lente va dritta al Tempio Perduto (%s)" % testo_ponte(psc),
						"tipo": "ricerca", "segnalino": "lente", "casella": -2, "ponte": 0})
		for x in passi_ricerca(g, seg):
			var c: int = x[0]
			var v: int = x[1]
			var p: Dictionary = {"costo": costo_ricerca(g, seg, c)} if c == -1 else ponte_ricerca(g, seg, c, v)
			if _paga_ricerca_ok(g, p["costo"], sconto, gratis, sconto_alt) and (gratis or _extra_ricerca_ok(g, p)):
				var dove: String = "il Tempio Perduto" if c == -1 else "la riga %d" % riga_dopo(g, seg)
				r.append({"id": "ricerca:%s:%d" % [seg, c] + (":%d" % v if v > 0 else ""), "testo": "Avanza %s verso %s (%s)" % [NOMI_SEG[seg], dove, testo_ponte(p)],
					"tipo": "ricerca", "segnalino": seg, "casella": c, "ponte": v})
	return r

const NOMI_SEG := {"lente": "la lente", "quaderno": "il quaderno", "lanterna": "la lanterna"}

## Passaggi segreti in cui la lente può entrare ora.
func passaggi_aperti(g: Dictionary) -> Array:
	var r := []
	if not Dati.tabellone(s["lato"]).has("passaggi") or g["lente"].has("pass") or int(g["lanterna"]["r"]) >= 0:
		return r
	var tab := Dati.tabellone(s["lato"])
	for k in tab["passaggi"].size():
		var pa: Dictionary = tab["passaggi"][k]
		if int(s["passaggi"][k]["da"]) < 0 and int(g["lente"]["r"]) == int(pa["riga"]) and int(g["lente"]["c"]) == int(pa["casella"]):
			r.append(k)
	return r

func _paga_ricerca_ok(g: Dictionary, costo: Dictionary, sconto: Dictionary, gratis: bool, sconto_alt: Array) -> bool:
	if gratis:
		return true
	if sconto_alt.size() > 0:
		for sa in sconto_alt:
			if ha_risorse(g, _sconta(costo, sa)):
				return true
		return false
	return ha_risorse(g, _sconta(costo, sconto))

# --------------------------------------------------------------------- esecuzione delle azioni
func _azione_scava(gi: int, sid: String, sconto: Array, opts: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var k := spazio_libero(sid)
	var costo := [] if opts.get("gratis", false) else _sconta_icone(costo_spazio(sid, k), sconto)
	var poi := [{"_piazza": {"sito": sid, "spazio": k}}, {"_attiva_sito": {"sito": sid, "volte": 2 if opts.get("attiva_due", false) else 1, "senza_attivare": opts.get("senza_attivare", false)}}, {"_oscuro": sid}]
	_avvia_pagamento(gi, costo, poi, {"g": gi}, "Viaggio verso il sito %s" % nome_sito(sid))

func _azione_scopri(gi: int, sid: String, sconto: Array, sconto_scop: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var tab := Dati.tabellone(s["lato"])
	var si: Dictionary = s["siti"][sid]
	_paga(g, _sconta(costo_scoperta(sid), sconto_scop))
	var costo := _sconta_icone(costo_spazio(sid, 0), sconto)
	var poi := [{"_piazza": {"sito": sid, "spazio": 0}}, {"_scopri": {"sito": sid}}]
	_avvia_pagamento(gi, costo, poi, {"g": gi}, "Viaggio verso il nuovo sito")

func _azione_sconfiggi(gi: int, sid: String, gratis: bool, dono_usato: bool = false) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var gid := guardiano_di(sid)
	if gratis:
		_spingi([{"_sconfitto": {"sito": sid, "dono_usato": dono_usato}}], {"g": gi})
		return
	var c := costo_guardiano(gid)
	_paga(g, c)
	var poi := [{"_sconfitto": {"sito": sid}}]
	if c.has("brucia"):
		_spingi([{"brucia": 1}, {"_paga_viaggio": {"costo": c.get("viaggio", []), "poi": poi}}], {"g": gi})
	else:
		_avvia_pagamento(gi, c.get("viaggio", []), poi, {"g": gi}, "Costo del guardiano")

func _azione_compra(gi: int, uid: String, sconto: Dictionary, opts: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][gi]
	if not opts.get("gratis", false):
		var cc: Dictionary = _usa_valigetta(g, costo_carta(uid, sconto), "bussola")
		if Dati.carta(uid).get("costo_misto", false) and cc.has("bussola"):
			# altari dei tributi: bussole e monete in qualsiasi combinazione (prima le monete)
			var dalle_monete: int = mini(int(g["risorse"]["moneta"]), int(cc["bussola"]))
			if int(g["risorse"]["bussola"]) < int(cc["bussola"]) - dalle_monete:
				dalle_monete = int(cc["bussola"]) - int(g["risorse"]["bussola"])
			cc["bussola"] = int(cc["bussola"]) - dalle_monete
			cc["moneta"] = int(cc.get("moneta", 0)) + dalle_monete
		_paga(g, cc)
	_togli_dalla_fila(uid)
	if g.get("archivio", []).has(uid):
		g["archivio"].erase(uid)
		if g["archivio"].is_empty() and not g["archivio_rifatto"]:
			g["archivio_rifatto"] = true
			g["valigetta"]["bussola"] += 1
			for k in 3:
				if s["pile"]["artefatti"].size() > 0:
					g["archivio"].append(s["pile"]["artefatti"].pop_front())
	for t in ["artefatti", "oggetti"]:
		s["pile"][t].erase(uid)
		s["esilio"][t].erase(uid)
	var c := Dati.carta(uid)
	_log("%s prende %s." % [g["nome"], c["nome"]])
	if c["tipo"] == "oggetto":
		var dove: String = opts.get("dove", "fondo")
		var cons := ""
		for m in g["mano"]:
			if Dati.carta(m).get("consegna", false):
				cons = m
		var scelte := []
		if cons != "":
			scelte.append({"id": "mano", "testo": "Usa Consegna Speciale: l'oggetto va in mano"})
		if g["flag"].get("guadino", false) and dove == "fondo":
			scelte.append({"id": "cima", "testo": "Guadino: metti l'oggetto in cima al mazzo"})
		if scelte.size() > 0:
			scelte.append({"id": dove, "testo": "Mettilo %s" % {"fondo": "in fondo al mazzo", "cima": "in cima al mazzo", "mano": "in mano"}.get(dove, dove)})
			_chiedi(gi, "Dove va %s?" % c["nome"], scelte, "dove_oggetto", {"carta": uid, "consegna": cons})
			return
		_metti_oggetto(g, uid, dove)
	elif opts.get("mano", false):
		g["mano"].append(uid)
	else:
		g["gioco"].append(uid)
		if opts.get("esilia_dopo", false):
			_spingi([{"_esilia_carta": uid}], {"g": gi})
		_chiedi(gi, "Vuoi usare subito l'effetto di %s (senza pagare la tavoletta)?" % c["nome"],
			[{"id": "si", "testo": "Sì, usa l'effetto", "carta": uid}, {"id": "no", "testo": "No"}], "effetto_artefatto", {"carta": uid})

func _metti_oggetto(g: Dictionary, uid: String, dove: String) -> void:
	match dove:
		"mano": g["mano"].append(uid)
		"cima": g["mazzo"].push_front(uid)
		"gioco": g["gioco"].append(uid)
		_:
			g["mazzo"].append(uid)
			g["fondo"] = int(g.get("fondo", 0)) + 1

func _r_dove_oggetto(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if o["id"] == "mano" and d["consegna"] != "":
		g["mano"].erase(d["consegna"])
		g["gioco"].append(d["consegna"])
	_metti_oggetto(g, d["carta"], o["id"])

func _r_effetto_artefatto(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		var c := Dati.carta(d["carta"])
		_spingi(c["effetto"], {"g": s["turno"], "carta": d["carta"], "principale": true})

func _azione_ricerca(gi: int, seg: String, c: int, sconto: Dictionary, gratis: bool, sconto_alt: Array, ponte: int = 0) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var tab := Dati.tabellone(s["lato"])
	if c >= 300:
		var k := "%d_%d" % [(c - 300) / 10, (c - 300) % 10]
		var p := ponte_tessera_gufo(k)
		var dopo := [{"_prendi_gufo": k}]
		if not gratis:
			_paga(g, _miglior_sconto(g, p["costo"], sconto, sconto_alt))
			if _paga_extra(gi, p, dopo):
				return
		_spingi(dopo, {"g": gi})
		return
	if c >= 200:
		var pa: int = c - 200
		var p: Dictionary = tab["passaggi"][pa]["costo"]
		var dopo := [{"_entra_passaggio": pa}]
		if not gratis:
			_paga(g, _miglior_sconto(g, p["costo"], sconto, sconto_alt))
			if _paga_extra(gi, p, dopo):
				return
		_spingi(dopo, {"g": gi})
		return
	if c == -2:
		var sc: Dictionary = tab["scorciatoia"]
		var arriva := [{"_arriva_ricerca": {"seg": "lente", "r": tab["ricerca"].size() + 1, "c": -1}}]
		if not gratis:
			_paga(g, _miglior_sconto(g, sc["costo"], sconto, sconto_alt))
			_log("%s prende la scorciatoia della cascata." % g["nome"])
			if _paga_extra(gi, {"costo": sc["costo"], "idolo": true}, arriva):
				return
		_arriva_ricerca(gi, "lente", tab["ricerca"].size() + 1, -1)
		return
	if c >= 100:
		var pi := c - 100
		var costo := _costo_tessera_tempio(pi)
		if not gratis:
			_paga(g, _miglior_sconto(g, costo, sconto, sconto_alt))
			if _paga_extra(gi, ponte_tessera_tempio(pi), [{"speciale": "_tessera_tempio", "pila": pi}]):
				return
		_prendi_tessera_tempio(gi, pi)
		return
	var costo := costo_ricerca(g, seg, c, ponte)
	var r: int = riga_dopo(g, seg)
	if not gratis:
		_paga(g, _miglior_sconto(g, costo, sconto, sconto_alt))
		var p: Dictionary = {} if c == -1 else ponte_ricerca(g, seg, c, ponte)
		var arriva := [{"_arriva_ricerca": {"seg": seg, "r": r, "c": c}}]
		if _paga_extra(gi, p, arriva):
			return
	_arriva_ricerca(gi, seg, r, c)

func _prendi_tessera_tempio(gi: int, pi: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var tab := Dati.tabellone(s["lato"])
	if true:
		s["tempio"]["pile"][pi] -= 1
		if not g["flag"].get("premi_lente", {}).is_empty():
			_guadagna(g, g["flag"]["premi_lente"])
			g["flag"]["premi_lente"] = {}
		var pd: Dictionary = tab["tempio"]["pile"][pi]
		if pd.get("idolo", false):
			_prendi_idolo_coperto(g)
			return
		g["templi"].append(int(pd["punti"]))
		if tab["tempio"].has("accesso"):
			g["gufi"] = int(g["gufi"]) + 1
		_log("%s ottiene una tessera tempio da %d punti." % [g["nome"], pd["punti"]])

## Paga idolo, dono, carta o viaggio di un ponte; true se il resto prosegue dopo un pagamento a scelta.
func _paga_extra(gi: int, p: Dictionary, dopo: Array) -> bool:
	var g: Dictionary = s["giocatori"][gi]
	if p.has("idolo"):
		g["idoli"].pop_back()
		_log("%s lascia un idolo sul percorso." % g["nome"])
	if p.has("dono"):
		for gg in g["guardiani"]:
			if not gg["usato"]:
				gg["usato"] = true
				_log("%s spende il dono di un guardiano." % g["nome"])
				break
	if p.has("artefatto"):
		var poi: Array = dopo
		if p.has("viaggio"):
			poi = [{"speciale": "_paga_viaggio_ricerca", "viaggio": p["viaggio"], "poi": dopo}]
		elif p.has("brucia"):
			poi = [{"brucia": 1}] + dopo
		_spingi([{"speciale": "_esilia_artefatto", "poi": poi}], {"g": gi})
		return true
	if p.has("viaggio"):
		_avvia_pagamento(gi, p["viaggio"], dopo, {"g": gi}, "Viaggio sul percorso di ricerca")
		return true
	if p.has("brucia"):
		_spingi([{"brucia": 1}] + dopo, {"g": gi})
		return true
	return false

func _prendi_idolo_coperto(g: Dictionary) -> void:
	if s["idoli_avanzati"].size() > 0:
		var id: String = s["idoli_avanzati"].pop_back()
		g["idoli"].append(id)
		_log("%s prende un idolo coperto." % g["nome"])
		_spingi(Dati.per_id("idoli", id)["effetto"], {"g": s["giocatori"].find(g)})

func _prendi_gufo(gi: int, k: String) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var v: int = s["gufo"][k]
	s["gufo"].erase(k)
	g["templi"].append(v)
	g["gufi"] = int(g["gufi"]) + 1
	_log("%s prende una tessera del Gufo da %d punti." % [g["nome"], v])

func _entra_passaggio(gi: int, pa: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var stato: Dictionary = s["passaggi"][pa]
	stato["da"] = gi
	g["lente"] = {"r": int(Dati.tabellone(s["lato"])["passaggi"][pa]["riga"]), "c": -1, "pass": pa}
	g["lanterna"] = {"r": 0, "c": -1}
	_log("%s entra in un passaggio segreto e accende la lanterna in fondo al percorso." % g["nome"])
	var pr: Dictionary = stato["premio"]
	if pr.has("gufo"):
		g["templi"].append(int(pr["gufo"]))
		g["gufi"] = int(g["gufi"]) + 1
	elif str(pr.get("idolo", "")) != "":
		g["idoli"].append(pr["idolo"])
		_spingi(Dati.per_id("idoli", pr["idolo"])["effetto"], {"g": gi})
	stato["premio"] = {}

func _arriva_ricerca(gi: int, seg: String, r: int, c: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var tab := Dati.tabellone(s["lato"])
	if c == -1:
		# Tempio Perduto
		g[seg] = {"r": r, "c": 0}
		g["tempio_pos"] = int(s["tempio"]["arrivi"])
		s["tempio"]["arrivi"] += 1
		_log("%s raggiunge il Tempio Perduto!" % g["nome"])
		if s["bonus_tempio"].size() > 0:
			var opz := []
			for b in s["bonus_tempio"]:
				opz.append({"id": b, "testo": testo_effetto(Dati.per_id("bonus", b)["effetto"]), "bonus": b})
			_chiedi(gi, "Scegli una tessera bonus del Tempio Perduto", opz, "bonus_tempio")
		return
	g[seg] = {"r": r, "c": c}
	_log("%s fa avanzare %s alla riga %d." % [g["nome"], NOMI_SEG[seg], r])
	var premi_s: Dictionary = g["flag"].get("premi_" + seg, {})
	if not premi_s.is_empty():
		_spingi([{"g": premi_s.duplicate()}], {"g": gi})
		g["flag"]["premi_" + seg] = {}
	if seg == "quaderno" and int(g["flag"].get("frecce_quaderno", 0)) > 0:
		_spingi([{"g": {"freccia": int(g["flag"]["frecce_quaderno"])}}], {"g": gi})
		g["flag"]["frecce_quaderno"] = 0
	var riga: Dictionary = tab["ricerca"][r - 1]
	var passi := []
	var chiave := "%d_%d" % [r, c]
	if s.get("cateratte", {}).has(chiave):
		s["cateratte"][chiave] = 1 - int(s["cateratte"][chiave])
		_log("La tessera cascata scivola: chi arriva dopo paga l'altro costo.")
	var bb = s["bonus"].get(chiave)
	if bb is String:
		s["bonus"].erase(chiave)
		passi.append_array(Dati.per_id("bonus", bb)["effetto"])
	elif bb is Array and bb.any(func(x): return x != ""):
		passi.append({"_scegli_bonus": chiave})
	var cas_d: Dictionary = riga["caselle"][c]
	passi.append_array(cas_d.get(seg, riga.get(seg, riga["lente"])) if cas_d.has("lente") else riga.get(seg, riga["lente"]))
	if cas_d.get("oscura", false):
		passi.append({"oscura": 1})
	var gr: Dictionary = s.get("guardiano_ricerca", {})
	if not gr.is_empty() and seg == "lente" and r == int(tab["guardiano"]["riga"]) and not gr["rivelato"]:
		gr["rivelato"] = true
		_log("Un guardiano si risveglia sul percorso di ricerca!")
	_spingi(passi, {"g": gi})

func _r_scegli_bonus(d: Dictionary, o: Dictionary) -> void:
	var l: Array = s["bonus"][d["chiave"]]
	l[l.find(o["bonus"])] = ""
	_spingi(Dati.per_id("bonus", o["bonus"])["effetto"], {"g": _ultimo_g})

func _miglior_sconto(g: Dictionary, costo: Dictionary, sconto: Dictionary, sconto_alt: Array) -> Dictionary:
	if sconto_alt.size() > 0:
		for sa in sconto_alt:
			var c := _sconta(costo, sa)
			if ha_risorse(g, c):
				return c
	return _sconta(costo, sconto)

func _r_bonus_tempio(_d: Dictionary, o: Dictionary) -> void:
	s["bonus_tempio"].erase(o["bonus"])
	_spingi(Dati.per_id("bonus", o["bonus"])["effetto"], {"g": s["turno"]})

func _gioca_carta(gi: int, uid: String) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var c := Dati.carta(uid)
	var principale: bool = not s["azione_fatta"]
	g["mano"].erase(uid)
	if c.get("esilia_se_stessa", false):
		_esilia(g, uid)
	else:
		g["gioco"].append(uid)
	if c["tipo"] == "artefatto":
		if int(g["valigetta"].get("tavoletta", 0)) > 0:
			g["valigetta"]["tavoletta"] -= 1
		else:
			g["risorse"]["tavoletta"] -= 1
			_normalizza_oscure(g)
	var top_o: bool = c["effetto"].size() > 0 and c["effetto"][0].has("o") and not c.get("gratis", false)
	if not c.get("gratis", false) and not top_o:
		s["azione_fatta"] = true
	_log("%s gioca %s." % [g["nome"], c["nome"]])
	_spingi(c["effetto"], {"g": gi, "carta": uid, "principale": principale})

func _usa_assistente(gi: int, k: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var a: Dictionary = g["assistenti"][k]
	var da := Dati.per_id("assistenti", a["id"])
	a["stanco"] = true
	if da.get("principale", false):
		s["azione_fatta"] = true
	_log("%s usa l'assistente %s." % [g["nome"], da["nome"]])
	_spingi(da["oro" if a["oro"] else "argento"], {"g": gi, "principale": not s["azione_fatta"]})

func _chiedi_slot_idolo(gi: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	var dc := _dati_capo(g["capo"])
	var liberi := []
	for k in g["slot"].size():
		if g["slot"][k] == null and not g.get("slot_chiusi", []).has(k):
			liberi.append(k)
	if dc.is_empty():
		liberi = liberi.slice(0, 1)
	var opzioni: Array = Dati.tessere()["slot_idolo"]["opzioni"]
	for k in liberi:
		var blu: bool = _ha_int(dc.get("blu", []), k)
		var paura: bool = _ha_int(dc.get("paura_slot", []), k)
		var tutte: Array = opzioni + (dc.get("opzioni_blu", []) if blu else [])
		for i in tutte.size():
			opz.append({"id": "%d:%d" % [k, i], "testo": "Spazio %d%s%s: %s" % [k + 1, " (blu)" if blu else "", " (prendi una Paura)" if paura else "", testo_effetto(tutte[i])], "slot": k})
	if slot_gufo_liberi(g) > 0:
		for i in opzioni.size():
			opz.append({"id": "g:%d" % i, "testo": "Spazio delle tessere del Gufo: %s" % testo_effetto(opzioni[i]), "slot": -1})
	opz.append({"id": "annulla", "testo": "Annulla"})
	_chiedi(gi, "Metti un idolo in uno spazio della plancia e scegli l'effetto", opz, "slot_idolo", {})

## Ogni due tessere del Gufo formano uno spazio idolo in più (senza perdere punti).
func slot_gufo_liberi(g: Dictionary) -> int:
	return int(g.get("gufi", 0)) / 2 - g.get("slot_gufo", []).size()

func _r_slot_idolo(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "annulla":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if str(o["id"]).begins_with("g:"):
		g["slot_gufo"].append(g["idoli"].pop_back())
		_spingi(Dati.tessere()["slot_idolo"]["opzioni"][int(str(o["id"]).get_slice(":", 1))], {"g": _ultimo_g})
		return
	var k := int(str(o["id"]).get_slice(":", 0))
	var i := int(str(o["id"]).get_slice(":", 1))
	var dc := _dati_capo(g["capo"])
	var tutte: Array = Dati.tessere()["slot_idolo"]["opzioni"] + (dc.get("opzioni_blu", []) if _ha_int(dc.get("blu", []), k) else [])
	var id: String = g["idoli"].pop_back()
	g["slot"][k] = id
	if _ha_int(dc.get("paura_slot", []), k):
		_prendi_paura(g)
	_spingi(tutte[i], {"g": _ultimo_g})

func _usa_dono(gi: int, k: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var gg: Dictionary = g["guardiani"][k]
	gg["usato"] = true
	if g["capo"] == "falconiera":
		_chiedi(gi, "Dono del guardiano", [{"id": "dono", "testo": "Usa il dono"}, {"id": "aquila", "testo": "Fai avanzare l'aquila"}], "dono_falconiera", {"k": k})
		return
	if g["flag"].get("cavalieri", false):
		_spingi([{"migliora": 1}], {"g": gi})
		return
	if g["flag"].get("dono_tavoletta", false):
		_chiedi(gi, "Dono del guardiano", [{"id": "dono", "testo": "Usa il dono: %s" % testo_effetto([Dati.per_id("guardiani", gg["id"])["dono"]])}, {"id": "tav", "testo": "Guadagna 1 tavoletta"}], "dono_tavoletta", {"k": k})
		return
	var dono: Dictionary = Dati.per_id("guardiani", gg["id"])["dono"]
	if dono.has("viaggio"):
		g["viaggio"].append_array(dono["viaggio"])
		_log("%s usa il dono del guardiano: %s." % [g["nome"], ", ".join(dono["viaggio"])])
	elif dono.has("brucia_per"):
		_spingi([{"brucia": 1}] + dono["brucia_per"], {"g": gi})
	elif dono.has("g_viaggio"):
		_guadagna(g, dono["g_viaggio"]["g"])
		g["viaggio"].append_array(dono["g_viaggio"]["viaggio"])
	elif dono.has("paga_viaggio"):
		_spingi([{"_paga_viaggio": {"costo": dono["paga_viaggio"]["paga"], "poi": [{"viaggio": dono["paga_viaggio"]["viaggio"]}]}}], {"g": gi})
	else:
		_spingi([dono], {"g": gi})

# --------------------------------------------------------------------- esilio
func _esilia(g: Dictionary, uid: String) -> void:
	g["mano"].erase(uid)
	g["gioco"].erase(uid)
	var c := Dati.carta(uid)
	g["esiliate"] += 1
	match c.get("tipo", ""):
		"paura":
			if g["capo"] == "mistico":
				g.get_or_add("rituali", 0)
				g["rituali"] = int(g.get("rituali", 0)) + 1
			else:
				s["pile"]["paura"] += 1
		"oggetto":
			s["esilio"]["oggetti"].append(uid)
		"artefatto":
			s["esilio"]["artefatti"].append(uid)
	if c.get("consegna", false):
		g["consegna_esiliata"] = uid
	if c.get("paura_celata", false):
		_prendi_paura(g)
		_guadagna(g, {"bussola": 1})
	_log("%s esilia %s." % [g["nome"], c.get("nome", uid)])
	if c.has("se_esiliata"):
		_spingi(c["se_esiliata"], {"g": indice(g)})

# --------------------------------------------------------------------- passi degli effetti
func _passo(p: Dictionary, ctx: Dictionary) -> String:
	var gi: int = ctx.get("g", s["turno"])
	var g: Dictionary = s["giocatori"][gi]
	if p.has("gratis"):
		return "ok"
	if p.has("g"):
		_guadagna(g, p["g"])
		_log("%s guadagna %s." % [g["nome"], testo_ris(p["g"])])
	elif p.has("paura"):
		for i in int(p["paura"]):
			_prendi_paura(g)
	elif p.has("pesca"):
		_pesca(g, int(p["pesca"]))
	elif p.has("oscura"):
		for i in int(p["oscura"]):
			_prendi_oscura(g)
	elif p.has("_oscuro"):
		var eo: Array = dati_sito(p["_oscuro"]).get("oscuro", [])
		if eo.size() > 0:
			_log("Effetto oscuro del sito %s." % nome_sito(p["_oscuro"]))
			_spingi(eo, {"g": gi})
	elif p.has("paura_mano"):
		for i in int(p["paura_mano"]):
			if int(s["pile"]["paura"]) > 0:
				s["pile"]["paura"] -= 1
				g["mano"].append(_nuova_istanza("0000"))
				_log("%s prende una carta Paura in mano." % g["nome"])
			else:
				g["tessere_paura"] += 1
	elif p.has("in_cima"):
		var opz := []
		for u in g["gioco"]:
			opz.append({"id": u, "testo": Dati.carta(u)["nome"], "carta": u})
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Nessuna"})
			_chiedi(gi, "Rimetti in cima al mazzo una carta che hai giocato", opz, "in_cima")
	elif p.has("pesca_fondo"):
		for i in int(p["pesca_fondo"]):
			if g["mazzo"].size() > 0:
				g["mano"].append(g["mazzo"].pop_back())
	elif p.has("passa"):
		g["passato"] = true
		_log("%s passa." % g["nome"])
		termina_turno_dopo()
	elif p.has("viaggio"):
		g["viaggio"].append_array(p["viaggio"])
	elif p.has("esilia"):
		var n: int = int(p["esilia"])
		_chiedi_esilio(gi, n, ctx)
	elif p.has("brucia"):
		if g["mano"].is_empty():
			return "interrompi"
		var opz := []
		for uid in g["mano"]:
			opz.append({"id": "c:" + uid, "testo": nome_carta(uid), "carta": uid})
		_chiedi(gi, "Metti in gioco una carta dalla mano senza effetto", opz, "brucia")
	elif p.has("scambio"):
		if ha_risorse(g, p["scambio"]["paga"]):
			_chiedi(gi, "Paghi %s?" % testo_ris(p["scambio"]["paga"]),
				[{"id": "si", "testo": "Sì, paga %s" % testo_ris(p["scambio"]["paga"])}, {"id": "no", "testo": "No"}], "scambio", {"p": p, "ctx": ctx})
	elif p.has("o"):
		var opz := []
		var principale_ok: bool = ctx.get("principale", not s["azione_fatta"]) and not s["azione_fatta"] or ctx.get("principale_forzato", false)
		for i in p["o"].size():
			var alt: Array = p["o"][i]
			var gratis: bool = alt.size() > 0 and alt[0].has("gratis")
			var passa: bool = alt.size() > 0 and alt[0].has("passa")
			if ctx.has("carta") and not gratis and not principale_ok and not Dati.carta(ctx["carta"]).get("gratis", false):
				continue
			if not _alternativa_possibile(g, alt):
				continue
			opz.append({"id": "%d" % i, "testo": ("Passa: " if passa else "") + testo_effetto(alt)})
		if opz.size() == 1:
			_r_scelta_o({"p": p, "ctx": ctx}, opz[0])
		elif opz.size() > 1:
			_chiedi(gi, "Scegli un'opzione", opz, "scelta_o", {"p": p, "ctx": ctx})
	elif p.has("migliora"):
		var opz := []
		if int(g["risorse"]["tavoletta"]) > 0:
			opz.append({"id": "tf", "testo": "Tavoletta → punta di freccia"})
		if int(g["risorse"]["freccia"]) > 0:
			opz.append({"id": "fg", "testo": "Punta di freccia → gioiello"})
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Nessuno scambio"})
			_chiedi(gi, "Scambio: migliora una risorsa", opz, "migliora")
	elif p.has("ricarica"):
		_chiedi_ricarica(gi, int(p["ricarica"]))
	elif p.has("scava"):
		var q: Dictionary = p["scava"]
		var opz := [] if q.get("solo_scoperta", false) else opzioni_scava(g, q.get("sconto", []), q.get("livello", "qualsiasi"), q.get("gratis", false))
		if q.get("livello", "qualsiasi") == "qualsiasi" and not q.get("gratis", false):
			opz.append_array(opzioni_scopri(g, q.get("sconto", []), q.get("sconto_scoperta", {})))
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Rinuncia"})
			_chiedi(gi, "Scegli dove mandare l'archeologo", opz, "scava_effetto", {"q": q})
	elif p.has("attiva"):
		_chiedi_attiva(gi, p["attiva"], int(p["attiva"].get("quanti", 1)), [])
	elif p.has("ricolloca"):
		_chiedi_ricolloca(gi, p["ricolloca"])
	elif p.has("ritira"):
		var opz := []
		for k in g["archeologi"].size():
			var sid = g["archeologi"][k]
			if sid != null and sid != "specialista" and (p["ritira"].get("da", "qualsiasi") == "qualsiasi" or s["siti"][sid]["livello"] == 0):
				opz.append({"id": "%d" % k, "testo": "Riporta l'archeologo dal sito %s" % nome_sito(sid), "sito": sid})
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Nessuno"})
			_chiedi(gi, "Riporta un archeologo sulla plancia", opz, "ritira")
	elif p.has("compra"):
		var q: Dictionary = p["compra"]
		var opz := opzioni_compra(g, q.get("tipo", "qualsiasi"), q.get("sconto", {}), q.get("cima_mazzo", false))
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Non comprare"})
			_chiedi(gi, "Compra una carta (sconto %s)" % testo_ris(q.get("sconto", {})), opz, "compra_effetto", {"q": q})
	elif p.has("compra_assistente"):
		var q: Dictionary = p["compra_assistente"]
		var opz := opzioni_compra(g, "oggetto", q["oggetto"]) + opzioni_compra(g, "artefatto", q["artefatto"])
		for o in opz:
			o["sconto"] = q["oggetto"] if Dati.carta(o["carta"])["tipo"] == "oggetto" else q["artefatto"]
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Non comprare"})
			_chiedi(gi, "Compra con lo sconto dell'assistente", opz, "compra_effetto", {"q": {}})
	elif p.has("ottieni"):
		var q: Dictionary = p["ottieni"]
		var opz := opzioni_compra(g, q.get("tipo", "oggetto"), {}, false, true)
		if opz.size() > 0:
			_chiedi(gi, "Prendi gratis una carta", opz, "ottieni", {"q": q})
	elif p.has("ricerca"):
		var q: Dictionary = p["ricerca"]
		var opz := opzioni_ricerca(g, q.get("sconto", {}), q.get("segnalino", "qualsiasi"), q.get("gratis", false), q.get("sconto_alt", []))
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Rinuncia"})
			_chiedi(gi, "Ricerca", opz, "ricerca_effetto", {"q": q})
	elif p.has("sconfiggi"):
		var q: Dictionary = p["sconfiggi"]
		var opz := []
		for sid in s["siti"]:
			var si: Dictionary = s["siti"][sid]
			if si["guardiano"] == "":
				continue
			var mio: bool = si["spazi"].has(gi)
			var altri := false
			for o in si["spazi"]:
				if o >= 0 and o != gi:
					altri = true
			if q.get("solo_mio_sito", false) and not mio:
				continue
			if q.get("nessun_altro", false) and altri:
				continue
			opz.append({"id": "sconfiggi:" + sid, "testo": "Sconfiggi il guardiano al sito %s" % nome_sito(sid), "sito": sid})
		if _guardiano_ric_attivo():
			var altri_ric := false
			for i in s["n"]:
				if i != gi and _segnalini_sul_guardiano(s["giocatori"][i]) > 0:
					altri_ric = true
			if not (q.get("solo_mio_sito", false) and _segnalini_sul_guardiano(g) == 0) and not (q.get("nessun_altro", false) and altri_ric):
				opz.append({"id": "sconfiggi:ric", "testo": "Sconfiggi il guardiano sul percorso di ricerca", "sito": "ric"})
		if opz.size() > 0:
			opz.append({"id": "no", "testo": "Rinuncia"})
			_chiedi(gi, "Sconfiggi un guardiano gratis", opz, "sconfiggi_effetto", {"q": q})
	elif p.has("conta") and not p.has("speciale"):
		var q: Dictionary = p["conta"]
		var n := 0
		match q["per"]:
			"guardiani_tot": n = guardiani_tot(g)
			"idoli": n = idoli_tot(g)
			"archeologi_piazzati": n = archeologi_piazzati(g)
		n = min(n, int(q.get("max", 99)))
		if n > 0:
			_guadagna(g, {q["ris"]: n})
			_log("%s guadagna %s." % [g["nome"], nome_ris(q["ris"], n)])
	elif p.has("assistente_rifornimento"):
		var q: Dictionary = p["assistente_rifornimento"]
		_chiedi_assistente_rifornimento(gi, q.get("lato", "argento"), int(q.get("quanti", 1)), [])
	elif p.has("assistente_nuovo"):
		_chiedi_nuovo_assistente(gi)
	elif p.has("migliora_assistente"):
		_chiedi_migliora_assistente(gi)
	elif p.has("speciale"):
		return _speciale(p, ctx, gi, g)
	# ---- passi interni
	elif p.has("_piazza"):
		var q: Dictionary = p["_piazza"]
		var k: int = g["archeologi"].find(null)
		if k < 0 and g["capo"] == "esploratrice":
			# riuso dell'archeologo con uno spuntino: lascia il sito (senza Paura) e lo segna
			k = 0
			var vecchio = g["archeologi"][0]
			if vecchio != null and vecchio != "specialista":
				var j: int = s["siti"][vecchio]["spazi"].find(gi)
				if j >= 0:
					s["siti"][vecchio]["spazi"][j] = -1
				g["siti_spuntino"].append(vecchio)
			_paga(g, costo_spuntino(g))
			g["spuntini"] += 1
			_log("%s usa uno spuntino per riusare l'archeologo." % g["nome"])
		g["archeologi"][k] = q["sito"]
		s["siti"][q["sito"]]["spazi"][int(q["spazio"])] = gi
		_log("%s manda un archeologo al sito %s." % [g["nome"], nome_sito(q["sito"])])
	elif p.has("_attiva_sito"):
		var q: Dictionary = p["_attiva_sito"]
		if not q.get("senza_attivare", false):
			for i in int(q.get("volte", 1)):
				_spingi(effetto_sito_per(g, q["sito"]), {"g": gi})
		s["ultimo_piazzato"] = q["sito"]
	elif p.has("_scopri"):
		_scopri_sito(gi, p["_scopri"]["sito"])
	elif p.has("_tessera_sito"):
		var sid: String = p["_tessera_sito"]
		var si: Dictionary = s["siti"][sid]
		var pila: String = "siti1" if si["livello"] == 1 else "siti2"
		if g["flag"].get("ricognizione", false) and s["pile"][pila].size() >= 2:
			var a: String = s["pile"][pila].pop_front()
			var b: String = s["pile"][pila].pop_front()
			_chiedi(gi, "Ricognizione: scegli quale sito scoprire", [
				{"id": a, "testo": testo_effetto(Dati.per_id(pila, a)["effetto"])},
				{"id": b, "testo": testo_effetto(Dati.per_id(pila, b)["effetto"])}], "scelta_sito", {"sito": sid, "primo": a, "altro": b})
		elif s["pile"][pila].size() > 0:
			si["tessera"] = s["pile"][pila].pop_front()
			_spingi(effetto_sito(sid), {"g": gi})
	elif p.has("_metti_guardiano"):
		var sid: String = p["_metti_guardiano"]
		if g["flag"].get("tracce", false) and s["pile"]["guardiani"].size() >= 2:
			var a: String = s["pile"]["guardiani"].pop_front()
			var b: String = s["pile"]["guardiani"].pop_front()
			var ta := "Guardiano con costo %s" % testo_ris(costo_guardiano(a))
			var tb := "Guardiano con costo %s" % testo_ris(costo_guardiano(b))
			_chiedi(gi, "Seguire le Tracce: scegli il guardiano che si risveglia", [{"id": a, "testo": ta}, {"id": b, "testo": tb}], "scelta_guardiano", {"sito": sid, "primo": a, "altro": b})
		elif s["pile"]["guardiani"].size() > 0:
			s["siti"][sid]["guardiano"] = s["pile"]["guardiani"].pop_front()
			_log("Un guardiano si risveglia al sito %s!" % nome_sito(sid))
	elif p.has("_scala_paura"):
		var ult: String = str(s.get("ultimo_attivato", ""))
		if ult != "" and s["siti"][ult]["livello"] == 2:
			_prendi_paura(g)
			_prendi_paura(g)
	elif p.has("_prendi_gufo"):
		_prendi_gufo(gi, p["_prendi_gufo"])
	elif p.has("_entra_passaggio"):
		_entra_passaggio(gi, int(p["_entra_passaggio"]))
	elif p.has("_arriva_ricerca"):
		var q: Dictionary = p["_arriva_ricerca"]
		_arriva_ricerca(gi, q["seg"], int(q["r"]), int(q["c"]))
	elif p.has("_scegli_bonus"):
		var viste := {}
		for b in s["bonus"][p["_scegli_bonus"]]:
			if b != "":
				viste[b] = {"id": b, "testo": testo_effetto(Dati.per_id("bonus", b)["effetto"]), "bonus": b}
		_chiedi(gi, "Scegli una tessera bonus", viste.values(), "scegli_bonus", {"chiave": p["_scegli_bonus"]})
	elif p.has("_erutta"):
		_erutta(p["_erutta"])
	elif p.has("_in_fondo_riserva"):
		var pila: Array = s["assistenti"][int(p["_in_fondo_riserva"])]
		if pila.size() > 1:
			pila.append(pila.pop_front())
	elif p.has("_paga_viaggio"):
		_avvia_pagamento(gi, p["_paga_viaggio"]["costo"], p["_paga_viaggio"]["poi"], ctx, "Paga il viaggio")
	elif p.has("_sconfitto"):
		var sid: String = p["_sconfitto"]["sito"]
		var gid := guardiano_di(sid)
		if gid != "":
			if sid == "ric":
				s["guardiano_ricerca"]["sconfitto"] = true
			else:
				s["siti"][sid]["guardiano"] = ""
			g["guardiani"].append({"id": gid, "usato": p["_sconfitto"].get("dono_usato", false)})
			_log("%s sconfigge il guardiano!" % g["nome"])
			if g["flag"].get("calco", false):
				_guadagna(g, {"tavoletta": 1})
	elif p.has("_chiedi_attiva_altro"):
		var q: Dictionary = p["_chiedi_attiva_altro"]
		_chiedi_attiva(gi, q["q"], int(q["quanti"]), q["fatti"])
	elif p.has("_assistente_rif_altro"):
		var q: Dictionary = p["_assistente_rif_altro"]
		_chiedi_assistente_rifornimento(gi, q["lato"], int(q["quanti"]), q["usati"])
	elif p.has("_esilia_carta"):
		if g["gioco"].has(p["_esilia_carta"]):
			_esilia(g, p["_esilia_carta"])
	return "ok"

func _alternativa_possibile(g: Dictionary, alt: Array) -> bool:
	for q in alt:
		if q.has("scambio") and not ha_risorse(g, q["scambio"]["paga"]):
			return false
		if q.has("brucia") and g["mano"].is_empty():
			return false
		if q.has("migliora") and int(g["risorse"]["tavoletta"]) + int(g["risorse"]["freccia"]) == 0:
			return false
	return true

func _r_scelta_o(d: Dictionary, o: Dictionary) -> void:
	var alt: Array = d["p"]["o"][int(o["id"])]
	var ctx: Dictionary = d["ctx"]
	var gratis: bool = alt.size() > 0 and alt[0].has("gratis")
	if ctx.has("carta") and not gratis and not Dati.carta(ctx["carta"]).get("gratis", false):
		s["azione_fatta"] = true
	_spingi(alt, ctx)

func _r_brucia(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][richiesta_giocatore_ultimo()]
	g["mano"].erase(o["carta"])
	g["gioco"].append(o["carta"])

var _ultimo_g := 0
func richiesta_giocatore_ultimo() -> int:
	return _ultimo_g

func _r_scambio(d: Dictionary, o: Dictionary) -> void:
	if o["id"] != "si":
		return
	var gi: int = d["ctx"].get("g", s["turno"])
	_paga(s["giocatori"][gi], d["p"]["scambio"]["paga"])
	_spingi(d["p"]["scambio"]["poi"], d["ctx"])

func _r_migliora(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if o["id"] == "tf":
		g["risorse"]["tavoletta"] -= 1
		g["risorse"]["freccia"] += 1
		_normalizza_oscure(g)
	elif o["id"] == "fg":
		g["risorse"]["freccia"] -= 1
		g["risorse"]["gioiello"] += 1

func _chiedi_esilio(gi: int, n: int, ctx: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	for uid in g["mano"]:
		opz.append({"id": "c:" + uid, "testo": "%s (dalla mano)" % nome_carta(uid), "carta": uid})
	for uid in g["gioco"]:
		if uid != ctx.get("carta", ""):
			opz.append({"id": "c:" + uid, "testo": "%s (dall'area di gioco)" % nome_carta(uid), "carta": uid})
	if g["tessere_paura"] > 0:
		opz.append({"id": "tessera", "testo": "Tessera Paura"})
	if opz.size() > 0:
		opz.append({"id": "no", "testo": "Non esiliare"})
		_chiedi(gi, "Puoi esiliare una carta", opz, "esilio", {"n": n, "ctx": ctx})

func _r_esilio(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var gi: int = d["ctx"].get("g", s["turno"])
	var g: Dictionary = s["giocatori"][gi]
	if o["id"] == "tessera":
		g["tessere_paura"] -= 1
	else:
		_esilia(g, o["carta"])
	if int(d["n"]) > 1:
		_chiedi_esilio(gi, int(d["n"]) - 1, d["ctx"])

func _chiedi_ricarica(gi: int, n: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	for k in g["assistenti"].size():
		if g["assistenti"][k]["stanco"]:
			opz.append({"id": "%d" % k, "testo": "Ricarica %s" % Dati.per_id("assistenti", g["assistenti"][k]["id"])["nome"], "indice": k})
	if opz.size() > 0:
		opz.append({"id": "no", "testo": "Nessuno"})
		_chiedi(gi, "Ricarica un assistente", opz, "ricarica", {"n": n})

func _r_ricarica(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	g["assistenti"][int(o["indice"])]["stanco"] = false
	if int(d["n"]) > 1:
		_chiedi_ricarica(_ultimo_g, int(d["n"]) - 1)

func _r_scava_effetto(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var q: Dictionary = d["q"]
	if o["tipo"] == "scava":
		_azione_scava(_ultimo_g, o["sito"], q.get("sconto", []), {"gratis": q.get("gratis", false), "attiva_due": q.get("attiva_due", false), "senza_attivare": q.get("senza_attivare", false)})
	else:
		_azione_scopri(_ultimo_g, o["sito"], q.get("sconto", []), q.get("sconto_scoperta", {}))

func _chiedi_attiva(gi: int, q: Dictionary, quanti: int, fatti: Array) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	for sid in s["siti"]:
		var si: Dictionary = s["siti"][sid]
		if not si["scoperto"] or fatti.has(sid):
			continue
		var liv: String = q.get("livello", "qualsiasi")
		if q.has("livelli"):
			if not q["livelli"].has(str(si["livello"])):
				continue
		elif liv != "qualsiasi" and str(si["livello"]) != liv.replace("campo", "0"):
			continue
		if q.has("siti") and not q["siti"].has(sid):
			continue
		if q.get("altrui", false) and not si["spazi"].any(func(x): return int(x) >= 0 and int(x) != gi):
			continue
		if q.get("con_guardiano", false) and si["guardiano"] == "":
			continue
		if q.get("libero", false) and sito_occupato(sid):
			continue
		if q.get("occupato", false) and not sito_occupato(sid):
			continue
		if q.get("mio", false) and not si["spazi"].has(gi):
			continue
		if q.has("paga_se_liv2") and si["livello"] == 2 and not ha_risorse(g, q["paga_se_liv2"]):
			continue
		opz.append({"id": "sito:" + sid, "testo": "Attiva il sito %s" % nome_sito(sid), "sito": sid})
	if opz.size() > 0:
		if q.get("facoltativo", false) or fatti.size() > 0:
			opz.append({"id": "no", "testo": "Nessuno"})
		_chiedi(gi, "Attiva un sito", opz, "attiva", {"q": q, "quanti": quanti, "fatti": fatti})

func _r_attiva(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var gi := _ultimo_g
	var q: Dictionary = d["q"]
	var sid: String = o["sito"]
	s["ultimo_attivato"] = sid
	if q.has("paga_se_liv2") and s["siti"][sid]["livello"] == 2:
		_paga(s["giocatori"][gi], q["paga_se_liv2"])
	var fatti: Array = d["fatti"] + [sid]
	if int(d["quanti"]) > fatti.size():
		_spingi([{"_chiedi_attiva_altro": {"q": q, "quanti": d["quanti"], "fatti": fatti}}], {"g": gi})
	_spingi(effetto_sito_per(s["giocatori"][gi], sid), {"g": gi})

func _chiedi_ricolloca(gi: int, q: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	for k in g["archeologi"].size():
		var da = g["archeologi"][k]
		if da == null or da == "specialista":
			continue
		var liv_da: String = q.get("da", "qualsiasi")
		if liv_da != "qualsiasi" and str(s["siti"][da]["livello"]) != liv_da.replace("campo", "0"):
			continue
		for sid in s["siti"]:
			var si: Dictionary = s["siti"][sid]
			if sid == da or not si["scoperto"] or spazio_libero(sid) < 0:
				continue
			var ok := false
			for a in q.get("a", ["campo"]):
				if str(si["livello"]) == str(a).replace("campo", "0"):
					ok = true
			if ok:
				opz.append({"id": "%d:%s" % [k, sid], "testo": "Dal sito %s al sito %s" % [nome_sito(da), nome_sito(sid)], "sito": sid, "da": da, "indice": k})
	if opz.size() > 0:
		opz.append({"id": "no", "testo": "Nessuna"})
		_chiedi(gi, "Ricolloca un archeologo", opz, "ricolloca", {"q": q})

func _r_ricolloca(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var gi := _ultimo_g
	var g: Dictionary = s["giocatori"][gi]
	var da: String = o["da"]
	var j: int = s["siti"][da]["spazi"].find(gi)
	s["siti"][da]["spazi"][j] = -1
	var k := spazio_libero(o["sito"])
	s["siti"][o["sito"]]["spazi"][k] = gi
	g["archeologi"][int(o["indice"])] = o["sito"]
	_spingi([{"_oscuro": o["sito"]}], {"g": gi})
	if d["q"].get("attiva", false):
		_spingi(effetto_sito(o["sito"]), {"g": gi})

func _r_ritira(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var gi := _ultimo_g
	var g: Dictionary = s["giocatori"][gi]
	var sid: String = o["sito"]
	var j: int = s["siti"][sid]["spazi"].find(gi)
	s["siti"][sid]["spazi"][j] = -1
	g["archeologi"][int(o["id"])] = null

func _r_compra_effetto(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	_azione_compra(_ultimo_g, o["carta"], o.get("sconto", {}), {"esilia_dopo": d["q"].get("esilia_dopo", false), "mano": d["q"].get("mano", false)})

func _r_ottieni(d: Dictionary, o: Dictionary) -> void:
	var q: Dictionary = d["q"]
	var uid: String = o["carta"]
	if Dati.carta(uid)["tipo"] == "artefatto":
		_azione_compra(_ultimo_g, uid, {}, {"gratis": true})
	else:
		_azione_compra(_ultimo_g, uid, {}, {"gratis": true, "dove": q.get("dove", "fondo")})

func _r_ricerca_effetto(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var q: Dictionary = d["q"]
	s["ultimo_seg"] = o["segnalino"]
	_azione_ricerca(_ultimo_g, o["segnalino"], int(o["casella"]), q.get("sconto", {}), q.get("gratis", false), q.get("sconto_alt", []), int(o.get("ponte", 0)))

func _r_sconfiggi_effetto(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	_azione_sconfiggi(_ultimo_g, o["sito"], true, d["q"].get("dono_usato", false))

func _scopri_sito(gi: int, sid: String) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var si: Dictionary = s["siti"][sid]
	si["scoperto"] = true
	si["scopritore"] = gi
	var effetto_idolo := []
	for k in si["idoli"].size():
		var iid: String = si["idoli"][k]
		if iid == "":
			continue
		g["idoli"].append(iid)
		if k == 0:
			effetto_idolo = Dati.per_id("idoli", iid)["effetto"]
	si["idoli"] = []
	_log("%s scopre un nuovo sito!" % g["nome"])
	# ordine: idolo, sito, guardiano (la coda è una pila: si spinge al contrario)
	_spingi([{"_metti_guardiano": sid}], {"g": gi})
	_spingi([{"_oscuro": sid}], {"g": gi})
	_spingi([{"_tessera_sito": sid}], {"g": gi})
	if g["flag"].get("vista_interiore", false) and effetto_idolo.size() > 0:
		_chiedi(gi, "Vista Interiore: esili una carta invece dell'effetto dell'idolo?",
			[{"id": "esilia", "testo": "Esilia una carta"}, {"id": "idolo", "testo": "Usa l'effetto dell'idolo: " + testo_effetto(effetto_idolo)}], "vista", {"effetto": effetto_idolo})
	else:
		_spingi(effetto_idolo, {"g": gi})

func _chiedi_assistente_rifornimento(gi: int, lato: String, quanti: int, usati: Array) -> void:
	var opz := []
	for k in 3:
		if s["assistenti"][k].size() > 0 and not usati.has(k):
			var a := Dati.per_id("assistenti", s["assistenti"][k][0])
			opz.append({"id": "%d" % k, "testo": "%s: %s" % [a["nome"], testo_effetto(a[lato])], "pila": k})
	if opz.size() > 0:
		if usati.size() > 0:
			opz.append({"id": "no", "testo": "Basta così"})
		_chiedi(gi, "Usa l'effetto di un assistente della plancia rifornimento", opz, "assistente_rif", {"lato": lato, "quanti": quanti, "usati": usati})

func _r_assistente_rif(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var gi := _ultimo_g
	var k: int = int(o["pila"])
	var a := Dati.per_id("assistenti", s["assistenti"][k][0])
	var usati: Array = d["usati"] + [k]
	if usati.size() < int(d["quanti"]):
		_spingi([{"_assistente_rif_altro": {"lato": d["lato"], "quanti": d["quanti"], "usati": usati}}], {"g": gi})
	_spingi(a[d["lato"]], {"g": gi})

func _r_ass_riserva(d: Dictionary, o: Dictionary) -> void:
	var k: int = int(o["pila"])
	var a := Dati.per_id("assistenti", s["assistenti"][k][0])
	_spingi(a["oro" if d.get("oro", false) else "argento"] + ([] if d.get("resta", false) else [{"_in_fondo_riserva": k}]), {"g": _ultimo_g})

func _riga_sito(sid: String) -> int:
	var si: Dictionary = s["siti"][sid]
	if si["livello"] == 0:
		return 0
	return int(dati_sito(sid).get("riga", 1 if si["livello"] == 1 else 3))

func _r_paura_in_mano(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		var g: Dictionary = s["giocatori"][_ultimo_g]
		g["gioco"].erase(o["carta"])
		g["mano"].append(o["carta"])

func _r_spendi_dono(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		s["giocatori"][_ultimo_g]["guardiani"][int(d["k"])]["usato"] = true
		_spingi(d["poi"], {"g": _ultimo_g})

func _r_togli_idolo(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	g["slot"][int(o["id"])] = null
	g["idoli_tolti"] = int(g.get("idoli_tolti", 0)) + 1
	_spingi(d["poi"], {"g": _ultimo_g})

func _r_incenso(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if o["id"] == "b":
		_esilia(g, d["carta"])
		_spingi([{"pesca": 1}, {"assistente_rifornimento": {"lato": "oro", "quanti": 1}}], {"g": _ultimo_g})
	else:
		_spingi([{"pesca": 1}, {"assistente_rifornimento": {"lato": "argento", "quanti": 1}}], {"g": _ultimo_g})

func _r_termometro(_d: Dictionary, o: Dictionary) -> void:
	var eff: Array = {"0": [{"pesca": 1}], "3": [{"g": {"bussola": 1}}, {"migliora": 1}], "8": [{"g": {"bussola": 2}}, {"migliora": 1}]}[o["id"]]
	_spingi(eff, {"g": _ultimo_g})

func _r_pentola(_d: Dictionary, o: Dictionary) -> void:
	_spingi(Dati.per_id("assistenti", o["ass"])["oro"], {"g": _ultimo_g})

func _r_pietre_passaggio(_d: Dictionary, o: Dictionary) -> void:
	var a: String = str(o["id"]).get_slice(":", 0)
	var b: String = str(o["id"]).get_slice(":", 1)
	var t: String = s["siti"][a]["tessera"]
	s["siti"][a]["tessera"] = s["siti"][b]["tessera"]
	s["siti"][b]["tessera"] = t
	_log("Le tessere dei siti %s e %s si scambiano di posto." % [nome_sito(a), nome_sito(b)])
	_spingi([{"attiva": {"siti": [a, b]}}], {"g": _ultimo_g})

func _r_tessera_2(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	s["tempio"]["pile"][int(o["id"])] -= 1
	g["templi"].append(2)
	_log("%s prende una tessera tempio da 2 punti." % g["nome"])

func _r_se_dalla_mano(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		_esilia(s["giocatori"][_ultimo_g], d["carta"])
		_spingi(d["poi"], {"g": _ultimo_g})

func _r_dono_tavoletta(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if o["id"] == "tav":
		_guadagna(g, {"tavoletta": 1})
		return
	g["flag"]["dono_tavoletta"] = false
	_usa_dono(_ultimo_g, int(d["k"]))
	g["guardiani"][int(d["k"])]["usato"] = true
	g["flag"]["dono_tavoletta"] = true

func _r_ramo_sacro(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var gg: Dictionary = g["guardiani"][int(o["id"])]
	gg["usato"] = true
	var costo: Dictionary = Dati.per_id("guardiani", gg["id"])["costo"]
	var ris := {}
	var passi := []
	for k in costo:
		if RISORSE.has(k):
			ris[k] = int(costo[k])
		elif k == "viaggio":
			ris["bussola"] = int(ris.get("bussola", 0)) + costo[k].size()
		elif k == "brucia":
			passi.append({"pesca": 1})
	_guadagna(g, ris)
	_log("%s ottiene il costo del guardiano: %s." % [g["nome"], testo_ris(ris)])
	_spingi(passi, {"g": _ultimo_g})

func _r_calendario_pietra(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		var g: Dictionary = s["giocatori"][_ultimo_g]
		g["carta_extra"] = int(g.get("carta_extra", 0)) + 1
		g["passato"] = true
		_log("%s passa e inizierà il prossimo round con una carta in più." % g["nome"])
		termina_turno_dopo()

## Statuetta Oscura: guarda il mazzo, tieni fino a 2 carte (non Paure), le altre in gioco; le Paure restano nel mazzo.
func _chiedi_statuetta(gi: int, prese: Array) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	if prese.size() < 2:
		for u in g["mazzo"]:
			if Dati.carta(u).get("tipo", "") != "paura" and not prese.has(u):
				opz.append({"id": u, "testo": "Tieni %s" % Dati.carta(u)["nome"], "carta": u})
	opz.append({"id": "fine", "testo": "Basta così"})
	_chiedi(gi, "Statuetta Oscura: scegli fino a 2 carte del mazzo da tenere in mano", opz, "statuetta", {"prese": prese})

func _r_statuetta(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var prese: Array = d["prese"].duplicate()
	if o["id"] != "fine":
		prese.append(o["id"])
		if prese.size() < 2:
			_chiedi_statuetta(_ultimo_g, prese)
			return
	var resto := []
	for u in g["mazzo"]:
		if prese.has(u):
			g["mano"].append(u)
		elif Dati.carta(u).get("tipo", "") == "paura":
			resto.append(u)
		else:
			g["gioco"].append(u)
	_mescola(resto)
	g["mazzo"] = resto
	g["fondo"] = 0
	_log("%s guarda il mazzo con la Statuetta Oscura." % g["nome"])

func _r_in_cima(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	g["gioco"].erase(o["carta"])
	g["mazzo"].push_front(o["carta"])
	_log("%s rimette %s in cima al mazzo." % [g["nome"], Dati.carta(o["carta"])["nome"]])

func _r_usa_idolo(_d: Dictionary, o: Dictionary) -> void:
	_spingi(Dati.per_id("idoli", o["idolo"])["effetto"], {"g": _ultimo_g})

func _r_riscatta(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	s["soccorso"].erase(o["soccorso"])
	g["assistenti"].append({"id": o["soccorso"], "oro": false, "stanco": true})
	_log("%s soccorre %s." % [g["nome"], Dati.per_id("assistenti", o["soccorso"])["nome"]])

func _r_eruzione(_d: Dictionary, o: Dictionary) -> void:
	_spingi(effetto_sito(o["sito"]) + [{"_erutta": o["sito"]}], {"g": _ultimo_g})

func _erutta(sid: String) -> void:
	var si: Dictionary = s["siti"][sid]
	si["scoperto"] = false
	si["tessera"] = ""
	si["guardiano"] = ""
	si.erase("scopritore")
	si["idoli"] = [s["idoli_avanzati"].pop_back() if s["idoli_avanzati"].size() > 0 else ""]
	_log("Eruzione! Il sito %s scompare sotto la lava." % nome_sito(sid))

func _chiedi_nuovo_assistente(gi: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	if n_assistenti(g) >= 2:
		return
	var opz := []
	for k in 3:
		if s["assistenti"][k].size() > 0:
			var a := Dati.per_id("assistenti", s["assistenti"][k][0])
			opz.append({"id": "%d" % k, "testo": "%s (argento: %s)" % [a["nome"], testo_effetto(a["argento"])], "pila": k})
	if opz.size() > 0:
		_chiedi(gi, "Prendi un assistente", opz, "nuovo_assistente")

func _r_nuovo_assistente(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var id: String = s["assistenti"][int(o["pila"])].pop_front()
	g["assistenti"].append({"id": id, "oro": false, "stanco": false})
	_log("%s prende l'assistente %s." % [g["nome"], Dati.per_id("assistenti", id)["nome"]])

func _chiedi_migliora_assistente(gi: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	for k in g["assistenti"].size():
		if not g["assistenti"][k]["oro"]:
			var a := Dati.per_id("assistenti", g["assistenti"][k]["id"])
			opz.append({"id": "%d" % k, "testo": "Migliora %s (oro: %s)" % [a["nome"], testo_effetto(a["oro"])], "indice": k})
	if opz.size() > 0:
		_chiedi(gi, "Migliora un assistente al lato oro", opz, "migliora_assistente")

func _r_migliora_assistente(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var a: Dictionary = g["assistenti"][int(o["indice"])]
	a["oro"] = true
	a["stanco"] = false

# --------------------------------------------------------------------- effetti speciali
func _speciale(p: Dictionary, ctx: Dictionary, gi: int, g: Dictionary) -> String:
	match p["speciale"]:
		"assistente_nuovo_o_oro":
			var oro: bool = g["assistenti"].any(func(a): return not a["oro"])
			var nuovo: bool = n_assistenti(g) < 2 and s["assistenti"].any(func(x): return x.size() > 0)
			if nuovo and oro:
				_spingi([{"o": [[{"assistente_nuovo": 1}], [{"migliora_assistente": 1}]]}], {"g": gi})
			elif nuovo:
				_spingi([{"assistente_nuovo": 1}], {"g": gi})
			elif oro:
				_spingi([{"migliora_assistente": 1}], {"g": gi})
		"assistente_della_riserva":
			var opz := []
			for k in 3:
				if s["assistenti"][k].size() > 0:
					var a := Dati.per_id("assistenti", s["assistenti"][k][0])
					opz.append({"id": "%d" % k, "testo": "%s: %s" % [a["nome"], testo_effetto(a["oro" if p.get("oro", false) else "argento"])], "pila": k})
			if opz.size() > 0:
				_chiedi(gi, "Usa il lato %s di un assistente da reclutare%s" % ["oro" if p.get("oro", false) else "argento", "" if p.get("resta", false) else " (poi va in fondo alla sua pila)"],
					opz, "ass_riserva", {"oro": p.get("oro", false), "resta": p.get("resta", false)})
		"esilia_questa":
			var uid: String = str(ctx.get("carta", ""))
			if uid != "" and (g["gioco"].has(uid) or g["mano"].has(uid)):
				_esilia(g, uid)
				_spingi(p["poi"], {"g": gi})
		"se_dalla_mano":
			var uid: String = str(ctx.get("carta", ""))
			if uid != "" and g["gioco"].has(uid):
				if p.get("con_esilio", false):
					_chiedi(gi, "Esili %s per: %s?" % [Dati.carta(uid)["nome"], testo_effetto(p["poi"])], [{"id": "si", "testo": "Sì"}, {"id": "no", "testo": "No"}], "se_dalla_mano", {"carta": uid, "poi": p["poi"]})
				else:
					_spingi(p["poi"], {"g": gi})
		"kutil":
			var r: int = int(g["quaderno"]["r"])
			var n: int = 3 if r >= 5 else (2 if r >= 3 else (1 if r >= 1 else 0))
			if n > 0:
				_spingi([{"speciale": "due_diverse", "opzioni": [[{"pesca": 1}], [{"esilia": 1}], [{"g": {"bussola": 1}}]], "quante": n}], ctx)
		"carro":
			var n: int = 1 + mini(3, g["guardiani"].size())
			_spingi([{"speciale": "due_diverse", "opzioni": [[{"speciale": "ricarica_dono"}], [{"esilia": 1}], [{"g": {"moneta": 1}}], [{"g": {"bussola": 1}}]], "quante": mini(4, n)}], ctx)
		"bonus_viaggio_sito":
			for sid in siti_occupati_da(gi):
				if costo_spazio(sid, s["siti"][sid]["spazi"].find(gi)).has(p["mezzo"]):
					_guadagna(g, {"bussola": 1})
					_log("%s guadagna 1 bussola in più." % g["nome"])
					break
		"flag":
			g["flag"][p["nome"]] = p.get("valore", true)
		"premio_segnalino":
			var chiave: String = "premi_" + str(p["seg"])
			var d: Dictionary = g["flag"].get(chiave, {})
			for k in p["ris"]:
				d[k] = int(d.get(k, 0)) + int(p["ris"][k])
			g["flag"][chiave] = d
		"migliora_per_idoli":
			var n := 0
			for x in g["slot"]:
				if x != null:
					n += 1
			for i in n:
				_spingi([{"migliora": 1}], {"g": gi})
		"mantello_crepuscolo":
			if g["mano"].is_empty():
				_pesca(g, 2)
			else:
				_guadagna(g, {"gioiello": 1})
		"benedizione":
			if g["guardiani"].any(func(x): return not x["usato"]):
				_guadagna(g, {"gioiello": 1})
			else:
				_spingi([{"g": {"freccia": 1}}, {"speciale": "ricarica_dono"}], {"g": gi})
		"ramo_sacro":
			var opz := []
			for k in g["guardiani"].size():
				if not g["guardiani"][k]["usato"]:
					opz.append({"id": "%d" % k, "testo": "Gira il dono del guardiano e ottieni il suo costo"})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "No"})
				_chiedi(gi, "Ramo Sacro", opz, "ramo_sacro")
		"calendario_pietra":
			_chiedi(gi, "Vuoi passare per iniziare il prossimo round con una carta in più?", [{"id": "si", "testo": "Sì, passo"}, {"id": "no", "testo": "No"}], "calendario_pietra")
		"statuetta_oscura":
			_chiedi_statuetta(gi, [])
		"campo_vicino":
			var ult: String = str(s.get("ultimo_piazzato", ""))
			if ult.begins_with("c"):
				var n: int = int(ult.substr(1))
				var vicini := []
				for x in [n - 1, n + 1]:
					if s["siti"].has("c%d" % x):
						vicini.append("c%d" % x)
				if vicini.size() > 0:
					_spingi([{"attiva": {"siti": vicini, "facoltativo": true}}], {"g": gi})
		"tessera_tempio_2":
			var tab_t: Dictionary = Dati.tabellone(s["lato"])["tempio"]
			var opz := []
			for pi in tab_t["pile"].size():
				if int(tab_t["pile"][pi]["punti"]) == 2 and int(s["tempio"]["pile"][pi]) > 0:
					opz.append({"id": "%d" % pi, "testo": "Tessera tempio da 2 punti (pila %d)" % (pi + 1)})
			if opz.size() > 0:
				_chiedi(gi, "Prendi gratis una tessera tempio da 2 punti", opz, "tessera_2")
		"azione_extra":
			s["azione_fatta"] = false
			_log("%s può fare un'altra azione principale." % g["nome"])
		"calendario":
			var c := Dati.carta(str(ctx.get("carta", "")))
			var pr: Array = c.get("per_round", [])
			if pr.size() >= int(s["round"]):
				_spingi(pr[int(s["round"]) - 1], {"g": gi})
		"balestra":
			var n := 0
			for sid in siti_occupati_da(gi):
				if s["siti"][sid]["guardiano"] != "":
					n += 1
			n = mini(3, n + g["guardiani"].size())
			for i in n:
				_spingi([{"o": [[{"esilia": 1}], [{"g": {"bussola": 1}}]]}], {"g": gi})
		"calco":
			g["flag"]["calco"] = true
		"aereo_moneta":
			g["flag"]["aereo_moneta"] = true
		"frecce_quaderno":
			g["flag"]["frecce_quaderno"] = int(g["flag"].get("frecce_quaderno", 0)) + 1
		"dopo_ricerca":
			_spingi(p["lente"] if str(s.get("ultimo_seg", "")) == "lente" else p["altro"], {"g": gi})
		"lutto":
			var n := 0
			for u in g["mano"] + g["gioco"]:
				if Dati.carta(u).get("tipo", "") == "paura":
					n += 1
			for i in mini(3, n):
				_spingi(p["per"], {"g": gi})
		"paura_in_mano":
			var pp: Array = g["gioco"].filter(func(u): return Dati.carta(u).get("tipo", "") == "paura")
			if pp.size() > 0:
				_chiedi(gi, "Vuoi riprendere in mano una Paura dalla tua area di gioco?", [{"id": "si", "testo": "Sì", "carta": pp[0]}, {"id": "no", "testo": "No"}], "paura_in_mano")
		"spendi_dono":
			var k := -1
			for i in g["guardiani"].size():
				if not g["guardiani"][i]["usato"]:
					k = i
			if k >= 0:
				_chiedi(gi, "Giri a faccia in giù il dono di un guardiano per: %s?" % testo_effetto(p["poi"]), [{"id": "si", "testo": "Sì"}, {"id": "no", "testo": "No"}], "spendi_dono", {"k": k, "poi": p["poi"]})
		"togli_idolo":
			var opz := []
			for k in g["slot"].size():
				if g["slot"][k] != null:
					opz.append({"id": "%d" % k, "testo": "Togli dal gioco l'idolo dello spazio %d" % (k + 1)})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "No"})
				_chiedi(gi, "Togli dal gioco un idolo dai tuoi spazi per: %s" % testo_effetto(p["poi"]), opz, "togli_idolo", {"poi": p["poi"]})
		"rubino_puro":
			if not g["gioco"].any(func(u): return Dati.carta(u).get("tipo", "") == "paura"):
				_guadagna(g, {"gioiello": 1})
				_log("%s guadagna 1 gioiello." % g["nome"])
		"incenso":
			var uid: String = str(ctx.get("carta", ""))
			var opz := [{"id": "a", "testo": "Pesca 1 carta e usa il lato argento di un assistente della riserva"}]
			if uid != "" and g["gioco"].has(uid):
				opz.append({"id": "b", "testo": "Esilia questa carta: pesca 1 carta e usa il lato oro di un assistente della riserva"})
			_chiedi(gi, "Incenso rituale", opz, "incenso", {"carta": uid})
		"termometro":
			var n: int = g["gioco"].size() - 1
			var opz := [{"id": "0", "testo": "Pesca 1 carta"}]
			if n >= 3:
				opz.append({"id": "3", "testo": "1 bussola e migliora una risorsa"})
			if n >= 8:
				opz.append({"id": "8", "testo": "2 bussole e migliora una risorsa"})
			_chiedi(gi, "Termometro (%d altre carte in gioco)" % n, opz, "termometro")
		"pentola":
			var opz := []
			for j in s["n"]:
				for a in s["giocatori"][j]["assistenti"]:
					var da := Dati.per_id("assistenti", a["id"])
					opz.append({"id": "%d:%s" % [j, a["id"]], "testo": "%s di %s: %s" % [da["nome"], s["giocatori"][j]["nome"], testo_effetto(da["oro"])], "ass": a["id"]})
			if opz.size() > 0:
				_chiedi(gi, "Usa il lato oro di un assistente tuo o di un avversario", opz, "pentola")
		"scala_corda":
			var righe := []
			for sid in siti_occupati_da(gi):
				righe.append(_riga_sito(sid) + 1)
			var lista := []
			for sid in s["siti"]:
				if s["siti"][sid]["scoperto"] and righe.has(_riga_sito(sid)):
					lista.append(sid)
			if lista.size() > 0:
				_spingi([{"attiva": {"siti": lista}}, {"_scala_paura": true}], {"g": gi})
		"pietre_passaggio":
			var l1 := []
			for sid in s["siti"]:
				if s["siti"][sid]["livello"] == 1 and s["siti"][sid]["scoperto"]:
					l1.append(sid)
			if l1.size() >= 2:
				var opz := []
				for a in l1.size():
					for b in range(a + 1, l1.size()):
						opz.append({"id": "%s:%s" % [l1[a], l1[b]], "testo": "Scambia %s e %s" % [nome_sito(l1[a]), nome_sito(l1[b])]})
				_chiedi(gi, "Scambia due tessere sito di livello I, poi attivane una", opz, "pietre_passaggio")
		"ingranaggio":
			_ingranaggio(gi, str(p.get("tipo", "argento")))
		"_tessera_tempio":
			_prendi_tessera_tempio(gi, int(p["pila"]))
		"_paga_viaggio_ricerca":
			_avvia_pagamento(gi, p["viaggio"], p["poi"], {"g": gi}, "Viaggio sul percorso di ricerca")
		"_esilia_artefatto":
			var arts := artefatti_esiliabili(g)
			if arts.size() == 1:
				_esilia(g, arts[0])
				_log("%s esilia %s per aprire la porta." % [g["nome"], nome_carta(arts[0])])
				_spingi(p["poi"], {"g": gi})
			elif arts.size() > 1:
				var opz := []
				for u in arts:
					opz.append({"id": "c:" + u, "testo": "Esilia %s" % nome_carta(u), "carta": u})
				_chiedi(gi, "Esilia un artefatto per aprire la porta", opz, "esilia_artefatto_ric", {"poi": p["poi"]})
		"camera_idolo":
			var rk := str(int(p["riga"]))
			var cam: Array = Dati.tabellone(s["lato"])["ricerca"][int(p["riga"]) - 1]["camera"]
			var opz := []
			if g["idoli"].size() > 0:
				for k in cam.size():
					if int(s["camere"][rk][k]) < 0:
						opz.append({"id": "%d" % k, "testo": "Offri un idolo nella camera: %s" % testo_effetto(cam[k]["effetto"])})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "Non offrire idoli"})
				_chiedi(gi, "Camera degli idoli: offri uno dei tuoi idoli per una ricompensa", opz, "camera_idolo", {"riga": rk})
		"pila_idoli":
			var rk := str(int(p["riga"]))
			var pila: Array = s["pile_idoli"].get(rk, [])
			if pila.size() > 0:
				var opz := []
				for id in pila:
					opz.append({"id": id, "testo": "Prendi l'idolo: %s" % testo_effetto(Dati.per_id("idoli", id)["effetto"])})
				_chiedi(gi, "Pila degli idoli: scegline uno", opz, "pila_idoli", {"riga": rk})
		"sito_nascosto":
			if s["sito_nascosto"].size() > 0:
				var opz := []
				for t in s["sito_nascosto"]:
					opz.append({"id": t, "testo": "Attiva il sito nascosto: %s" % testo_effetto(Dati.per_id("siti1", t)["effetto"])})
				_chiedi(gi, "Dietro la cascata: scegli un sito nascosto e attivalo", opz, "sito_nascosto")
		"_nuova_rotella":
			_chiedi_rotella(gi, p["coppia"], "")
		"lavoro_squadra":
			var opz := [{"id": "arg", "testo": "Ingranaggio d'argento: fai ruotare la macchina"}]
			if g["assistenti"].size() >= 3 and g["rotelle_squadra"].size() > 0 and g["macchina"]["oro"].has(null):
				opz.append({"id": "esilia", "testo": "Esilia questa carta per aggiungere una rotella d'oro della coppia di riserva"})
			if opz.size() == 1:
				_ingranaggio(gi, "argento")
			else:
				_chiedi(gi, "Lavoro di Squadra", opz, "lavoro_squadra", {"carta": str(ctx.get("carta", ""))})
		"inchiesta":
			if int(g["speciali"]) > 0 and puo_pagare_viaggio(g, ["aereo"]):
				_chiedi(gi, "Paghi un Aereo per scrivere un articolo di approfondimento?", [{"id": "si", "testo": "Sì, scrivi un articolo di approfondimento (%d rimasti)" % g["speciali"]}, {"id": "no", "testo": "No"}], "inchiesta")
		"_scrivi_speciale":
			g["speciali"] -= 1
			g["articoli"] += 1
			g["scritti"] += 1
			_log("%s scrive un articolo di approfondimento." % g["nome"])
		"_scrivi_articolo":
			s["articoli"].erase(p["sito"])
			g["articoli"] += 1
			g["scritti"] += 1
			_log("%s scrive l'articolo del sito %s." % [g["nome"], nome_sito(p["sito"])])
		"intervista":
			var opz := []
			for k in 3:
				if s["assistenti"][k].size() >= 2:
					opz.append({"id": "%d" % k, "testo": "Metti in fondo alla pila %s" % Dati.per_id("assistenti", s["assistenti"][k][0])["nome"], "pila": k})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "Nessuno"})
				_chiedi(gi, "Intervista: sposta un assistente in fondo alla sua pila", opz, "intervista")
		"usa_idolo_scoperto":
			var opz := []
			for sid in s["siti"]:
				var si: Dictionary = s["siti"][sid]
				if si["livello"] > 0 and not si["scoperto"] and si["idoli"].size() > 0 and str(si["idoli"][0]) != "":
					var id: String = si["idoli"][0]
					if not opz.any(func(x): return x["idolo"] == id):
						opz.append({"id": id, "testo": "Idolo al sito %s: %s" % [nome_sito(sid), testo_effetto(Dati.per_id("idoli", id)["effetto"])], "idolo": id})
			if opz.size() > 0:
				_chiedi(gi, "Usa l'effetto di un idolo scoperto sul tabellone", opz, "usa_idolo")
		"riscatta_assistente":
			var opz := []
			if n_assistenti(g) < 2:
				for id in s["soccorso"]:
					var a := Dati.per_id("assistenti", id)
					opz.append({"id": id, "testo": "%s: %s" % [a["nome"], testo_effetto(a["argento"])], "soccorso": id})
			if opz.size() > 0:
				_chiedi(gi, "Soccorri un assistente: si unisce a te, ma riposa fino al prossimo round", opz, "riscatta")
		"artefatto_ricerca":
			var uid: String = s["artefatto_ricerca"]
			if uid != "":
				_chiedi(gi, "Vuoi usare l'effetto di %s, l'artefatto custodito sul percorso?" % Dati.carta(uid)["nome"],
					[{"id": "si", "testo": "Sì, usa l'effetto", "carta": uid}, {"id": "no", "testo": "No"}], "effetto_artefatto", {"carta": uid})
		"eruzione":
			var opz := []
			for sid in s["siti"]:
				var si: Dictionary = s["siti"][sid]
				if si["livello"] == 1 and si["scoperto"] and not sito_occupato(sid):
					opz.append({"id": "sito:" + sid, "testo": "Attiva e distruggi il sito %s" % nome_sito(sid), "sito": sid})
			if opz.size() > 0:
				_chiedi(gi, "Eruzione vulcanica: attiva un sito libero di livello I, poi la lava lo cancella", opz, "eruzione")
		"due_diverse":
			var opz := []
			for i in p["opzioni"].size():
				if _alternativa_possibile(g, p["opzioni"][i]):
					opz.append({"id": "%d" % i, "testo": testo_effetto(p["opzioni"][i])})
			_chiedi(gi, "Scegli la prima di due opzioni diverse", opz, "due_diverse", {"p": p, "ctx": ctx, "fatte": []})
		"libera_slot_idolo":
			var opz := []
			for k in g["slot"].size():
				if g["slot"][k] != null:
					opz.append({"id": "%d" % k, "testo": "Libera lo spazio %d" % (k + 1)})
			if opz.size() > 0:
				_chiedi(gi, "Riporta un idolo alle casse dei rifornimenti", opz, "libera_slot")
		"piedistallo":
			var opz := []
			for k in g["slot"].size():
				if g["slot"][k] != null:
					opz.append({"id": "%d" % k, "testo": "Rimuovi l'idolo dello spazio %d per 3 monete" % (k + 1)})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "No"})
				_chiedi(gi, "Piedistallo", opz, "piedistallo")
		"martello_decorato":
			if s["fila"]["oggetti"].size() > 0:
				s["esilio"]["oggetti"].append(s["fila"]["oggetti"].pop_back())
			var opz := []
			for uid in s["esilio"]["oggetti"]:
				opz.append({"id": "c:" + uid, "testo": nome_carta(uid), "carta": uid})
			if opz.size() > 0:
				_chiedi(gi, "Prendi un oggetto dall'esilio (in fondo al mazzo)", opz, "dall_esilio")
		"orecchino_cristallo":
			var opz := []
			for n in range(1, 4):
				if g["mazzo"].size() >= n or n == 1:
					opz.append({"id": "%d" % n, "testo": "Pesca %d carte" % n})
			_chiedi(gi, "Orecchino di Cristallo: quante carte peschi?", opz, "orecchino", {"fondo": false})
		"orecchino_ossidiana":
			_chiedi(gi, "Orecchino di Ossidiana: quante carte peschi dal fondo?",
				[{"id": "1", "testo": "1 carta"}, {"id": "2", "testo": "2 carte"}], "orecchino", {"fondo": true})
		"tutto_aereo":
			g["flag"]["tutto_aereo"] = true
		"niente_paura_guardiani":
			g["flag"]["maschera"] = true
		"scambia_assistente":
			var opz := []
			for k in g["assistenti"].size():
				if Dati.per_id("assistenti", g["assistenti"][k]["id"]).get("fisso", false):
					continue
				for pk in 3:
					if s["assistenti"][pk].size() > 0:
						opz.append({"id": "%d:%d" % [k, pk], "testo": "%s con %s" % [Dati.per_id("assistenti", g["assistenti"][k]["id"])["nome"], Dati.per_id("assistenti", s["assistenti"][pk][0])["nome"]]})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "Nessuno scambio"})
				_chiedi(gi, "Scambia un assistente", opz, "scambia_assistente")
		"attiva_pila":
			var pila: String = "siti1" if p["livello"] == "1" else "siti2"
			if s["pile"][pila].size() > 0:
				var t: String = s["pile"][pila].back() if p.get("fondo", false) else s["pile"][pila].pop_front()
				if not p.get("fondo", false):
					s["pile"][pila].append(t)
				_spingi(Dati.per_id(pila, t)["effetto"], ctx)
		"corona_guardiano":
			var opz := []
			for da in siti_occupati_da(gi):
				if s["siti"][da]["guardiano"] == "":
					continue
				for sid in s["siti"]:
					var si: Dictionary = s["siti"][sid]
					if si["scoperto"] and si["livello"] <= 1 and not sito_occupato(sid) and si["guardiano"] == "":
						opz.append({"id": da + ">" + sid, "testo": "Sposta il guardiano dal sito %s al sito %s" % [nome_sito(da), nome_sito(sid)], "sito": sid, "da": da})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "Nessuno"})
				_chiedi(gi, "Corona del Guardiano", opz, "corona")
		"ricarica_dono":
			var opz := []
			for k in g["guardiani"].size():
				if g["guardiani"][k]["usato"]:
					opz.append({"id": "%d" % k, "testo": "Rendi di nuovo usabile un dono"})
			if opz.size() > 0:
				_chiedi(gi, "Ricarica il dono di un guardiano", opz, "ricarica_dono")
		"zanna_guardiano":
			for gg in g["guardiani"]:
				if not gg["usato"]:
					gg["usato"] = true
					_guadagna(g, {"moneta": 1, "gioiello": 1})
					break
		"effetto_slot_idolo":
			var opz := []
			var opzioni: Array = Dati.tessere()["slot_idolo"]["opzioni"]
			if p.get("blu", false):
				opzioni = opzioni + _dati_capo(g["capo"]).get("opzioni_blu", [])
			for i in opzioni.size():
				opz.append({"id": "%d" % i, "testo": testo_effetto(opzioni[i])})
			_chiedi(gi, "Scegli un effetto degli spazi idolo", opz, "effetto_slot", {"blu": p.get("blu", false)})
		"mantello_alba":
			if g["gioco"].size() <= 1:
				_pesca(g, 2)
			else:
				_guadagna(g, {"moneta": 3})
		"guadino":
			g["flag"]["guadino"] = true
		"cavalieri_divini":
			g["flag"]["cavalieri"] = true
		"setaccio":
			_chiedi(gi, "Setaccio: pesca e scarta?", [{"id": "si", "testo": "Pesca 1 carta e poi mettine in gioco una"}, {"id": "no", "testo": "No"}], "setaccio", {"volte": 2})
		"setaccio_ancora":
			_chiedi(gi, "Setaccio: pesca e scarta ancora?", [{"id": "si", "testo": "Pesca 1 carta e poi mettine in gioco una"}, {"id": "no", "testo": "No"}], "setaccio", {"volte": int(p.get("volte", 1))})
		"rune_indovino":
			var opz := []
			for j in s["n"]:
				if j == gi:
					continue
				for u in s["giocatori"][j]["mazzo"]:
					var cu := Dati.carta(u)
					if cu.get("tipo", "") == "paura" or cu.get("effetto", []).is_empty():
						continue
					if opz.any(func(x): return x["chiave"] == "%d:%s" % [j, cu["id"]]):
						continue
					opz.append({"id": "%d:%s" % [j, u], "chiave": "%d:%s" % [j, cu["id"]], "testo": "%s (mazzo di %s): %s" % [cu["nome"], s["giocatori"][j]["nome"], testo_effetto(cu["effetto"])]})
			if opz.size() > 0:
				_chiedi(gi, "Rune dell'Indovino: scegli una carta dal mazzo di un avversario e copiane l'effetto", opz, "rune_indovino")
		"esilia_dalla_fila", "esilia_sinistra_fila":
			var opz := []
			var tipo: String = p.get("tipo", "oggetto")
			if p["speciale"] == "esilia_sinistra_fila":
				if s["fila"]["oggetti"].size() > 0:
					var u: String = s["fila"]["oggetti"].back()
					opz.append({"id": "c:" + u, "testo": "Esilia %s" % nome_carta(u), "carta": u})
			else:
				for t in ["oggetti", "artefatti"]:
					if tipo == "qualsiasi" or t == tipo + "i" or (tipo == "oggetto" and t == "oggetti"):
						for u in s["fila"][t]:
							opz.append({"id": "c:" + u, "testo": "Esilia %s" % nome_carta(u), "carta": u})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "Nessuna"})
				_chiedi(gi, "Esilia una carta dalla fila", opz, "esilia_fila")
		"tabella":
			var n := 0
			match p["conta"]:
				"archeologi_piazzati": n = archeologi_piazzati(g)
				"guardiani_sconfitti": n = g["guardiani"].size()
				"rotelle_oro": n = rotelle_oro(g)
				"articoli_scritti": n = int(g.get("scritti", 0))
				"oggetti_in_gioco":
					for u in g["gioco"]:
						if Dati.carta(u)["tipo"] == "oggetto":
							n += 1
				"artefatti_in_gioco":
					for u in g["gioco"]:
						if Dati.carta(u)["tipo"] == "artefatto":
							n += 1
			var alt := []
			for riga in p["righe"]:
				if n >= int(riga[0]):
					alt.append(riga[1])
			if alt.size() == 1:
				_spingi(alt[0], ctx)
			elif alt.size() > 1:
				_spingi([{"o": alt}], ctx)
		"lente_portatile":
			var r: int = righe_lente(g)
			var n: int = 3 if r >= 7 else (2 if r >= 4 else (1 if r >= 2 else 0))
			if n > 0:
				_spingi([{"speciale": "due_diverse", "opzioni": [[{"pesca": 1}], [{"g": {"moneta": 1}}], [{"g": {"tavoletta": 1}}]], "quante": n}], ctx)
		"macchina_fotografica":
			var righe := []
			for sid in siti_occupati_da(gi):
				var d := dati_sito(sid)
				if d.has("riga"):
					righe.append(int(d["riga"]))
			var opz := []
			for sid in s["siti"]:
				var si: Dictionary = s["siti"][sid]
				if si["livello"] == 1 and si["scoperto"] and righe.has(int(dati_sito(sid).get("riga", 0))):
					opz.append({"id": "sito:" + sid, "testo": "Attiva il sito %s" % nome_sito(sid), "sito": sid})
			if opz.size() > 0:
				_chiedi(gi, "Macchina Fotografica: attiva un sito di livello I", opz, "attiva", {"q": {}, "quanti": 1, "fatti": []})
		"medaglione_amicizia":
			_spingi([{"assistente_nuovo": 1}, {"migliora_assistente": 1}], ctx)
		"verga_separazione":
			if g["mano"].size() > 0:
				_chiedi(gi, "Verga della Separazione: metti in gioco una carta per esiliarne una e guadagnare 1 moneta?",
					[{"id": "si", "testo": "Sì"}, {"id": "no", "testo": "No"}], "verga")
		"candeliere_rubino":
			var opz := [{"id": "a", "testo": "Esilia una carta e guadagna 1 moneta"}]
			if ctx.has("carta") and ctx.get("principale", false):
				opz.append({"id": "b", "testo": "Esilia il Candeliere per guadagnare 1 gioiello"})
			_chiedi(gi, "Candeliere di Rubino", opz, "candeliere", {"ctx": ctx})
		"paracadute":
			if ctx.has("carta"):
				_chiedi(gi, "Esili il Paracadute per scavare o scoprire con 2 Aerei di sconto?",
					[{"id": "si", "testo": "Sì"}, {"id": "no", "testo": "No"}], "paracadute", {"ctx": ctx})
		"pronto_soccorso":
			_chiedi(gi, "Kit di Pronto Soccorso", [{"id": "esilia", "testo": "Esilia fino a 2 delle prime 4 carte"}, {"id": "tieni", "testo": "Tieni 1 delle prime 4 carte"}], "pronto_soccorso")
		"cassetta_attrezzi":
			var opz := []
			for u in s["fila"]["oggetti"]:
				opz.append({"id": "c:" + u, "testo": "Usa %s" % nome_carta(u), "carta": u})
			if opz.size() > 0:
				_chiedi(gi, "Cassetta degli Attrezzi: usa l'effetto di un oggetto della fila", opz, "cassetta", {"ctx": ctx})
		"avanza_aquila":
			g["aquila"] = min(int(g.get("aquila", 0)) + 1, 5)
			_log("L'aquila di %s avanza." % g["nome"])
		"valigetta":
			for r in p["ris"]:
				g["valigetta"][r] = int(g["valigetta"].get(r, 0)) + int(p["ris"][r])
		"tracce":
			g["flag"]["tracce"] = true
		"ricognizione":
			g["flag"]["ricognizione"] = true
		"vista_interiore":
			g["flag"]["vista_interiore"] = true
		"rituale_esiliando":
			if ctx.has("carta") and g["gioco"].has(ctx["carta"]):
				g["gioco"].erase(ctx["carta"])
			_chiedi_rituale(gi, true)
		"rituale":
			_chiedi_rituale(gi, true)
		"spuntino_attiva_campo":
			if spuntini_disponibili(g) > 0 and ha_risorse(g, costo_spuntino(g)):
				_paga(g, costo_spuntino(g))
				g["spuntini"] += 1
				_spingi([{"attiva": {"livello": "campo"}}], ctx)
		"spuntino_idolo":
			if spuntini_disponibili(g) > 0 and ha_risorse(g, costo_spuntino(g)):
				_paga(g, costo_spuntino(g))
				g["spuntini"] += 1
				var opz := []
				for sid in s["siti"]:
					var si: Dictionary = s["siti"][sid]
					if not si["scoperto"] and si["idoli"].size() > 0 and si["idoli"][0] != "":
						opz.append({"id": "sito:" + sid, "testo": "Idolo del sito %s: %s" % [nome_sito(sid), testo_effetto(Dati.per_id("idoli", si["idoli"][0])["effetto"])], "sito": sid})
				_guadagna(g, {"tavoletta": 1})
				if opz.size() > 0:
					_chiedi(gi, "Cartografia: attiva l'idolo di un sito non scoperto", opz, "idolo_remoto")
		"scambia_archivio":
			var opz := []
			for a in g["archivio"]:
				for f in s["fila"]["artefatti"]:
					opz.append({"id": a + ">" + f, "testo": "Scambia %s (archivio) con %s (fila)" % [nome_carta(a), nome_carta(f)]})
			if opz.size() > 0:
				opz.append({"id": "no", "testo": "Nessuno scambio"})
				_chiedi(gi, "Arnakologia: scambia un artefatto dell'archivio", opz, "scambia_archivio")
		"consegna_speciale":
			pass
		_:
			_log("(Effetto speciale \"%s\" non ancora disponibile)" % p["speciale"])
	return "ok"

func _r_due_diverse(d: Dictionary, o: Dictionary) -> void:
	var fatte: Array = d["fatte"] + [int(o["id"])]
	var p: Dictionary = d["p"]
	var quante: int = int(p.get("quante", 2))
	var gi := _ultimo_g
	_spingi(p["opzioni"][int(o["id"])], d["ctx"])
	if fatte.size() < quante:
		var opz := []
		for i in p["opzioni"].size():
			if not fatte.has(i):
				opz.append({"id": "%d" % i, "testo": testo_effetto(p["opzioni"][i])})
		if opz.size() > 0:
			s["coda"].append({"passi": [], "i": 0, "ctx": {"g": gi}})
			_chiedi(gi, "Scegli un'altra opzione diversa", opz, "due_diverse", {"p": p, "ctx": d["ctx"], "fatte": fatte})

func _r_libera_slot(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var k := int(o["id"])
	g["idoli"].append(g["slot"][k])
	# gli spazi si riempiono da sinistra: compatta
	g["slot"][k] = null

func _r_piedistallo(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	g["slot"][int(o["id"])] = "rimosso"
	_guadagna(g, {"moneta": 3})

func _r_dall_esilio(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	s["esilio"]["oggetti"].erase(o["carta"])
	g["mazzo"].append(o["carta"])

func _r_orecchino(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var n := int(o["id"])
	var prese := []
	for i in n:
		if g["mazzo"].is_empty():
			break
		prese.append(g["mazzo"].pop_back() if d["fondo"] else g["mazzo"].pop_front())
	if prese.is_empty():
		return
	if prese.size() == 1:
		g["mano"].append(prese[0])
		return
	var opz := []
	for u in prese:
		opz.append({"id": "c:" + u, "testo": "Tieni %s" % nome_carta(u), "carta": u})
	_chiedi(_ultimo_g, "Scegli la carta da tenere", opz, "orecchino_tieni", {"prese": prese, "fondo": d["fondo"]})

func _r_orecchino_tieni(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	g["mano"].append(o["carta"])
	var resto: Array = d["prese"].duplicate()
	resto.erase(o["carta"])
	if not d["fondo"] and resto.size() > 0:
		var opz := [{"id": "no", "testo": "Metti tutte le altre in gioco"}]
		for u in resto:
			opz.append({"id": "c:" + u, "testo": "Rimetti %s in cima al mazzo" % nome_carta(u), "carta": u})
		_chiedi(_ultimo_g, "Puoi rimettere una carta in cima al mazzo", opz, "orecchino_cima", {"resto": resto})
		return
	g["gioco"].append_array(resto)

func _r_orecchino_cima(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var resto: Array = d["resto"].duplicate()
	if o["id"] != "no":
		resto.erase(o["carta"])
		g["mazzo"].push_front(o["carta"])
	g["gioco"].append_array(resto)

func _r_scambia_assistente(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var k := int(o["id"].get_slice(":", 0))
	var pk := int(o["id"].get_slice(":", 1))
	var mio: Dictionary = g["assistenti"][k]
	var nuovo: String = s["assistenti"][pk].pop_front()
	s["assistenti"][pk].push_front(mio["id"])
	g["assistenti"][k] = {"id": nuovo, "oro": mio["oro"], "stanco": false}

func _r_corona(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	s["siti"][o["sito"]]["guardiano"] = s["siti"][o["da"]]["guardiano"]
	s["siti"][o["da"]]["guardiano"] = ""
	_spingi(effetto_sito(o["sito"]), {"g": _ultimo_g})

func _r_ricarica_dono(_d: Dictionary, o: Dictionary) -> void:
	s["giocatori"][_ultimo_g]["guardiani"][int(o["id"])]["usato"] = false

func _r_effetto_slot(d: Dictionary, o: Dictionary) -> void:
	var opzioni: Array = Dati.tessere()["slot_idolo"]["opzioni"]
	if d.get("blu", false):
		opzioni = opzioni + _dati_capo(s["giocatori"][_ultimo_g]["capo"]).get("opzioni_blu", [])
	_spingi(opzioni[int(o["id"])], {"g": _ultimo_g})

func _r_rune_indovino(_d: Dictionary, o: Dictionary) -> void:
	var j := int(str(o["id"]).get_slice(":", 0))
	var u: String = str(o["id"]).get_slice(":", 1)
	var mz: Array = s["giocatori"][j]["mazzo"]
	mz.erase(u)
	mz.push_front(u)   # torna in cima al mazzo dell'avversario
	_log("%s copia l'effetto di %s dal mazzo di %s." % [s["giocatori"][_ultimo_g]["nome"], nome_carta(u), s["giocatori"][j]["nome"]])
	_spingi(Dati.carta(u)["effetto"], {"g": _ultimo_g, "principale": false})

func _r_setaccio(d: Dictionary, o: Dictionary) -> void:
	if o["id"] != "si":
		return
	var v: int = int(d["volte"]) - 1
	var passi := [{"pesca": 1}, {"brucia": 1}]
	if v > 0:
		passi.append({"speciale": "setaccio_ancora", "volte": v})
	_spingi(passi, {"g": _ultimo_g})

func _r_esilia_fila(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var u: String = o["carta"]
	_togli_dalla_fila(u)
	s["esilio"]["oggetti" if Dati.carta(u)["tipo"] == "oggetto" else "artefatti"].append(u)
	_riempi_fila()

func _r_verga(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		_spingi([{"brucia": 1}, {"esilia": 1}, {"g": {"moneta": 1}}], {"g": _ultimo_g})

func _r_candeliere(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if o["id"] == "a":
		_spingi([{"esilia": 1}, {"g": {"moneta": 1}}], {"g": _ultimo_g})
	else:
		_esilia(g, d["ctx"]["carta"])
		_guadagna(g, {"gioiello": 1})

func _r_paracadute(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		_esilia(s["giocatori"][_ultimo_g], d["ctx"]["carta"])
		_spingi([{"scava": {"sconto": ["aereo", "aereo"]}}], {"g": _ultimo_g})

func _r_pronto_soccorso(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var prime: Array = g["mazzo"].slice(0, 4)
	var opz := []
	for u in prime:
		opz.append({"id": "c:" + u, "testo": ("Esilia " if o["id"] == "esilia" else "Tieni ") + nome_carta(u), "carta": u})
	opz.append({"id": "no", "testo": "Basta così"})
	_chiedi(_ultimo_g, "Kit di Pronto Soccorso", opz, "pronto_scelta", {"modo": o["id"], "n": 2 if o["id"] == "esilia" else 1})

func _r_pronto_scelta(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	g["mazzo"].erase(o["carta"])
	if d["modo"] == "esilia":
		g["esiliate"] += 1
		var c := Dati.carta(o["carta"])
		if c["tipo"] == "paura":
			s["pile"]["paura"] += 1
		elif c["tipo"] == "oggetto":
			s["esilio"]["oggetti"].append(o["carta"])
		elif c["tipo"] == "artefatto":
			s["esilio"]["artefatti"].append(o["carta"])
		if int(d["n"]) > 1:
			_r_pronto_soccorso({}, {"id": "esilia"})
			s["richiesta"]["dati"]["n"] = int(d["n"]) - 1
	else:
		g["mano"].append(o["carta"])

func _r_cassetta(d: Dictionary, o: Dictionary) -> void:
	var c := Dati.carta(o["carta"])
	var ctx: Dictionary = d["ctx"]
	if c.get("esilia_se_stessa", false) and ctx.has("carta"):
		_esilia(s["giocatori"][_ultimo_g], ctx["carta"])
	_spingi(c["effetto"], {"g": _ultimo_g, "principale": true})

# --------------------------------------------------------------------- testi degli effetti
func testo_effetto(eff: Array) -> String:
	var p := []
	for q in eff:
		if q.has("gratis"):
			continue
		if q.has("g"):
			p.append("guadagna " + testo_ris(q["g"]))
		elif q.has("paura"):
			p.append("prendi una Paura")
		elif q.has("pesca"):
			p.append("pesca %d %s" % [q["pesca"], "carta" if int(q["pesca"]) == 1 else "carte"])
		elif q.has("esilia"):
			p.append("esilia una carta")
		elif q.has("brucia"):
			p.append("metti in gioco una carta dalla mano")
		elif q.has("scambio"):
			p.append("paga %s per: %s" % [testo_ris(q["scambio"]["paga"]), testo_effetto(q["scambio"]["poi"])])
		elif q.has("o"):
			var alt := []
			for a in q["o"]:
				alt.append(testo_effetto(a))
			p.append(" OPPURE ".join(alt))
		elif q.has("passa"):
			p.append("passa")
		elif q.has("migliora"):
			p.append("scambio tavoletta→freccia o freccia→gioiello")
		elif q.has("ricarica"):
			p.append("ricarica un assistente" if int(q["ricarica"]) == 1 else "ricarica due assistenti")
		elif q.has("viaggio"):
			p.append("ottieni " + ", ".join(q["viaggio"]))
		elif q.has("attiva"):
			p.append("attiva un sito")
		elif q.has("compra_assistente"):
			p.append("compra un oggetto (sconto %s) o un artefatto (sconto %s)" % [testo_ris(q["compra_assistente"]["oggetto"]), testo_ris(q["compra_assistente"]["artefatto"])])
		elif q.has("paga_viaggio_per"):
			p.append("paga uno Stivale per: " + testo_effetto(q["paga_viaggio_per"]["poi"]))
		elif q.has("assistente_nuovo"):
			p.append("prendi un assistente")
		elif q.has("migliora_assistente"):
			p.append("migliora un assistente")
		elif q.has("ottieni"):
			p.append("prendi gratis un " + str(q["ottieni"].get("tipo", "oggetto")))
		elif q.has("sconfiggi"):
			p.append("sconfiggi un guardiano gratis")
		elif q.has("speciale"):
			if q["speciale"] == "ingranaggio":
				p.append("ingranaggio d'%s" % ("oro" if q.get("tipo", "") == "oro" else "argento"))
			else:
				p.append(TESTI_SPECIALI.get(q["speciale"], str(q["speciale"]).replace("_", " ")))
	return ", ".join(p).capitalize().substr(0, 1) + ", ".join(p).substr(1) if p.size() > 0 else "nessun effetto"


# --------------------------------------------------------------------- Albero e Cascata
func artefatti_esiliabili(g: Dictionary) -> Array:
	var r := []
	for z in ["mano", "gioco"]:
		for u in g[z]:
			if Dati.carta(u).get("tipo", "") == "artefatto":
				r.append(u)
	return r

func _r_esilia_artefatto_ric(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	_esilia(g, o["carta"])
	_log("%s esilia %s per aprire la porta." % [g["nome"], nome_carta(o["carta"])])
	_spingi(d["poi"], {"g": _ultimo_g})

func _r_camera_idolo(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var k := int(o["id"])
	s["camere"][d["riga"]][k] = _ultimo_g
	g["idoli"].pop_back()
	var cam: Array = Dati.tabellone(s["lato"])["ricerca"][int(d["riga"]) - 1]["camera"]
	_log("%s offre un idolo nella camera degli idoli." % g["nome"])
	_spingi(cam[k]["effetto"], {"g": _ultimo_g})

func _r_pila_idoli(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	s["pile_idoli"][d["riga"]].erase(o["id"])
	g["idoli"].append(o["id"])
	_log("%s prende un idolo dalla pila." % g["nome"])
	_spingi(Dati.per_id("idoli", o["id"])["effetto"], {"g": _ultimo_g})

func _r_sito_nascosto(_d: Dictionary, o: Dictionary) -> void:
	s["sito_nascosto"].erase(o["id"])
	s["pile"]["siti1"].append(o["id"])
	_log("%s attiva un sito nascosto dietro la cascata." % s["giocatori"][_ultimo_g]["nome"])
	_spingi(Dati.per_id("siti1", o["id"])["effetto"], {"g": _ultimo_g})

# --------------------------------------------------------------------- Giornalista
func _prepara_giornalista(g: Dictionary, ngioc: int) -> void:
	g["speciali"] = 3 if ngioc == 2 and not s["solo"] else 2
	var ids: Array = Dati.tessere()["giornali"].keys()
	_mescola(ids)
	g["giornali"] = []
	for k in 2:
		g["giornali"].append({"id": ids[k], "lato": "fronte" if _randi(2) == 0 else "retro", "pub": [[false, false], [false, false], [false]]})
	if not s.has("articoli") or s["articoli"].is_empty():
		s["articoli"] = {}
		var tab := Dati.tabellone(s["lato"])
		var k := 0
		for lst in [tab["livello1"], tab["livello2"]]:
			for c in lst:
				s["articoli"][c["id"]] = k % Dati.tessere()["articoli"].size()
				k += 1

func azione_giornale(g: Dictionary, t: int, r: int, c: int) -> Dictionary:
	var gg: Dictionary = g["giornali"][t]
	return Dati.tessere()["giornali"][gg["id"]][gg["lato"]]["righe"][r][c]

func riga_giornale_aperta(g: Dictionary, t: int, r: int) -> bool:
	return r == 0 or not g["giornali"][t]["pub"][r - 1].has(false)

func opzioni_articoli(g: Dictionary) -> Array:
	var opz := []
	var gi := indice(g)
	for sid in siti_occupati_da(gi):
		if not s.get("articoli", {}).has(sid):
			continue
		var visti := []
		for ic in costo_spazio(sid, 0):
			if visti.has(ic):
				continue
			visti.append(ic)
			if puo_pagare_viaggio(g, [ic]):
				opz.append({"id": "articolo:%s:%s" % [sid, ic], "testo": "Scrivi l'articolo del sito %s pagando un %s" % [nome_sito(sid), NOMI_VIAGGIO.get(ic, ic)], "tipo": "capo", "gratis": true, "art_sito": sid})
	return opz

const TESTI_SPECIALI := {"usa_idolo_scoperto": "usa l'effetto di un idolo ancora sul tabellone",
	"ricarica_dono": "rendi di nuovo usabile il dono di un guardiano", "spendi_dono": "gira il dono di un guardiano",
	"lavoro_squadra": "ingranaggio d'argento oppure una rotella d'oro", "inchiesta": "articolo di approfondimento pagando un Aereo",
	"intervista": "sposta in fondo un assistente della plancia rifornimento"}
const NOMI_VIAGGIO := {"stivale": "Stivale", "auto": "Auto", "barca": "Barca", "aereo": "Aereo"}

func opzioni_pubblica(g: Dictionary, principale_ok: bool) -> Array:
	var opz := []
	if int(g["articoli"]) <= 0:
		return opz
	for t in g["giornali"].size():
		for r in 3:
			if not riga_giornale_aperta(g, t, r):
				continue
			var pub: Array = g["giornali"][t]["pub"][r]
			for c in pub.size():
				if pub[c]:
					continue
				var a := azione_giornale(g, t, r, c)
				var gratis: bool = a["gratis"]
				if not gratis and not principale_ok:
					continue
				if not _effetto_usabile(g, a["effetto"]):
					continue
				opz.append({"id": "pubblica:%d:%d:%d" % [t, r, c], "testo": "Pubblica un articolo (giornale %d, %s): %s%s" % [t + 1, ["riga in alto", "riga centrale", "riga in basso"][r], testo_effetto(a["effetto"]), "" if gratis else " (azione principale)"], "tipo": "capo", "gratis": gratis})
	return opz

func _pubblica(gi: int, t: int, r: int, c: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var a := azione_giornale(g, t, r, c)
	var principale: bool = not s["azione_fatta"]
	if not a["gratis"]:
		s["azione_fatta"] = true
	g["giornali"][t]["pub"][r][c] = true
	g["articoli"] -= 1
	_log("%s pubblica un articolo: %s." % [g["nome"], testo_effetto(a["effetto"])])
	for riga in 2:
		var k: int = 3 + riga
		if g["slot_chiusi"].has(k) and g["giornali"].all(func(x): return not x["pub"][riga].has(false)):
			g["slot_chiusi"].erase(k)
			_log("%s completa la %s dei giornali: si apre uno spazio idolo blu." % [g["nome"], "prima riga" if riga == 0 else "riga centrale"])
	_spingi(a["effetto"], {"g": gi, "principale": principale})

## I numeri letti dal JSON sono decimali: confronto per valore intero.
func _ha_int(a: Array, k: int) -> bool:
	return a.any(func(x): return int(x) == k)

func slot_libero(g: Dictionary) -> bool:
	for k in g["slot"].size():
		if g["slot"][k] == null and not g.get("slot_chiusi", []).has(k):
			return true
	return false

func _r_inchiesta(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "si":
		_avvia_pagamento(_ultimo_g, ["aereo"], [{"speciale": "_scrivi_speciale"}], {"g": _ultimo_g}, "Articolo di approfondimento")

func _r_intervista(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var pila: Array = s["assistenti"][int(o["pila"])]
	pila.append(pila.pop_front())
	_log("%s intervista un assistente: va in fondo alla sua pila." % s["giocatori"][_ultimo_g]["nome"])

# --------------------------------------------------------------------- Meccanica
func _prepara_meccanica(g: Dictionary) -> void:
	var ids := []
	for r in Dati.tessere()["rotelle"]:
		ids.append(r["id"])
	_mescola(ids)
	g["rotelle_squadra"] = ids.slice(0, 2)
	g["rotelle_round"] = {"1": ids.slice(2, 4), "3": ids.slice(4, 6), "5": ids.slice(6, 8)}
	g["macchina"] = {"rot": 0, "oro": [null, null, null, null]}

func rotella(id: String) -> Dictionary:
	for r in Dati.tessere()["rotelle"]:
		if r["id"] == id:
			return r
	return {}

func rotelle_oro(g: Dictionary) -> int:
	var n := 0
	for x in g.get("macchina", {}).get("oro", []):
		if x != null:
			n += 1
	return n

## Assistenti che contano per il limite di due (Rusty no).
func n_assistenti(g: Dictionary) -> int:
	return g["assistenti"].filter(func(a): return not Dati.per_id("assistenti", a["id"]).get("fisso", false)).size()

## Spazio d'oro e rotelle d'argento che si trovano a destra della macchina.
func destra_macchina(g: Dictionary) -> Dictionary:
	var k: int = posmod(1 - int(g["macchina"]["rot"]), 4)
	return {"oro": k, "a": k, "b": (k + 1) % 4}

func nome_spazio_macchina(k: int) -> String:
	var arg: Array = _dati_capo("meccanica")["argento"]
	return "tra %s e %s" % [arg[k]["nome"], arg[(k + 1) % 4]["nome"]]

func _ingranaggio(gi: int, tipo: String) -> void:
	var g: Dictionary = s["giocatori"][gi]
	if g["macchina"].is_empty():
		return
	g["macchina"]["rot"] = (int(g["macchina"]["rot"]) + 1) % 4
	var d := destra_macchina(g)
	var arg: Array = _dati_capo("meccanica")["argento"]
	_log("%s fa ruotare la macchina (ingranaggio d'%s)." % [g["nome"], "oro" if tipo == "oro" else "argento"])
	var opz := []
	var oro = g["macchina"]["oro"][d["oro"]]
	if tipo == "oro" and oro != null:
		opz.append({"id": "oro", "testo": "Rotella d'oro: %s" % testo_effetto(rotella(oro)["effetto"])})
		opz.append({"id": "due", "testo": "Entrambe le rotelle d'argento: %s e %s" % [testo_effetto(arg[d["a"]]["effetto"]), testo_effetto(arg[d["b"]]["effetto"])]})
	else:
		for j in [d["a"], d["b"]]:
			opz.append({"id": "s%d" % j, "testo": "Rotella d'argento: %s" % testo_effetto(arg[j]["effetto"])})
	_chiedi(gi, "La macchina ruota: scegli l'effetto", opz, "ingranaggio", d)

func _r_ingranaggio(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var arg: Array = _dati_capo("meccanica")["argento"]
	var eff := []
	match str(o["id"]):
		"oro":
			eff = rotella(g["macchina"]["oro"][int(d["oro"])])["effetto"]
		"due":
			eff = arg[int(d["a"])]["effetto"] + arg[int(d["b"])]["effetto"]
		_:
			eff = arg[int(str(o["id"]).substr(1))]["effetto"]
	_spingi(eff, {"g": _ultimo_g})

func _chiedi_rotella(gi: int, coppia: Array, carta: String) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	for rid in coppia:
		for k in 4:
			if g["macchina"]["oro"][k] == null:
				opz.append({"id": "%s:%d" % [rid, k], "testo": "Rotella d'oro (%s) nello spazio %s" % [testo_effetto(rotella(rid)["effetto"]), nome_spazio_macchina(k)], "rotella": rid})
	_chiedi(gi, "Aggiungi una rotella d'oro alla macchina", opz, "rotella", {"carta": carta})

func _r_rotella(_d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var rid: String = str(o["id"]).get_slice(":", 0)
	g["macchina"]["oro"][int(str(o["id"]).get_slice(":", 1))] = rid
	if g["rotelle_squadra"].has(rid):
		g["rotelle_squadra"] = []   # l'altra rotella della coppia torna nella scatola
	_log("%s aggiunge una rotella d'oro alla macchina: %s." % [g["nome"], testo_effetto(rotella(rid)["effetto"])])

func _r_lavoro_squadra(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if o["id"] == "arg":
		_ingranaggio(_ultimo_g, "argento")
		return
	var uid: String = d["carta"]
	if uid != "" and (g["gioco"].has(uid) or g["mano"].has(uid)):
		_esilia(g, uid)
	_chiedi_rotella(_ultimo_g, g["rotelle_squadra"].duplicate(), "")

## LOG completo della partita per addestrare la IA: opzioni, scelte, punteggi e registro testuale.
func log_partita() -> Dictionary:
	var fin := []
	for g in s["giocatori"]:
		fin.append({"nome": g["nome"], "ia": g["ia"], "capo": g["capo"], "colore": g["colore"], "punti": punteggio(g),
			"lente": g["lente"], "quaderno": g["quaderno"]})
	return {"gioco": "arnak", "versione": 1, "lato": s["lato"], "espansioni": s["esp"], "opzioni": s.get("opzioni_partita", {}),
		"mosse": s.get("mosse", []), "finale": fin, "diario": s["log"]}

# --------------------------------------------------------------------- punteggio
func punteggio(g: Dictionary) -> Dictionary:
	var tab := Dati.tabellone(s["lato"])
	var righe: int = tab["ricerca"].size()
	var d := {"ricerca": 0, "templi": 0, "idoli": 0, "guardiani": 0, "carte": 0, "paura": 0}
	for seg in ["lente", "quaderno", "lanterna"]:
		var r: int = g.get(seg, {"r": 0})["r"]
		if r == righe + 1:
			d["ricerca"] += int(tab["tempio"]["spazi"][min(int(g["tempio_pos"]), 3)]["punti"])
		elif r > 0:
			var cd: Dictionary = tab["ricerca"][r - 1]["caselle"][int(g[seg]["c"])] if int(g[seg].get("c", -1)) >= 0 else {}
			var chiave_p: String = "quaderno_punti" if seg == "quaderno" else "lente_punti"
			d["ricerca"] += int(cd[chiave_p]) if cd.has(chiave_p) else int(tab["ricerca"][r - 1][chiave_p])
	for t in g["templi"]:
		d["templi"] += int(t)
	d["idoli"] = idoli_tot(g) * 3
	var ps: Array = punti_slot(g)
	for k in g["slot"].size():
		if g["slot"][k] == null:
			d["idoli"] += int(ps[k])
	d["guardiani"] = g["guardiani"].size() * 5
	for zona in ["mazzo", "mano", "gioco"]:
		for u in g[zona]:
			var c := Dati.carta(u)
			if c.get("tipo", "") == "paura":
				d["paura"] -= 1
			else:
				d["carte"] += int(c.get("punti", 0))
	d["paura"] -= 2 * int(g["tessere_paura"])
	if s.get("altari", []).size() > 0:
		var gi_p := indice(g)
		d["altari"] = punti_altari(gi_p) + oscure_usate(gi_p) * penalita_oscure()
	var tot := 0
	for k in d:
		tot += int(d[k])
	d["totale"] = tot
	return d

## Servizio da Tè: chi lo possiede vince i pareggi.
func _ha_servizio_te(g: Dictionary) -> bool:
	for z in ["mazzo", "mano", "gioco"]:
		for u in g[z]:
			if Dati.carta(u).get("vince_pareggi", false):
				return true
	return false

func classifica() -> Array:
	var l := []
	for i in s["n"]:
		var p := punteggio(s["giocatori"][i])
		l.append({"i": i, "nome": s["giocatori"][i]["nome"], "punti": p["totale"], "dettaglio": p,
			"tempio": s["giocatori"][i]["tempio_pos"], "ricerca": p["ricerca"], "te": _ha_servizio_te(s["giocatori"][i])})
	l.sort_custom(func(a, b):
		if a["punti"] != b["punti"]:
			return a["punti"] > b["punti"]
		if a["te"] != b["te"]:
			return a["te"]
		var ta: int = a["tempio"] if a["tempio"] >= 0 else 99
		var tb: int = b["tempio"] if b["tempio"] >= 0 else 99
		if ta != tb:
			return ta < tb
		return a["ricerca"] > b["ricerca"])
	return l

# --------------------------------------------------------------------- rivale (solitario)
## Tessere azione del rivale: 5 scavi (uno per risorsa dei siti di campo) e 5 coppie verde/rossa.
func _prepara_rivale(difficolta: int) -> void:
	var coppie := ["scopri", "ricerca", "sconfiggi", "oggetto", "artefatto"]
	_mescola(coppie)
	var pila := []
	for r in ["moneta", "bussola", "tavoletta", "freccia", "gioiello"]:
		pila.append({"tipo": "scava", "ris": r, "rosso": false})
	for i in coppie.size():
		pila.append({"tipo": coppie[i], "rosso": i < difficolta})
	if Dati.tabellone(s["lato"]).has("passaggi"):
		pila.append({"tipo": "gufo", "rosso": false})
	if Dati.tabellone(s["lato"]).has("altari"):
		pila.append({"tipo": "ragno", "rosso": false})
	for i in pila.size():
		pila[i]["freccia"] = "sinistra" if i % 2 == 0 else "destra"
	_mescola(pila)
	s["rivale"] = {"pila": pila, "usate": [], "finito": false, "lente": {"r": 0, "c": -1}, "idoli_unici": [], "idoli_doppi": 0,
		"guardiani": 0, "carte": [], "templi": [], "tempio_pos": -1, "difficolta": difficolta, "nome": "Spedizione rivale",
		"lanterna": {"r": -1, "c": 0}, "marcate": []}
	s["giocatori"][0]["passato"] = false

func _rivale_nuovo_round() -> void:
	var rv: Dictionary = s["rivale"]
	rv["pila"].append_array(rv["usate"])
	rv["usate"] = []
	_mescola(rv["pila"])
	rv["finito"] = false

func _freccia_rivale() -> String:
	var rv: Dictionary = s["rivale"]
	if rv["usate"].size() > 0:
		return rv["usate"].back()["freccia"]
	return "sinistra"

func _scegli_lato(lista: Array, chiave_x: Callable) -> Variant:
	if lista.is_empty():
		return null
	var f := _freccia_rivale()
	lista.sort_custom(func(a, b): return chiave_x.call(a) < chiave_x.call(b))
	return lista[0] if f == "sinistra" else lista.back()

func _turno_rivale() -> void:
	var rv: Dictionary = s["rivale"]
	if rv["finito"]:
		return
	if rv["pila"].is_empty():
		rv["finito"] = true
		return
	var t: Dictionary = rv["pila"].pop_front()
	rv["usate"].append(t)
	var r: int = s["round"]
	match t["tipo"]:
		"scava":
			var cand := []
			for sid in s["siti"]:
				var si: Dictionary = s["siti"][sid]
				if not si["scoperto"] or spazio_libero(sid) < 0:
					continue
				var dà := false
				for q in effetto_sito(sid):
					if q.has("g") and q["g"].has(t["ris"]):
						dà = true
				if dà:
					cand.append(sid)
			if cand.size() > 0:
				var liv_max := 0
				for sid in cand:
					liv_max = max(liv_max, int(s["siti"][sid]["livello"]))
				var migliori := cand.filter(func(x): return int(s["siti"][x]["livello"]) == liv_max)
				var sid = _scegli_lato(migliori, func(x): return dati_sito(x)["pos"][0])
				s["siti"][sid]["spazi"][spazio_libero(sid)] = 99
				_log("La spedizione rivale occupa il sito %s." % nome_sito(sid))
		"scopri":
			if not t["rosso"] and r == 5:
				pass
			else:
				var liv: int = 2 if (t["rosso"] and r >= 3) or r >= 4 else 1
				var cand := []
				for sid in s["siti"]:
					var si: Dictionary = s["siti"][sid]
					if not si["scoperto"] and si["livello"] == liv:
						cand.append(sid)
				if liv == 1 and cand.size() > 0:
					var riga_min := 9
					for sid in cand:
						riga_min = min(riga_min, int(dati_sito(sid).get("riga", 9)))
					cand = cand.filter(func(x): return int(dati_sito(x).get("riga", 9)) == riga_min)
				var sid = _scegli_lato(cand, func(x): return dati_sito(x)["pos"][0])
				if sid != null:
					var si: Dictionary = s["siti"][sid]
					var pila: String = "siti1" if liv == 1 else "siti2"
					if s["pile"][pila].size() > 0:
						si["scoperto"] = true
						si["tessera"] = s["pile"][pila].pop_front()
						for k in si["idoli"].size():
							var iid: String = si["idoli"][k]
							if iid == "":
								continue
							var eff := testo_effetto(Dati.per_id("idoli", iid)["effetto"])
							if k == 0 and not rv["idoli_unici"].has(eff):
								rv["idoli_unici"].append(eff)
							else:
								rv["idoli_doppi"] += 1
						si["idoli"] = []
						si["spazi"][0] = 99
						if r >= 2 and s["pile"]["guardiani"].size() > 0:
							si["guardiano"] = s["pile"]["guardiani"].pop_front()
						_log("La spedizione rivale scopre un nuovo sito.")
		"ricerca":
			if t["rosso"] or r < 5:
				_rivale_ricerca(t["rosso"])
		"ragno":
			var tab_a: Array = Dati.tabellone(s["lato"])["altari"]
			var ris_vuota: bool = not s["oscure"].any(func(x): return int(x) > 0)
			if not ris_vuota:
				# invoca l'altare più in alto che ha un artefatto
				var alto := -1
				for k in tab_a.size():
					if s["altari"][k]["carta"] != "" and (alto < 0 or int(tab_a[k]["riga"]) > int(tab_a[alto]["riga"])):
						alto = k
				if alto >= 0:
					_rivale_oscura(alto)
				# mette un artefatto sull'altare vuoto più basso, se la lente è più in alto
				var basso := -1
				for k in tab_a.size():
					if s["altari"][k]["carta"] == "" and (basso < 0 or int(tab_a[k]["riga"]) < int(tab_a[basso]["riga"])):
						basso = k
				if basso >= 0 and int(rv["lente"]["r"]) > int(tab_a[basso]["riga"]) and s["fila"]["artefatti"].size() > 0 and s["oscure"].any(func(x): return int(x) > 0):
					var lista: Array = s["fila"]["artefatti"]
					var u: String = lista[0] if _freccia_rivale() == "sinistra" else lista.back()
					_togli_dalla_fila(u)
					_riempi_fila()
					s["altari"][basso]["carta"] = u
					_log("La spedizione rivale mette %s su un altare." % nome_carta(u))
					_rivale_oscura(basso)
		"gufo":
			# la tessera del Gufo più in basso sul percorso
			var basse := []
			var rmin := 99
			for k in s["gufo"]:
				rmin = mini(rmin, int(k.get_slice("_", 0)))
			for k in s["gufo"]:
				if int(k.get_slice("_", 0)) == rmin:
					basse.append(k)
			var k = _scegli_lato(basse, func(x): return int(x.get_slice("_", 1)))
			if k != null:
				var v: int = s["gufo"][k]
				if v == 10 and not rv["marcate"].has(k):
					rv["marcate"].append(k)
					_log("La spedizione rivale segna una tessera del Gufo da 10 punti.")
					_rivale_ricerca(false)
					_rivale_ricerca(false)
				else:
					s["gufo"].erase(k)
					rv["templi"].append(v)
					_log("La spedizione rivale prende una tessera del Gufo da %d punti." % v)
					if v == 1:
						_rivale_ricerca(false)
		"sconfiggi":
			if t["rosso"] or r < 5:
				var cand := []
				for sid in s["siti"]:
					if s["siti"][sid]["spazi"].has(99) and s["siti"][sid]["guardiano"] != "":
						cand.append(sid)
				if _sbarrato(int(rv["lente"]["r"])):
					s["guardiano_ricerca"]["sconfitto"] = true
					rv["guardiani"] += 1
					_log("La spedizione rivale sconfigge il guardiano del percorso.")
				elif cand.size() > 0:
					var sid = _scegli_lato(cand, func(x): return -int(s["siti"][x]["livello"]) * 10 + dati_sito(x)["pos"][0])
					s["siti"][sid]["guardiano"] = ""
					rv["guardiani"] += 1
					_log("La spedizione rivale sconfigge un guardiano.")
				else:
					_rivale_ricerca(false)
		"oggetto", "artefatto":
			var lista: Array = s["fila"]["oggetti" if t["tipo"] == "oggetto" else "artefatti"].duplicate()
			if lista.size() > 0:
				lista.sort_custom(func(a, b): return int(Dati.carta(a).get("punti", 0)) < int(Dati.carta(b).get("punti", 0)))
				var target: int = int(Dati.carta(lista.back() if t["rosso"] else lista[0]).get("punti", 0))
				var pari := lista.filter(func(x): return int(Dati.carta(x).get("punti", 0)) == target)
				var u = _scegli_lato(pari, func(x): return s["fila"]["oggetti" if t["tipo"] == "oggetto" else "artefatti"].find(x))
				_togli_dalla_fila(u)
				rv["carte"].append(u)
				_riempi_fila()
				_log("La spedizione rivale prende %s." % nome_carta(u))
	if rv["pila"].is_empty():
		rv["finito"] = true

func _rivale_ricerca(prende_assistente: bool) -> void:
	var rv: Dictionary = s["rivale"]
	var tab := Dati.tabellone(s["lato"])
	var righe: int = tab["ricerca"].size()
	var seg := "lanterna" if int(rv["lanterna"]["r"]) >= 0 else "lente"
	var r: int = rv[seg]["r"]
	if seg == "lente" and tab.has("passaggi"):
		# passaggio segreto collegato e freccia che punta verso di lui
		for pa in tab["passaggi"].size():
			var pd: Dictionary = tab["passaggi"][pa]
			if int(s["passaggi"][pa]["da"]) < 0 and int(pd["riga"]) == r and int(pd["casella"]) == int(rv["lente"]["c"]):
				var verso: String = "sinistra" if float(pd["pos"][0]) < float(_casella(r, int(pd["casella"]))["pos"][0]) else "destra"
				if verso == _freccia_rivale():
					s["passaggi"][pa]["da"] = 99
					var pr: Dictionary = s["passaggi"][pa]["premio"]
					if pr.has("gufo"):
						rv["templi"].append(int(pr["gufo"]))
					elif str(pr.get("idolo", "")) != "":
						rv["idoli_doppi"] += 1
					s["passaggi"][pa]["premio"] = {}
					rv["lente"]["pass"] = pa
					rv["lanterna"] = {"r": 0, "c": -1}
					_log("La spedizione rivale entra in un passaggio segreto.")
					return
	if tab["tempio"].get("senza_arrivo", false) and r >= righe:
		# in cima al Gufo: prende una tessera da 1 se ne restano
		for pi in tab["tempio"]["pile"].size():
			if int(tab["tempio"]["pile"][pi]["punti"]) == 1 and int(s["tempio"]["pile"][pi]) > 0:
				s["tempio"]["pile"][pi] -= 1
				rv["templi"].append(1)
				break
	elif r >= righe + 1:
		var pile6 := []
		for pi in tab["tempio"]["pile"].size():
			if int(tab["tempio"]["pile"][pi]["punti"]) == 6 and int(s["tempio"]["pile"][pi]) > 0:
				pile6.append(pi)
		var pi = _scegli_lato(pile6, func(x): return x)
		if pi != null:
			s["tempio"]["pile"][pi] -= 1
			rv["templi"].append(6)
	elif r == righe:
		rv["lente"] = {"r": r + 1, "c": 0}
		rv["tempio_pos"] = int(s["tempio"]["arrivi"])
		s["tempio"]["arrivi"] += 1
		if s["bonus_tempio"].size() > 0:
			s["bonus_tempio"].pop_front()
		_log("La spedizione rivale raggiunge il Tempio Perduto!")
	else:
		var nuova := riga_dopo({"lente": rv[seg]}, "lente")
		var caselle: Array = tab["ricerca"][nuova - 1]["caselle"]
		var dest := []
		for x in range(caselle.size()) if r == 0 else _casella(r, rv[seg]["c"])["su"]:
			var cx: int = int(x[0]) if x is Array else int(x)
			if caselle[cx].get("solo", "lente") == "lente" and not dest.has(cx):
				dest.append(cx)
		var c = _scegli_lato(dest, func(x): return x)
		rv[seg] = {"r": nuova, "c": c}
		var chiave := "%d_%d" % [nuova, c]
		if s["bonus"].get(chiave) is Array:
			var l: Array = s["bonus"][chiave]
			var pieni := range(l.size()).filter(func(i): return l[i] != "")
			if pieni.size() > 0:
				l[_scegli_lato(pieni, func(i): return i)] = ""
		else:
			s["bonus"].erase(chiave)
		if tab["ricerca"][nuova - 1]["lente"].any(func(q): return q.get("speciale", "") == "riscatta_assistente"):
			s["soccorso"].pop_front()
		if caselle[c].get("sito_nascosto", false) and s.get("sito_nascosto", []).size() > 0:
			s["pile"]["siti1"].append(s["sito_nascosto"].pop_front())
		if s.get("cateratte", {}).has(chiave):
			s["cateratte"][chiave] = 1 - int(s["cateratte"][chiave])
		_log("La spedizione rivale avanza nella ricerca.")
	if prende_assistente:
		var alta := -1
		var hmax := 0
		for k in 3:
			if s["assistenti"][k].size() > hmax:
				hmax = s["assistenti"][k].size()
				alta = k
		if alta >= 0:
			s["assistenti"][alta].pop_front()

func _rivale_oscura(k: int) -> void:
	for i in s["oscure"].size():
		if int(s["oscure"][i]) > 0:
			s["oscure"][i] -= 1
			s["altari"][k]["rivale"] = int(s["altari"][k].get("rivale", 0)) + 1
			_log("La spedizione rivale invoca un altare.")
			return

func punteggio_rivale() -> Dictionary:
	var rv: Dictionary = s["rivale"]
	var tab := Dati.tabellone(s["lato"])
	var righe: int = tab["ricerca"].size()
	var d := {"ricerca": 0, "templi": 0, "idoli": 0, "guardiani": 0, "carte": 0}
	var r: int = rv["lente"]["r"]
	if r == righe + 1:
		d["ricerca"] = int(tab["tempio"]["spazi"][min(int(rv["tempio_pos"]), 3)]["punti"])
	elif r > 0:
		var cd: Dictionary = tab["ricerca"][r - 1]["caselle"][int(rv["lente"]["c"])]
		d["ricerca"] = int(cd["lente_punti"]) if cd.has("lente_punti") else int(tab["ricerca"][r - 1]["lente_punti"])
	if s.get("altari", []).size() > 0:
		d["altari"] = punti_altari(-1)
	if int(rv.get("lanterna", {"r": -1})["r"]) > 0:
		d["ricerca"] += int(tab["ricerca"][int(rv["lanterna"]["r"]) - 1]["lente_punti"])
	for t in rv["templi"]:
		d["templi"] += int(t)
	d["idoli"] = rv["idoli_unici"].size() * 3 + int(rv["idoli_doppi"]) * 2
	d["guardiani"] = int(rv["guardiani"]) * 5
	for u in rv["carte"]:
		d["carte"] += int(Dati.carta(u).get("punti", 0))
	var tot := 0
	for k in d:
		tot += int(d[k])
	d["totale"] = tot
	return d

func Dati_righe(_m = null) -> int:
	return Dati.tabellone(s["lato"])["ricerca"].size()


# --------------------------------------------------------------------- capi spedizione
func _togli_valigetta(g: Dictionary, costo: Dictionary, ris: String) -> Dictionary:
	var c := costo.duplicate()
	if c.has(ris):
		c[ris] = max(0, int(c[ris]) - int(g.get("valigetta", {}).get(ris, 0)))
	return c

func _usa_valigetta(g: Dictionary, costo: Dictionary, ris: String) -> Dictionary:
	var c := costo.duplicate()
	if c.has(ris) and g.has("valigetta"):
		var dalla: int = min(int(c[ris]), int(g["valigetta"].get(ris, 0)))
		g["valigetta"][ris] -= dalla
		c[ris] = int(c[ris]) - dalla
	return c

func _chiedi_aquila(gi: int) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var caselle: Array = _dati_capo("falconiera")["aquila"]
	var opz := []
	var a: int = g["aquila"]
	var lim: int = 3 if a >= 5 else a
	for i in lim:
		var c: Dictionary = caselle[i]
		if not c["gratis"] and s["azione_fatta"]:
			continue
		opz.append({"id": "%d" % i, "testo": c["t"] + ("" if c["gratis"] else " (azione principale)")})
	opz.append({"id": "annulla", "testo": "Annulla"})
	_chiedi(gi, "Richiama l'aquila: scegli l'effetto", opz, "aquila")

func _r_aquila(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "annulla":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var c: Dictionary = _dati_capo("falconiera")["aquila"][int(o["id"])]
	g["aquila"] = 0
	if not c["gratis"]:
		s["azione_fatta"] = true
	_log("%s richiama l'aquila." % g["nome"])
	_spingi(c["e"], {"g": _ultimo_g})

func _r_dono_falconiera(d: Dictionary, o: Dictionary) -> void:
	var g: Dictionary = s["giocatori"][_ultimo_g]
	if o["id"] == "aquila":
		g["aquila"] = min(int(g["aquila"]) + 1, 5)
		return
	var gg: Dictionary = g["guardiani"][int(d["k"])]
	var dono: Dictionary = Dati.per_id("guardiani", gg["id"])["dono"]
	if dono.has("viaggio"):
		g["viaggio"].append_array(dono["viaggio"])
	else:
		_spingi([dono], {"g": _ultimo_g})

func _chiedi_rituale(gi: int, principale: bool) -> void:
	var g: Dictionary = s["giocatori"][gi]
	var opz := []
	for i in Dati.tessere()["rituali"].size():
		var r: Dictionary = Dati.tessere()["rituali"][i]
		if int(g.get("rituali", 0)) >= int(r["paure"]):
			opz.append({"id": "%d" % i, "testo": r["t"]})
	if opz.size() > 0:
		opz.append({"id": "no", "testo": "Nessun rituale"})
		_chiedi(gi, "Rituale: restituisci Paure dalla pila dei rituali", opz, "rituale")

func _r_rituale(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var r: Dictionary = Dati.tessere()["rituali"][int(o["id"])]
	g["rituali"] = int(g["rituali"]) - int(r["paure"])
	s["pile"]["paura"] += int(r["paure"])
	s["azione_fatta"] = true
	_log("%s compie un rituale." % g["nome"])
	_spingi(r["e"], {"g": _ultimo_g})

func _r_idolo_remoto(_d: Dictionary, o: Dictionary) -> void:
	var si: Dictionary = s["siti"][o["sito"]]
	_spingi(Dati.per_id("idoli", si["idoli"][0])["effetto"], {"g": _ultimo_g})

func _r_scambia_archivio(_d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "no":
		return
	var g: Dictionary = s["giocatori"][_ultimo_g]
	var a: String = str(o["id"]).get_slice(">", 0)
	var f: String = str(o["id"]).get_slice(">", 1)
	var i: int = s["fila"]["artefatti"].find(f)
	s["fila"]["artefatti"][i] = a
	g["archivio"].erase(a)
	g["archivio"].append(f)

func _r_scelta_guardiano(d: Dictionary, o: Dictionary) -> void:
	var sid: String = d["sito"]
	var altro: String = d["altro"] if o["id"] == d["primo"] else d["primo"]
	s["siti"][sid]["guardiano"] = o["id"]
	s["pile"]["guardiani"].append(altro)
	_log("Un guardiano si risveglia al sito %s!" % nome_sito(sid))

func _r_scelta_sito(d: Dictionary, o: Dictionary) -> void:
	var sid: String = d["sito"]
	var si: Dictionary = s["siti"][sid]
	var pila: String = "siti1" if si["livello"] == 1 else "siti2"
	var altro: String = d["altro"] if o["id"] == d["primo"] else d["primo"]
	s["pile"][pila].append(altro)
	si["tessera"] = o["id"]
	_spingi(effetto_sito(sid), {"g": _ultimo_g})

func _r_vista(d: Dictionary, o: Dictionary) -> void:
	if o["id"] == "esilia":
		_spingi([{"esilia": 1}], {"g": _ultimo_g})
	else:
		_spingi(d["effetto"], {"g": _ultimo_g})
