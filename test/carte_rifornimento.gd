## Gioca ogni carta di Rifornimento Inaspettato in una situazione ricca e controlla che l'effetto si risolva.
extends SceneTree
var err := 0
func ok(c: bool, t: String) -> void:
	print("  ", "ok     " if c else "ERRORE ", t)
	if not c: err += 1
func _init() -> void:
	var ids := []
	for id in Dati.tutte_le_carte():
		if str(id).begins_with("3") or str(id).begins_with("21") or str(id).begins_with("22"):
			ids.append(str(id))
	ids.sort()
	for id in ids:
		for scelta in [0, 1]:
			var m := Motore.new()
			m.nuova_partita({"giocatori": [{"nome": "A"}, {"nome": "B", "ia": true}], "seme": 11 + scelta, "lato": "uccello"})
			var g: Dictionary = m.s["giocatori"][0]
			for r in g["risorse"]: g["risorse"][r] = 6
			g["idoli"] = ["i01"]
			g["slot"][0] = "i02"
			g["guardiani"] = [{"id": "g01", "usato": true}, {"id": "g02", "usato": false}]
			g["lente"] = {"r": 2, "c": 0}
			g["assistenti"] = [{"id": "a01", "oro": true, "stanco": false}]
			g["gioco"].append(m._nuova_istanza("0000"))
			g["gioco"].append(m._nuova_istanza("0101"))
			var uid := m._nuova_istanza(id)
			g["mano"].append(uid)
			m.s["turno"] = 0
			m.s["azione_fatta"] = false
			m._menu()
			var opz: Array = m.richiesta()["opzioni"].filter(func(o): return o.get("carta", "") == uid and o.get("tipo", "") == "carta")
			if opz.is_empty():
				ok(false, "%s non giocabile" % Dati.carta(id)["nome"])
				continue
			var log0: int = m.s["log"].size()
			m.applica(opz[0]["id"])
			var passi := 0
			while m.richiesta()["gestore"] != "menu" and passi < 40 and not m.s["finita"]:
				var o: Array = m.richiesta()["opzioni"]
				m.applica(o[mini(scelta, o.size() - 1)]["id"])
				passi += 1
			ok(passi < 40 and not g["mano"].has(uid), "%s (scelta %d): %s" % [Dati.carta(id)["nome"], scelta, " | ".join(m.s["log"].slice(log0).map(func(x): return str(x)))])
			for r in g["risorse"]:
				if g["risorse"][r] < 0: ok(false, "risorse negative con " + id)
	print("ERRORI: ", err)
	quit()
