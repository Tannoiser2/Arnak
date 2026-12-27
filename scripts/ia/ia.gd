## Intelligenza artificiale per i posti non occupati da umani.
## Per ogni richiesta valuta le opzioni simulandole su una copia dello stato:
## applica l'opzione, completa le sotto-decisioni in modo goloso e valuta lo stato
## raggiunto alla fine della propria sequenza (quando torna il menu o tocca ad altri).
## Livelli: 1 = facile (valutazione grezza e un po' di casualità), 2 = normale, 3 = esperto.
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
	"preda": 0.5, "slancio": 0.225, "coppia": 1.0, "tetto_tavolette": 3.0,
}
var livello := 2
var rng := RandomNumberGenerator.new()

func _init(liv: int = 2) -> void:
	livello = liv
	rng.randomize()

## Restituisce l'id dell'opzione scelta per la richiesta corrente del motore.
func scegli(m: Motore) -> String:
	var r := m.richiesta()
	var opz: Array = r["opzioni"]
	if opz.size() == 1:
		return str(opz[0]["id"])
	var gi: int = r["giocatore"]
	var migliore := ""
	var best := -INF
	var limite: int = 40 if livello >= 2 else 12
	var candidati := opz.duplicate()
	if candidati.size() > limite:
		candidati.shuffle()
		candidati = candidati.slice(0, limite)
	for o in candidati:
		if str(o["id"]) == "annulla":
			continue
		var v := _valuta_opzione(m, gi, str(o["id"]), livello)
		if livello == 1:
			v += rng.randf_range(-2.0, 2.0)
		if str(o["id"]) in ["fine", "no"]:
			v += 0.05
		if v > best:
			best = v
			migliore = str(o["id"])
	return migliore

func _clona(m: Motore) -> Motore:
	var c := Motore.new()
	c.s = m.s.duplicate(true)
	return c

func _valuta_opzione(m: Motore, gi: int, id: String, profondita: int) -> float:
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
			if profondita > 1 and c.s["azione_fatta"]:
				var best := _valuta(c, gi)
				for o in r["opzioni"]:
					if o.get("gratis", false):
						best = max(best, _valuta_opzione(c, gi, str(o["id"]), profondita - 1))
				return best
			break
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
func _valuta(m: Motore, gi: int) -> float:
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
	var righe_lente: int = int(g["lente"]["r"])
	var righe_quad: int = int(g["quaderno"]["r"])
	v += futuro * (righe_lente * P["lente"] + righe_quad * P["quaderno"])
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
	# confronto con gli avversari
	v -= _miglior_avversario(m, gi) * P["avversario"]
	return v

func _miglior_avversario(m: Motore, gi: int) -> float:
	var best := 0.0
	for i in m.s["n"]:
		if i != gi:
			best = max(best, float(m.punteggio(m.s["giocatori"][i])["totale"]))
	if m.s.get("solo", false):
		best = float(m.punteggio_rivale()["totale"])
	return best
