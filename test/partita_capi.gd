## Partite automatiche con i capi spedizione (IA contro IA e scelte casuali).
extends SceneTree
func _init() -> void:
	var capi := ["capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico", "giornalista", "meccanica"]
	var err := 0
	for seme in range(1, 33):
		var m := Motore.new()
		var n: int = 2 + seme % 3
		var gioc := []
		for i in n:
			gioc.append({"nome": capi[(seme + i) % 8], "ia": true, "capo": capi[(seme + i) % 8]})
		m.nuova_partita({"giocatori": gioc, "seme": seme * 131})
		var rng := RandomNumberGenerator.new()
		rng.seed = seme
		var ias := []
		for i in n:
			ias.append(IA.new(2))
		var k := 0
		while not m.s["finita"] and k < 4000:
			var r := m.richiesta()
			if r.is_empty() or r["opzioni"].is_empty():
				print("ERRORE blocco seme ", seme, " ", r.get("testo", ""))
				err += 1
				break
			var id: String
			if seme % 2 == 0:
				id = ias[int(r["giocatore"])].scegli(m)
			else:
				var o = r["opzioni"][rng.randi() % r["opzioni"].size()]
				if r["gestore"] == "menu" and rng.randf() < 0.2:
					for x in r["opzioni"]:
						if x["id"] in ["passa", "fine"]:
							o = x
				id = str(o["id"])
			m.applica(id)
			k += 1
		if not m.s["finita"]:
			print("ERRORE non finita seme ", seme, " ", m.richiesta().get("testo", ""))
			err += 1
		else:
			print("seme %d: %s" % [seme, str(m.classifica().map(func(x): return "%s %d" % [x["nome"], x["punti"]]))])
	print("ERRORI: ", err)
	quit(err)
