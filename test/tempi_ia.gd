extends SceneTree
func _init() -> void:
	var m := Motore.new()
	m.nuova_partita({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": 4321})
	var ia := IA.new(2)
	for i in 60:
		m.applica(ia.scegli(m))
	while m.richiesta()["gestore"] != "menu":
		m.applica(ia.scegli(m))
	var N := 500
	var t := Time.get_ticks_usec()
	for i in N: m.s.duplicate(true)
	print("duplica tutto us ", (Time.get_ticks_usec() - t) / N)
	for k in m.s:
		if m.s[k] is Dictionary or m.s[k] is Array:
			t = Time.get_ticks_usec()
			for i in N: m.s[k].duplicate(true)
			print("   ", k, " ", (Time.get_ticks_usec() - t) / N)
	t = Time.get_ticks_usec()
	for i in N: m._menu()
	print("menu us ", (Time.get_ticks_usec() - t) / N, " opzioni ", m.richiesta()["opzioni"].size())
	t = Time.get_ticks_usec()
	for i in N: ia._valuta(m, 0)
	print("valuta us ", (Time.get_ticks_usec() - t) / N)
	t = Time.get_ticks_usec()
	for i in N: m.punteggio(m.s["giocatori"][0])
	print("punteggio us ", (Time.get_ticks_usec() - t) / N)
	t = Time.get_ticks_usec()
	for i in N: m.clona()
	print("clona ", (Time.get_ticks_usec() - t) / N)
	var mc := m.clona()
	t = Time.get_ticks_usec()
	for i in N: mc.nascondi(0, i)
	print("nascondi ", (Time.get_ticks_usec() - t) / N)
	t = Time.get_ticks_usec()
	for i in N: ReteValore.tratti(m, 0)
	print("tratti ", (Time.get_ticks_usec() - t) / N, " n=", ReteValore.tratti(m, 0).size())
	var x := ReteValore.tratti(m, 0)
	var w := []
	for i in x.size():
		var r := []
		for j in 32: r.append(randf())
		w.append(r)
	var b := []
	for j in 32: b.append(0.1)
	ReteValore.imposta({"w1": w, "b1": b, "w2": b, "b2": 0.0})
	t = Time.get_ticks_usec()
	for i in N: ReteValore.stima(x)
	print("stima ", (Time.get_ticks_usec() - t) / N)
	t = Time.get_ticks_usec()
	for o in m.richiesta()["opzioni"]:
		var c := ia._clona(m)
		var t2 := Time.get_ticks_usec()
		c.applica(o["id"])
		print("  applica ", o["id"], " ", Time.get_ticks_usec() - t2)
	quit()
