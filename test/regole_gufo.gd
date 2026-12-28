## Controlli mirati sulle regole del Tempio del Gufo (Sentieri Tortuosi).
extends SceneTree
var err := 0
func ok(c: bool, t: String) -> void:
	print("  ", "ok     " if c else "ERRORE ", t)
	if not c: err += 1
func nuova(n: int = 2) -> Motore:
	var m := Motore.new()
	var gi := []
	for i in n: gi.append({"nome": "G%d" % i, "ia": false})
	m.nuova_partita({"giocatori": gi, "seme": 5, "lato": "gufo"})
	for g in m.s["giocatori"]:
		for r in g["risorse"]: g["risorse"][r] = 20
	m._menu()
	return m
func ids(m: Motore) -> Array:
	return m.richiesta()["opzioni"].map(func(o): return str(o["id"]))
func posa(m: Motore, l: Array, q: Array, la: Array = [-1, 0]) -> Dictionary:
	var g: Dictionary = m.s["giocatori"][int(m.s["turno"])]
	g["lente"] = {"r": l[0], "c": l[1]}
	g["quaderno"] = {"r": q[0], "c": q[1]}
	g["lanterna"] = {"r": la[0], "c": la[1]}
	m.s["azione_fatta"] = false
	m._menu()
	return g
func _init() -> void:
	print("GUFO: preparazione")
	for n in [2, 3, 4]:
		var x := nuova(n)
		ok(x.s["esp"].has("sentieri"), "%d giocatori: pezzi di Sentieri Tortuosi in gioco" % n)
		ok(x.s["tempio"]["pile"] == ([2, 2, 2, 1, 1, 1] if n < 4 else [3, 3, 3, 1, 1, 1]), "pile in cima " + str(x.s["tempio"]["pile"]))
		ok(x.s["gufo"].has("4_0") == (n >= 3) and x.s["bonus"].get("2_0", [""]).any(func(b): return b != "") == (n >= 3), "tessere solo da 3 giocatori")
		ok(x.s["passaggi"].size() == 6 and x.s["passaggi"][4]["premio"].is_empty() == (n < 3), "sei passaggi, uno con idolo solo da 3")
		ok(x.s["siti"]["l1e"]["idoli"].size() == 2 and x.s["siti"]["l1a"]["idoli"].size() == 1, "seconda riga di siti con due idoli")
	var m := nuova()
	ok(m.costo_scoperta("l1e") == {"bussola": 3, "moneta": 2} and m.costo_scoperta("l1a") == {"bussola": 3}, "esplorare la seconda riga costa 2 monete in più")
	ok(m.costo_spazio("c4", 1) == ["barca"] and m.costo_spazio("c3", 1) == ["stivale", "stivale"], "spazi del campo con viaggi propri")
	print("GUFO: percorso")
	var g := posa(m, [0, -1], [0, -1])
	ok(ids(m).has("ricerca:lente:0") and ids(m).has("ricerca:lente:1"), "dalla partenza si sale sulle due lastre")
	g = posa(m, [1, 0], [0, -1])
	ok(ids(m).has("ricerca:lente:0") and ids(m).has("ricerca:lente:1") and ids(m).has("gufo:1_0"), "dalla lastra sinistra: due ponti e la tessera da 1")
	g = posa(m, [1, 1], [0, -1])
	ok(not ids(m).has("ricerca:lente:0") and ids(m).has("ricerca:lente:1:1"), "dalla lastra destra solo il ponte tavoletta+freccia")
	ok(not ids(m).has("tempio:0"), "senza la quinta riga niente cima del tempio")
	g = posa(m, [5, 0], [0, -1])
	ok(ids(m).has("tempio:0") and ids(m).has("tempio:1") and not ids(m).has("tempio:3"), "dalla quinta riga: tessere da 1 e idoli")
	g = posa(m, [7, 0], [0, -1])
	ok(ids(m).has("tempio:3") and not ids(m).has("tempio:5"), "dalla settima: anche da 5")
	g = posa(m, [9, 0], [0, -1])
	ok(ids(m).has("tempio:5") and not ids(m).any(func(x): return x.begins_with("ricerca:lente")), "dalla nona: tutte; la lente non sale oltre")
	var t0: int = g["templi"].size()
	m.applica("tempio:5")
	ok(g["templi"].size() == t0 + 1 and g["gufi"] == 1 and m.s["tempio"]["pile"][5] == 0, "comprata la tessera da 10")
	print("GUFO: passaggi segreti e lanterna")
	m = nuova()
	g = posa(m, [5, 0], [2, 0])
	ok(ids(m).has("passaggio:2"), "dalla riga 5 sinistra si entra nel passaggio")
	var tav: int = g["risorse"]["tavoletta"]
	m.applica("passaggio:2")
	ok(g["lente"].has("pass") and g["lanterna"]["r"] == 0 and g["risorse"]["tavoletta"] == tav - 1 and g["templi"] == [1], "lente nel passaggio, lanterna alla partenza, tessera presa")
	m.s["azione_fatta"] = false
	m._menu()
	ok(not ids(m).any(func(x): return x.begins_with("ricerca:lente")) and ids(m).has("ricerca:lanterna:0"), "la lente non si muove più, la lanterna sì")
	ok(ids(m).has("ricerca:quaderno:0") or ids(m).any(func(x): return x.begins_with("ricerca:quaderno")), "il quaderno sale fino alla riga della lente")
	g["quaderno"] = {"r": 5, "c": 0}
	m._menu()
	ok(not ids(m).any(func(x): return x.begins_with("ricerca:quaderno")), "il quaderno non supera lente e lanterna")
	g["lanterna"] = {"r": 6, "c": 1}
	m._menu()
	ok(ids(m).any(func(x): return x.begins_with("ricerca:quaderno")), "con la lanterna più in alto il quaderno riparte")
	ok(m.passaggi_aperti(g).is_empty(), "un solo passaggio a testa")
	var altro: Dictionary = m.s["giocatori"][1]
	altro["lente"] = {"r": 5, "c": 0}
	ok(m.passaggi_aperti(altro).is_empty(), "il passaggio usato è chiuso per tutti")
	g["lanterna"] = {"r": 0, "c": -1}
	m.applica("ricerca:lanterna:0")
	ok(g["lanterna"]["r"] == 1, "la lanterna sale e prende il premio della sua riga")
	var p := m.punteggio(g)
	ok(p["ricerca"] == 8 + 1 + 7, "punti: lente nel passaggio (riga 5), lanterna (riga 1), quaderno (riga 5) = %d" % p["ricerca"])
	print("GUFO: spazio idolo delle tessere")
	g["gufi"] = 2
	g["idoli"] = ["it1"]
	m.s["azione_fatta"] = false
	m._menu()
	m.applica("idolo")
	ok(ids(m).has("g:0"), "due tessere del Gufo danno uno spazio idolo in più")
	var pt: int = m.punteggio(g)["idoli"]
	m.applica("g:1")
	ok(g["slot_gufo"].size() == 1 and m.punteggio(g)["idoli"] == pt, "l'idolo nello spazio del Gufo non costa punti")
	print("ERRORI: ", err)
	quit()
