## Regole dei percorsi della Spedizione Scomparsa: Tempio dell'Albero e Tempio della Cascata.
extends SceneTree

var err := 0

func ok(c: bool, t: String) -> void:
	if c:
		print("ok   ", t)
	else:
		print("ERRORE ", t)
		err += 1

func ids(m: Motore) -> Array:
	return m.richiesta().get("opzioni", []).map(func(o): return str(o["id"]))

func pulisci(m: Motore) -> void:
	m.s["richiesta"] = {}
	m.s["coda"] = []
	m.s["azione_fatta"] = false
	m.s["turno"] = 0

func _init() -> void:
	# ---------------------------------------------------------------- Albero
	var m := Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "A"}, {"nome": "B"}, {"nome": "C"}], "seme": 11, "lato": "albero"})
	ok(m.s["pile_idoli"].size() == 2 and m.s["pile_idoli"]["3"].size() == 3, "Albero: due pile coperte di idoli, uno per giocatore")
	ok(m.s["camere"]["3"] == [-1, -1, -1, -1], "Albero: camere degli idoli vuote")
	var g: Dictionary = m.s["giocatori"][0]
	pulisci(m)
	g["idoli"] = ["i01"]
	m._arriva_ricerca(0, "lente", 3, 0)
	m._esegui()
	ok(m.richiesta().get("gestore", "") == "camera_idolo", "La lente nella camera: si può offrire un idolo")
	var monete: int = g["risorse"]["moneta"]
	m.applica("1")
	ok(g["idoli"].is_empty() and int(m.s["camere"]["3"][1]) == 0, "L'idolo resta nella camera e occupa lo spazio")
	pulisci(m)
	var h: Dictionary = m.s["giocatori"][1]
	h["idoli"] = ["i02"]
	m._spingi([{"speciale": "camera_idolo", "riga": 3}], {"g": 1})
	m._esegui()
	ok(not ids(m).has("1") and ids(m).has("0"), "Chi arriva dopo non usa gli spazi già occupati")
	pulisci(m)
	var prima: int = g["idoli"].size()
	m._arriva_ricerca(0, "quaderno", 3, 0)
	m._esegui()
	ok(m.richiesta().get("gestore", "") == "pila_idoli" and ids(m).size() == 3, "Il quaderno guarda la pila degli idoli")
	m.applica(ids(m)[0])
	ok(g["idoli"].size() == prima + 1 and m.s["pile_idoli"]["3"].size() == 2, "Prende un idolo e il suo effetto")
	# tessere tempio anticipate con un segnalino qualsiasi
	pulisci(m)
	g["lente"] = {"r": 2, "c": 0}
	g["quaderno"] = {"r": 7, "c": 0}
	for x in g["risorse"]: g["risorse"][x] = 9
	g["viaggio"] = ["aereo", "aereo"]
	var temp: Array = m.opzioni_ricerca(g, {}, "qualsiasi", false).filter(func(o): return str(o["id"]).begins_with("tempio:")).map(func(o): return str(o["testo"]))
	ok(temp.any(func(t): return t.contains("6 punti")) and not temp.any(func(t): return t.contains("11 punti")), "Quaderno in riga 7: tessere da 6 e da 2 (non da 11)")
	g["quaderno"] = {"r": 6, "c": 0}
	temp = m.opzioni_ricerca(g, {}, "qualsiasi", false).filter(func(o): return str(o["id"]).begins_with("tempio:")).map(func(o): return str(o["testo"]))
	ok(temp.size() > 0 and temp.all(func(t): return t.contains("2 punti")), "In riga 6: solo tessere da 2")
	ok(temp.any(func(t): return t.contains("aereo")), "Una delle tessere costa anche un viaggio in aereo")
	# porta della riga 6: serve un artefatto da esiliare
	g["lente"] = {"r": 5, "c": 0}
	g["quaderno"] = {"r": 0, "c": -1}
	g["mano"] = []
	g["gioco"] = []
	var op6: Array = m.opzioni_ricerca(g, {}, "lente", false).filter(func(o): return str(o["id"]).begins_with("ricerca:lente"))
	ok(op6.is_empty(), "Senza artefatti la porta della riga 6 resta chiusa")
	var art := ""
	for id in Dati.tutte_le_carte():
		if Dati.carta(id)["tipo"] == "artefatto":
			art = m._nuova_istanza(id)
			break
	g["gioco"] = [art]
	op6 = m.opzioni_ricerca(g, {}, "lente", false).filter(func(o): return str(o["id"]).begins_with("ricerca:lente"))
	ok(op6.size() == 1, "Con un artefatto nell'area di gioco si può aprire")
	m._azione_ricerca(0, "lente", 0, {}, false, [], 0)
	m._esegui()
	ok(int(g["lente"]["r"]) == 6 and g["gioco"].is_empty(), "La lente sale e l'artefatto va in esilio")

	# ---------------------------------------------------------------- Cascata
	m = Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "A"}, {"nome": "B"}], "seme": 3, "lato": "cascata"})
	g = m.s["giocatori"][0]
	ok(m.s["sito_nascosto"].size() == 2, "Cascata: un sito nascosto per giocatore")
	pulisci(m)
	for x in g["risorse"]: g["risorse"][x] = 9
	g["viaggio"] = ["stivale", "stivale", "stivale"]
	g["lente"] = {"r": 2, "c": 0}
	var c3: Array = m.passi_ricerca(g, "lente")
	ok(c3.size() == 1 and c3[0][1] == 0, "Cateratta: vale un solo costo alla volta")
	m._azione_ricerca(0, "lente", 0, {}, false, [], 0)
	m._esegui()
	ok(int(m.s["cateratte"]["3_0"]) == 1, "Dopo l'arrivo la tessera cascata scivola")
	var h2: Dictionary = m.s["giocatori"][1]
	h2["lente"] = {"r": 2, "c": 0}
	c3 = m.passi_ricerca(h2, "lente")
	ok(c3.size() == 1 and c3[0][1] == 1, "Chi arriva dopo paga l'altro costo")
	# sito nascosto
	pulisci(m)
	var n1: int = m.s["pile"]["siti1"].size()
	m._arriva_ricerca(0, "lente", 4, 0)
	m._esegui()
	ok(m.richiesta().get("gestore", "") == "sito_nascosto", "La lente dietro la cascata sceglie un sito nascosto")
	var scelto: String = ids(m)[0]
	m.applica(scelto)
	ok(m.s["sito_nascosto"].size() == 1 and m.s["pile"]["siti1"].back() == scelto and m.s["pile"]["siti1"].size() == n1 + 1, "Il sito va in fondo alla pila")
	pulisci(m)
	# il quaderno sale accanto al sito nascosto
	g["quaderno"] = {"r": 4, "c": 1}
	ok(m.passi_ricerca(g, "quaderno").size() > 0, "Con la lente sul sito nascosto il quaderno può salire alla riga 5")
	ok(m.riga_dopo(g, "lente") == 6, "Dalla cascata la lente va direttamente alla riga 6")
	# scorciatoia
	g["lente"] = {"r": 7, "c": 0}
	g["idoli"] = ["i03"]
	var sc: Array = m.opzioni_ricerca(g, {}, "lente", false).filter(func(o): return str(o["id"]) == "ricerca:lente:-2")
	ok(sc.size() == 1, "Dalla riga 7 la lente può prendere la scorciatoia")
	m._azione_ricerca(0, "lente", -2, {}, false, [], 0)
	m._esegui()
	ok(int(g["lente"]["r"]) == 9 and g["idoli"].is_empty(), "La scorciatoia porta al tempio e costa un idolo")
	print("ERRORI: ", err)
	quit(err)
