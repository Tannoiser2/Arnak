extends SceneTree
func _init() -> void:
	var m := Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "IA1"}, {"nome": "IA2"}], "seme": 1031})
	var ias := [IA.new(2), IA.new(2)]
	var d := 0
	while not m.s["finita"] and d < 3000:
		var r := m.richiesta()
		var id: String = ias[int(r["giocatore"])].scegli(m)
		if d > 2960:
			print(r["gestore"], " | ", r["testo"], " -> ", id, "  az_fatta=", m.s["azione_fatta"], " round=", m.s["round"])
		m.applica(id)
		d += 1
	quit()
