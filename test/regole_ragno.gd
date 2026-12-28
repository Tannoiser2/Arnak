## Controlli mirati sulle regole del Tempio del Ragno (Sentieri Tortuosi).
extends SceneTree
var err := 0
func ok(c: bool, t: String) -> void:
	print("  ", "ok     " if c else "ERRORE ", t)
	if not c: err += 1
func nuova(n: int = 2) -> Motore:
	var m := Motore.new()
	var gi := []
	for i in n: gi.append({"nome": "G%d" % i, "ia": false})
	m.nuova_partita({"giocatori": gi, "seme": 7, "lato": "ragno"})
	for g in m.s["giocatori"]:
		for r in g["risorse"]: g["risorse"][r] = 5
	m._menu()
	return m
func ids(m: Motore) -> Array:
	return m.richiesta()["opzioni"].map(func(o): return str(o["id"]))
func _init() -> void:
	print("RAGNO: riserva oscura")
	for n in [2, 3, 4]:
		var x := nuova(n)
		ok(x.s["oscure"] == [n, n, n, n, n, n, n] and x.s["altari"].size() == 5, "%d giocatori: %d tavolette oscure per spazio, cinque altari" % [n, n])
	var m := nuova()
	var g: Dictionary = m.s["giocatori"][0]
	m._prendi_oscura(g)
	ok(g["oscure"] == 1 and g["risorse"]["tavoletta"] == 6 and m.s["oscure"][0] == 1, "si prende dallo spazio più a sinistra e conta come tavoletta")
	m._paga(g, {"tavoletta": 5})
	ok(g["oscure"] == 1 and g["risorse"]["tavoletta"] == 1, "si spendono prima le tavolette normali")
	m._paga(g, {"tavoletta": 1})
	ok(g["oscure"] == 0 and m.s["oscure"] == [2, 2, 2, 2, 2, 2, 2], "usata come tavoletta normale torna nella riserva (da destra)")
	for k in 14: m._prendi_oscura(g)
	var t0: int = g["risorse"]["tavoletta"]
	m._prendi_oscura(g)
	ok(g["oscure"] == 14 and g["risorse"]["tavoletta"] == t0 + 1, "a riserva vuota si prende una tavoletta normale")
	print("RAGNO: altari")
	m = nuova()
	g = m.s["giocatori"][0]
	ok(not ids(m).any(func(x): return x.begins_with("altare:")), "senza tavolette oscure niente altari")
	m._prendi_oscura(g)
	m._menu()
	ok(not ids(m).any(func(x): return x.begins_with("altare:")), "con i segnalini alla partenza niente altari")
	g["lente"] = {"r": 2, "c": 0}
	m._menu()
	ok(ids(m).has("altare:4") and not ids(m).has("altare:3"), "dalla seconda riga solo l'altare più basso")
	var art: String = m.s["fila"]["artefatti"][0]
	m.applica("altare:4")
	ok(m.richiesta()["gestore"] == "altare_carta", "altare vuoto: si sceglie un artefatto della fila")
	m.applica("art:" + art)
	ok(m.s["altari"][4]["carta"] == art and m.s["altari"][4]["pile"][0] == 1 and g["oscure"] == 0, "l'artefatto resta sull'altare con la tavoletta sotto")
	ok(m.richiesta()["gestore"] == "effetto_artefatto", "si può usare subito l'effetto")
	m.applica("no")
	var p := m.punteggio(g)
	ok(p["altari"] == 2, "punti: altare da 2, nessuno spazio della riserva vuoto quindi nessuna penalità = %d" % p["altari"])
	m.s["oscure"] = [0, 0, 0, 2, 2, 2, 2]
	ok(m.penalita_oscure() == -2 and m.punteggio(g)["altari"] == 0, "con i primi tre spazi vuoti ogni tavoletta costa 2 punti")
	var g1: Dictionary = m.s["giocatori"][1]
	m.s["altari"][4]["pile"][1] = 2
	ok(m.punti_altari(0) == 0 and m.punti_altari(1) == 2, "la maggioranza prende i punti")
	m.s["altari"][4]["pile"][0] = 2
	ok(m.punti_altari(0) == 2 and m.punti_altari(1) == 2, "a pari merito tutti")
	m.s["altari"][4]["pile"][0] = 3
	g["oscure"] = 1
	g["risorse"]["tavoletta"] = 1
	g["lente"] = {"r": 5, "c": 0}
	m.s["turno"] = 0
	m.s["azione_fatta"] = false
	m._menu()
	ok(not ids(m).has("altare:4") and ids(m).has("altare:2"), "al massimo 3 tavolette per altare; più in alto si aprono altri altari")
	print("RAGNO: percorso")
	m = nuova()
	g = m.s["giocatori"][0]
	g["lente"] = {"r": 5, "c": 0}
	g["risorse"]["moneta"] = 5
	m.s["azione_fatta"] = false
	m._menu()
	ok(ids(m).has("ricerca:lente:0"), "da L5 si sale a L6")
	m.applica("ricerca:lente:0")
	while m.richiesta()["gestore"] != "menu": m.applica(ids(m)[0])
	ok(g["oscure"] >= 1, "la casella con il simbolo della riserva dà una tavoletta oscura")
	ok(m.punteggio(g)["ricerca"] == 14, "punti della casella, non della riga: %d" % m.punteggio(g)["ricerca"])
	print("RAGNO: effetti oscuri")
	m = nuova()
	g = m.s["giocatori"][0]
	ok(m.dati_sito("c3").has("oscuro") and m.dati_sito("l2d").has("oscuro"), "quattro siti con effetto oscuro")
	print("ERRORI: ", err)
	quit()
