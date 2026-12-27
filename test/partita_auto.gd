## Test headless: partite automatiche con scelte casuali, controlla che il motore non si blocchi.
extends SceneTree

func _init() -> void:
	var errori := 0
	for seme in range(1, 41):
		var m := Motore.new()
		var n: int = 1 + (seme % 4)
		var gioc := []
		for i in n:
			gioc.append({"nome": "G%d" % (i + 1), "ia": true})
		m.nuova_partita({"giocatori": gioc, "seme": seme * 7919})
		var passi := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = seme
		while not m.s["finita"] and passi < 20000:
			var r: Dictionary = m.richiesta()
			if r.is_empty():
				print("ERRORE: nessuna richiesta, seme ", seme)
				errori += 1
				break
			var opz: Array = r["opzioni"]
			if opz.is_empty():
				print("ERRORE: richiesta senza opzioni: ", r["testo"], " seme ", seme)
				errori += 1
				break
			# preferisce opzioni non "passa"/"fine" all'inizio, poi chiude
			var scelta = opz[rng.randi() % opz.size()]
			if r["gestore"] == "menu" and rng.randf() < 0.25:
				for o in opz:
					if o["id"] in ["passa", "fine"]:
						scelta = o
			m.applica(scelta["id"])
			passi += 1
		if not m.s["finita"]:
			print("ERRORE: partita non finita, seme ", seme, " passi ", passi, " ultima: ", m.richiesta().get("testo", ""))
			errori += 1
		else:
			var cl := m.classifica()
			print("seme %d (%d g): %s punti, %d passi%s" % [seme, n, str(cl.map(func(x): return x["punti"])), passi,
				(" rivale %d" % m.s["punteggio_rivale"]["totale"]) if m.s["solo"] else ""])
	print("ERRORI: ", errori)
	quit(1 if errori > 0 else 0)
