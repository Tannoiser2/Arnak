## Il LOG della partita si può rigiocare e dà lo stesso risultato.
extends SceneTree
func _init() -> void:
	var m := Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "A", "ia": true, "capo": "meccanica"}, {"nome": "B", "ia": true, "capo": "giornalista"}], "lato": "cascata"})
	var ia := IA.new(1)
	while not m.s["finita"]:
		m.applica(ia.scegli(m))
	var lg := m.log_partita()
	var testo := JSON.stringify(lg)
	var d: Dictionary = JSON.parse_string(testo)
	var r := Motore.new()
	r.nuova_partita(d["opzioni"])
	for mv in d["mosse"]:
		r.applica(mv[2])
	var ok: bool = r.s["finita"] and r.punteggio(r.s["giocatori"][0])["totale"] == m.punteggio(m.s["giocatori"][0])["totale"] and r.punteggio(r.s["giocatori"][1])["totale"] == m.punteggio(m.s["giocatori"][1])["totale"]
	print("mosse ", d["mosse"].size(), " byte ", testo.length(), " rigiocata uguale: ", ok)
	print("ERRORI: ", 0 if ok else 1)
	quit(0 if ok else 1)
