## Controlli mirati sulle regole dei percorsi Serpente, Scimmia e Lucertola.
extends SceneTree
var err := 0
func ok(c: bool, t: String) -> void:
	print("  ", "ok     " if c else "ERRORE ", t)
	if not c: err += 1
func nuova(lato: String, n: int = 2) -> Motore:
	var m := Motore.new()
	var gi := []
	for i in n: gi.append({"nome": "G%d" % i, "ia": false})
	m.nuova_partita({"giocatori": gi, "seme": 5, "lato": lato, "espansioni": ["capi", "promo"]})
	for g in m.s["giocatori"]:
		for r in g["risorse"]: g["risorse"][r] = 20
	m._menu()
	return m
func ids(m: Motore) -> Array:
	return m.richiesta()["opzioni"].map(func(o): return str(o["id"]))
func posa(m: Motore, l: Array, q: Array) -> Dictionary:
	var g: Dictionary = m.s["giocatori"][int(m.s["turno"])]
	g["lente"] = {"r": l[0], "c": l[1]}
	g["quaderno"] = {"r": q[0], "c": q[1]}
	m.s["azione_fatta"] = false
	m._menu()
	return g
func _init() -> void:
	print("SERPENTE")
	for n in [2, 3, 4]:
		var x := nuova("serpente", n)
		ok(x.s["soccorso"].size() == n and x.s["assistenti"].map(func(p): return p.size()) == [4, 4, 7 - n], "%d giocatori: soccorso e pile %s" % [n, str(x.s["assistenti"].map(func(p): return p.size()))])
		ok(x.s["bonus"]["7_0"].filter(func(b): return b != "").size() == (2 if n == 2 else 3), "tessere della riga 7")
	var m := nuova("serpente")
	var g := posa(m, [3, 0], [0, -1])
	ok(not ids(m).has("ricerca:lente:0"), "senza idolo il ponte è chiuso")
	g["idoli"] = ["x"]
	m._menu()
	ok(ids(m).has("ricerca:lente:0"), "con un idolo nelle casse il ponte si apre")
	m.applica("ricerca:lente:0")
	ok(g["idoli"].is_empty() and m.richiesta()["gestore"] == "riscatta", "l'idolo si paga e si sceglie chi soccorrere: " + m.richiesta()["gestore"])
	m.applica(ids(m)[0])
	ok(g["assistenti"].size() == 1 and g["assistenti"][0]["stanco"] and m.s["soccorso"].size() == 1, "l'assistente arriva stanco")
	m = nuova("serpente")
	g = posa(m, [6, 0], [0, -1])
	m.applica("ricerca:lente:0")
	ok(m.richiesta()["gestore"] == "scegli_bonus" and ids(m).size() == 2, "riga 7: si sceglie una tessera")
	m.applica(ids(m)[0])
	ok(m.s["bonus"]["7_0"].filter(func(b): return b != "").size() == 1, "ne resta una")
	print("SCIMMIA")
	m = nuova("scimmia")
	ok(int(Dati.carta(m.s["artefatto_ricerca"])["costo"]) == 3, "artefatto da 3 bussole: " + Dati.carta(m.s["artefatto_ricerca"])["nome"])
	g = posa(m, [2, 0], [2, 0])
	ok(m.passi_ricerca(g, "lente") == [[0, 0]], "da sinistra solo il ponte dell'auto")
	g = posa(m, [2, 1], [2, 1])
	ok(m.passi_ricerca(g, "lente") == [[0, 0], [0, 1]], "dal centro entrambi i ponti")
	g = posa(m, [3, 0], [3, 0])
	ok(not ids(m).has("ricerca:quaderno:0"), "il quaderno non supera la lente")
	m.applica("ricerca:lente:0")
	ok(int(g["lente"]["r"]) == 5 and m.richiesta()["gestore"] == "effetto_artefatto", "la lente sale all'artefatto e può usarlo")
	m.applica("no")
	m.s["azione_fatta"] = false
	m._menu()
	m.applica("ricerca:quaderno:0")
	ok(int(g["quaderno"]["r"]) == 4, "il quaderno passa dalla riga 4")
	ok(m.punteggio(g)["ricerca"] == 5 + 2, "punti 5 + 2: %d" % m.punteggio(g)["ricerca"])
	m = nuova("scimmia")
	g = posa(m, [7, 1], [0, -1])
	var t := ids(m).filter(func(x): return x.begins_with("tempio"))
	ok(t == ["tempio:3", "tempio:4", "tempio:5"], "due righe sotto: solo tessere da 2 " + str(t))
	g = posa(m, [8, 1], [0, -1])
	t = ids(m).filter(func(x): return x.begins_with("tempio"))
	ok(t.size() == 5 and not t.has("tempio:0") and ids(m).has("ricerca:lente:-1"), "una riga sotto: tessere da 6 e da 2, o il tempio")
	g = posa(m, [6, 0], [0, -1])
	var mano: int = g["mano"].size()
	m.applica("ricerca:lente:0")
	ok(m.richiesta()["gestore"] == "brucia", "riga 7: si paga una carta dalla mano")
	m.applica(ids(m)[0])
	ok(int(g["lente"]["r"]) == 7 and g["mano"].size() == mano - 1, "e poi si avanza")
	m = nuova("scimmia")
	g = posa(m, [5, 0], [5, 1])
	m.applica("ricerca:lente:0")
	ok(m.richiesta()["gestore"] == "scegli_bonus", "riga 6: pila segreta")
	print("LUCERTOLA")
	m = nuova("lucertola")
	var gr: Dictionary = m.s["guardiano_ricerca"]
	ok(gr["id"] != "" and not gr["rivelato"] and m.s["idoli_avanzati"].size() == 4, "guardiano coperto, 4 idoli avanzati")
	g = posa(m, [3, 1], [2, 0])
	m.applica("ricerca:lente:0")
	ok(gr["rivelato"], "la lente rivela il guardiano")
	g = posa(m, [4, 0], [4, 0])
	ok(m.passi_ricerca(g, "lente").is_empty() and m.passi_ricerca(g, "quaderno").is_empty(), "nessuno passa")
	ok(ids(m).has("sconfiggi:ric"), "si può sconfiggere: " + str(m.costo_guardiano(gr["id"])))
	var paure: int = g["gioco"].size()
	var c := m.clona()
	var cg: Dictionary = c.s["giocatori"][int(m.s["turno"])]
	var prima: int = cg["mazzo"].size() + cg["mano"].size() + cg["gioco"].size()
	c._fine_round()
	ok(cg["mazzo"].size() + cg["mano"].size() + cg["gioco"].size() == prima + 2, "fine round: una Paura per segnalino")
	m.applica("sconfiggi:ric")
	var giri := 0
	while m.richiesta()["gestore"] != "menu" and giri < 9:
		m.applica(ids(m)[0])
		giri += 1
	ok(gr["sconfitto"] and g["guardiani"].size() == 1, "guardiano sconfitto e preso")
	ok(not m.passi_ricerca(g, "lente").is_empty(), "la strada è libera")
	m = nuova("lucertola")
	m.s["guardiano_ricerca"]["sconfitto"] = true
	var sid := "l1a"
	m.s["siti"][sid].merge({"scoperto": true, "tessera": m.s["pile"]["siti1"].pop_front(), "guardiano": m.s["pile"]["guardiani"].pop_front(), "idoli": []}, true)
	g = posa(m, [7, 0], [5, 0])
	m.applica("ricerca:quaderno:1")
	giri = 0
	while m.richiesta()["gestore"] in ["pagamento"] and giri < 5:
		m.applica(ids(m)[0])
		giri += 1
	ok(m.richiesta()["gestore"] == "eruzione", "eruzione: " + m.richiesta()["gestore"])
	m.applica("sito:" + sid)
	giri = 0
	while m.richiesta()["gestore"] != "menu" and giri < 9:
		m.applica(ids(m)[0])
		giri += 1
	ok(not m.s["siti"][sid]["scoperto"] and m.s["siti"][sid]["guardiano"] == "" and m.s["siti"][sid]["idoli"][0] != "" and m.s["idoli_avanzati"].size() == 3, "sito cancellato, nuovo idolo, si può riscoprire")
	g = posa(m, [8, 0], [0, -1])
	g["tempio_pos"] = 0
	ok(m.punteggio(g)["ricerca"] == 28, "primo al tempio: 28 punti")
	print("ERRORI: ", err)
	quit(err)
