extends SceneTree
func _init() -> void:
	var m := Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": 4321})
	var ia := IA.new(2)
	var mostrati := 0
	var d := 0
	while not m.s["finita"] and d < 3000 and mostrati < 6:
		var r := m.richiesta()
		if r["gestore"] == "menu" and r["opzioni"].any(func(o): return str(o["id"]).begins_with("ricerca")) and d % 2 == 0:
			var g: Dictionary = m.s["giocatori"][int(r["giocatore"])]
			print("--- round %d giocatore %d risorse %s lente %d quad %d mano %s" % [m.s["round"], r["giocatore"], str(g["risorse"]), g["lente"]["r"], g["quaderno"]["r"], str(g["mano"].map(func(u): return Dati.carta(u)["nome"]))])
			var righe := []
			for o in r["opzioni"]:
				righe.append([ia._valuta_opzione(m, int(r["giocatore"]), str(o["id"]), 2), str(o["testo"]).left(60)])
			righe.sort_custom(func(a, b): return a[0] > b[0])
			for x in righe:
				print("  %.2f  %s" % x)
			mostrati += 1
		m.applica(ia.scegli(m))
		d += 1
	quit()
