## Partita dell'IA esperta (anche con i capi e in 3): tempi per decisione ed errori.
extends SceneTree
func _init() -> void:
	for cfg in [["", ""], ["professore", "mistico", "falconiera"]]:
		var m := Motore.new()
		m.nuova_partita({"giocatori": cfg.map(func(c): return {"nome": "x" + c, "ia": true, "capo": c}), "seme": 88})
		var ia := IA.new(3)
		var tt := []
		while not m.s["finita"] and m.s["round"] < 3:
			ia.inizia(m)
			var t := Time.get_ticks_msec()
			var passo := 0
			while true:
				var t1 := Time.get_ticks_msec()
				var fine := ia.pensa(22)
				passo = max(passo, Time.get_ticks_msec() - t1)
				if fine: break
			tt.append([Time.get_ticks_msec() - t, passo])
			m.applica(ia.scelta())
		var lunghi := tt.filter(func(x): return x[0] > 5)
		print(cfg.size(), " giocatori: decisioni ", tt.size(), " pensate ", lunghi.size(), " media ms ", lunghi.reduce(func(a, x): return a + x[0], 0) / max(1, lunghi.size()),
			" max ", tt.map(func(x): return x[0]).max(), " blocco max ", tt.map(func(x): return x[1]).max(), " punti ", m.s["round"])
	quit()
