## Partite fra sole IA: misura punteggi e tempi.
extends SceneTree

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n_partite: int = int(args[0]) if args.size() > 0 else 3
	var n_gioc: int = int(args[1]) if args.size() > 1 else 2
	var tot_tempo := 0.0
	for k in n_partite:
		var m := Motore.new()
		var gioc := []
		for i in n_gioc:
			gioc.append({"nome": "IA%d" % (i + 1), "ia": true})
		m.nuova_partita({"giocatori": gioc, "seme": 1000 + k * 31})
		var ias := []
		for i in n_gioc:
			ias.append(IA.new(2))
		var t0 := Time.get_ticks_msec()
		var decisioni := 0
		while not m.s["finita"] and decisioni < 3000:
			var r := m.richiesta()
			m.applica(ias[int(r["giocatore"])].scegli(m))
			decisioni += 1
		var dt := (Time.get_ticks_msec() - t0) / 1000.0
		tot_tempo += dt
		var cl := m.classifica()
		var riga := ""
		for x in cl:
			riga += "%s %d %s | " % [x["nome"], x["punti"], str(x["dettaglio"])]
		if m.s["solo"]:
			riga += " RIVALE %s" % str(m.s["punteggio_rivale"])
		print("partita %d: %.1fs, %d decisioni: %s" % [k, dt, decisioni, riga])
	print("tempo medio %.1fs" % (tot_tempo / n_partite))
	quit()
