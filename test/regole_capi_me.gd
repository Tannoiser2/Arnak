## Regole dei capi della Spedizione Scomparsa: Giornalista e Meccanica.
extends SceneTree

var err := 0

func ok(c: bool, t: String) -> void:
	if c:
		print("ok   ", t)
	else:
		print("ERRORE ", t)
		err += 1

func opzione(m: Motore, inizio: String) -> String:
	for o in m.richiesta().get("opzioni", []):
		if str(o["id"]).begins_with(inizio):
			return str(o["id"])
	return ""

func _init() -> void:
	# ---------------------------------------------------------------- Meccanica
	var m := Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "Mec", "capo": "meccanica"}, {"nome": "Gio", "capo": "giornalista"}], "seme": 77})
	var g: Dictionary = m.s["giocatori"][0]
	ok(g["mazzo"].size() + g["mano"].size() == 6, "Meccanica: 4 carte iniziali e 2 Paure")
	ok(g["rotelle_squadra"].size() == 2 and g["rotelle_round"].size() == 2, "Meccanica: coppie di rotelle per i round III e V e per Lavoro di Squadra")
	var r := m.richiesta()
	ok(r.get("gestore", "") == "rotella" and int(r["giocatore"]) == 0, "Round I: la Meccanica sceglie una rotella d'oro")
	var id: String = str(r["opzioni"][0]["id"])
	var rid: String = id.get_slice(":", 0)
	var spazio: int = int(id.get_slice(":", 1))
	m.applica(id)
	ok(m.rotelle_oro(g) == 1 and g["macchina"]["oro"][spazio] == rid, "La rotella è nello spazio scelto")
	# ingranaggio d'argento: alla prima rotazione arrivano a destra moneta e barca
	m.s["richiesta"] = {}
	g["macchina"]["oro"] = [null, null, null, null]
	g["macchina"]["rot"] = 0
	m._ingranaggio(0, "argento")
	var testi: Array = m.richiesta()["opzioni"].map(func(o): return o["testo"])
	ok(testi.size() == 2 and str(testi).contains("moneta") and str(testi).contains("barca"), "Prima rotazione: moneta oppure barca (%s)" % str(testi))
	var monete: int = g["risorse"]["moneta"]
	m.applica("s0")
	ok(int(g["risorse"]["moneta"]) == monete + 1, "La rotella della moneta dà 1 moneta")
	# ingranaggio d'oro con una rotella nello spazio che arriva a destra
	m.s["coda"] = []
	m.s["richiesta"] = {}
	g["macchina"]["oro"][posmod(1 - 2, 4)] = "r8"
	m._ingranaggio(0, "oro")
	var ids: Array = m.richiesta()["opzioni"].map(func(o): return str(o["id"]))
	ok(ids == ["oro", "due"], "Ingranaggio d'oro: rotella d'oro oppure entrambe le rotelle d'argento")
	var frecce: int = g["risorse"]["freccia"]
	m.applica("oro")
	ok(int(g["risorse"]["freccia"]) == frecce + 1, "La rotella d'oro della freccia dà 1 freccia")
	m.s["coda"] = []
	m.s["richiesta"] = {}
	m._ingranaggio(0, "oro")   # spazio vuoto: solo una rotella d'argento
	ids = m.richiesta()["opzioni"].map(func(o): return str(o["id"]))
	ok(ids.size() == 2 and ids[0].begins_with("s"), "Ingranaggio d'oro su uno spazio vuoto: una rotella d'argento")
	m.s["richiesta"] = {}
	# Rusty al round III
	m.s["round"] = 3
	m._inizio_round(g)
	ok(g["assistenti"].any(func(a): return a["id"] == "rusty"), "Round III: arriva Rusty")
	ok(m.n_assistenti(g) == 0, "Rusty non conta per il limite di due assistenti")
	ok(m.s["coda"].size() > 0, "Round III: nuova coppia di rotelle d'oro")
	m.s["coda"] = []
	# tabella di Armeggiare
	g["macchina"]["oro"] = ["r1", "r2", "r3", null]
	m.s["richiesta"] = {}
	m._spingi([{"speciale": "tabella", "conta": "rotelle_oro", "righe": [[1, [{"g": {"moneta": 1}}]], [2, [{"g": {"bussola": 1}}]], [3, [{"g": {"tavoletta": 1}}]]]}], {"g": 0})
	m._esegui()
	ok(m.richiesta().get("opzioni", []).size() == 3, "Armeggiare con 3 rotelle: tre opzioni")

	# ---------------------------------------------------------------- Giornalista
	m = Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "Gio", "capo": "giornalista"}, {"nome": "B", "capo": "capitano"}], "seme": 5})
	g = m.s["giocatori"][0]
	var tab := Dati.tabellone(m.s["lato"])
	ok(m.s["articoli"].size() == tab["livello1"].size() + tab["livello2"].size(), "Un articolo sotto ogni sito di livello I e II")
	ok(int(g["speciali"]) == 3, "In due giocatori 3 articoli di approfondimento")
	ok(g["giornali"].size() == 2 and g["giornali"][0]["id"] != g["giornali"][1]["id"], "Due giornali diversi")
	ok(g["slot"].size() == 5 and g["slot_chiusi"] == [3, 4] and not m.slot_libero({"slot": [1, 1, 1, null, null], "slot_chiusi": g["slot_chiusi"]}), "Spazi idolo: 3 sulla plancia e 2 blu dei giornali ancora chiusi")
	# il quaderno sale una riga sopra la lente
	g["lente"] = {"r": 1, "c": 0}
	g["quaderno"] = {"r": 1, "c": 0}
	ok(m.passi_ricerca(g, "quaderno").size() > 0, "Il quaderno può salire sopra la lente")
	g["quaderno"] = {"r": 2, "c": 0}
	ok(m.passi_ricerca(g, "quaderno").is_empty(), "Ma non più di una riga")
	# scrivere un articolo
	var sid: String = tab["livello1"][0]["id"]
	m.s["siti"][sid]["scoperto"] = true
	m.s["siti"][sid]["spazi"][0] = 0
	g["archeologi"][0] = sid
	g["viaggio"] = ["aereo"]
	m.s["richiesta"] = {}
	m.s["coda"] = []
	m._menu()
	var oa := opzione(m, "articolo:" + sid)
	ok(oa != "", "Con un archeologo sul sito si può scrivere l'articolo")
	m.applica(oa)
	ok(int(g["articoli"]) == 1 and not m.s["articoli"].has(sid), "Articolo scritto e tolto dal sito")
	ok(m.opzioni_pubblica(g, true).size() > 0, "Con un articolo si può pubblicare")
	# riga centrale chiusa finché la prima non è completa
	ok(not m.riga_giornale_aperta(g, 0, 1), "La riga centrale di un giornale è chiusa all'inizio")
	g["articoli"] = 4
	g["risorse"]["moneta"] = 5
	g["risorse"]["bussola"] = 5
	for t in 2:
		for c in 2:
			m.s["richiesta"] = {}
			m.s["coda"] = []
			m.s["azione_fatta"] = false
			m._pubblica(0, t, 0, c)
			m.s["coda"] = []
	ok(not g["slot_chiusi"].has(3), "Prima riga completa su entrambi i giornali: si apre lo spazio blu")
	ok(m.riga_giornale_aperta(g, 0, 1), "E si apre la riga centrale")
	ok(int(g["articoli"]) == 0, "Gli articoli pubblicati si spendono")
	print("ERRORI: ", err)
	quit(err)
