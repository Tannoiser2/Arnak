## Profilo medio della IA (vincitore) da confrontare con le statistiche BGA dei migliori.
## Uso: -- <partite> <livello>
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var np: int = int(a[0]) if a.size() > 0 else 10
	var liv: int = int(a[1]) if a.size() > 1 else 2
	var somma := {}
	var tutti := 0.0
	for k in np:
		var m := Motore.new()
		m.nuova_partita({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": 777 + k * 53})
		var ias := [IA.new(liv), IA.new(liv)]
		var d := 0
		while not m.s["finita"] and d < 4000:
			m.applica(ias[int(m.richiesta()["giocatore"])].scegli(m))
			d += 1
		var cl := m.classifica()
		var g: Dictionary = m.s["giocatori"][cl[0]["i"]]
		var det: Dictionary = cl[0]["dettaglio"]
		tutti += cl[0]["punti"] + cl[1]["punti"]
		var x := det.duplicate()
		x["guardiani_n"] = g["guardiani"].size()
		x["idoli_n"] = m.idoli_tot(g)
		x["lente_r"] = g["lente"]["r"]
		x["quaderno_r"] = g["quaderno"]["r"]
		x["assistenti"] = g["assistenti"].size()
		var ogg := 0
		var art := 0
		for z in ["mazzo", "mano", "gioco"]:
			for u in g[z]:
				var t: String = Dati.carta(u).get("tipo", "")
				if t == "oggetto": ogg += 1
				elif t == "artefatto": art += 1
		for r in g["risorse"]:
			x["fine_" + r] = g["risorse"][r]
		x["siti_scoperti"] = 0
		for sid in m.s["siti"]:
			if m.s["siti"][sid].get("scoperto", false) and m.s["siti"][sid]["livello"] > 0:
				x["siti_scoperti"] += 1
		x["oggetti"] = ogg
		x["artefatti"] = art
		for key in x:
			somma[key] = somma.get(key, 0.0) + float(x[key])
	var out := "media vincitore (%d partite, livello %d): " % [np, liv]
	for key in somma:
		out += "%s %.1f · " % [key, somma[key] / np]
	print(out)
	print("media di tutti i giocatori: %.1f" % (tutti / (2.0 * np)))
	quit()
