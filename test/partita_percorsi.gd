## Partite automatiche su tutti i percorsi: controlla che finiscano e che ogni meccanica nuova scatti.
## Uso: -- [partite per percorso]
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var np: int = int(a[0]) if a.size() > 0 else 16
	var err := 0
	var capi := ["", "capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico"]
	for lato in (a[1].split(",") if a.size() > 1 else ["uccello", "serpente", "scimmia", "lucertola", "gufo", "ragno", "albero", "cascata"]):
		var conta := {}
		var punti := 0.0
		var quanti := 0
		var rmax := 0
		for k in np:
			var rg := RandomNumberGenerator.new()
			rg.seed = 900 + k
			var n: int = 1 + k % 4
			var gioc := []
			for i in n:
				gioc.append({"nome": "G%d" % i, "ia": true, "capo": "" if k % 3 else capi[(k + i) % 7]})
			var m := Motore.new()
			m.nuova_partita({"giocatori": gioc, "seme": 50 + k * 31, "lato": lato})
			var ia := IA.new(2)
			ia.profondita = 1
			var d := 0
			while not m.s["finita"] and d < 6000:
				var r := m.richiesta()
				if r.is_empty() or r["opzioni"].is_empty():
					print("ERRORE blocco ", lato, " ", k)
					err += 1
					break
				if r["gestore"] in ["scegli_bonus", "riscatta", "ass_riserva", "eruzione", "in_cima", "usa_idolo", "slot_idolo", "altare_carta", "effetto_artefatto", "camera_idolo", "pila_idoli", "sito_nascosto"]:
					conta[r["gestore"]] = conta.get(r["gestore"], 0) + 1
				var id: String = ia.scegli(m) if k % 2 == 0 else str(r["opzioni"][rg.randi() % r["opzioni"].size()]["id"])
				if id == "sconfiggi:ric": conta["guardiano_ricerca"] = conta.get("guardiano_ricerca", 0) + 1
				if id.begins_with("tempio:"): conta["tessere_tempio"] = conta.get("tessere_tempio", 0) + 1
				if id.begins_with("gufo:"): conta["gufo"] = conta.get("gufo", 0) + 1
				if id.begins_with("passaggio:"): conta["passaggio"] = conta.get("passaggio", 0) + 1
				if id.begins_with("ricerca:lanterna"): conta["lanterna"] = conta.get("lanterna", 0) + 1
				if id.begins_with("g:"): conta["slot_gufo"] = conta.get("slot_gufo", 0) + 1
				if id.begins_with("altare:"): conta["altare"] = conta.get("altare", 0) + 1
				if id == "ricerca:lente:-2": conta["scorciatoia"] = conta.get("scorciatoia", 0) + 1
				for g in m.s["giocatori"]:
					if int(g.get("oscure", 0)) > int(g["risorse"]["tavoletta"]) or int(g.get("oscure", 0)) < 0: print("ERRORE oscure"); err += 1
				m.applica(id)
				d += 1
				for g in m.s["giocatori"]:
					rmax = max(rmax, g["lente"]["r"])
					if g["quaderno"]["r"] > m.riga_esploratori(g): print("ERRORE quaderno avanti"); err += 1
					for x in g["risorse"]:
						if g["risorse"][x] < 0: print("ERRORE risorse negative ", lato, " ", id); err += 1
			if not m.s["finita"]: err += 1
			if k % 2 == 0 and n > 1:
				for g in m.s["giocatori"]:
					punti += m.punteggio(g)["totale"]
					quanti += 1
		print("%s: punti medi IA %.1f, riga massima %d, %s" % [lato, punti / max(1, quanti), rmax, str(conta)])
	print("ERRORI: ", err)
	quit(err)
