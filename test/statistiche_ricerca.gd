## Righe finali di lente e quaderno nelle partite fra IA (per tarare il quaderno).
## Uso: -- [partite] [lato] [livello]
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var np: int = int(a[0]) if a.size() > 0 else 12
	var lato: String = a[1] if a.size() > 1 else "uccello"
	var liv: int = int(a[2]) if a.size() > 2 else 2
	var sl := 0.0
	var sq := 0.0
	var sp := 0.0
	var spr := 0.0
	var k := 0
	for p in np:
		var n: int = 2 + p % 3
		var gioc := []
		for i in n:
			gioc.append({"nome": "G%d" % i, "ia": true})
		var m := Motore.new()
		m.nuova_partita({"giocatori": gioc, "seme": 1000 + p * 7, "lato": lato})
		var ias := []
		for i in n:
			var ia := IA.new(liv)
			ia.rng.seed = p * 10 + i
			if OS.get_environment("QRIGA") != "": ia.P["q_riga"] = float(OS.get_environment("QRIGA"))
			if OS.get_environment("PESI") != "":
				var pj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("PESI")))
				for kk in pj: ia.P[kk] = float(pj[kk])
			ias.append(ia)
		var d := 0
		while not m.s["finita"] and d < 5000:
			var r := m.richiesta()
			m.applica(ias[int(r["giocatore"])].scegli(m))
			d += 1
		for g in m.s["giocatori"]:
			sl += g["lente"]["r"]
			sq += g["quaderno"]["r"]
			var pu := m.punteggio(g)
			sp += pu["totale"]
			spr += pu["ricerca"]
			k += 1
	print("lente media %.2f  quaderno medio %.2f  punti %.1f  ricerca %.1f" % [sl / k, sq / k, sp / k, spr / k])
	quit()
