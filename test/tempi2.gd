extends SceneTree
class MC extends Motore:
	static var t := {}
	static var n := {}
	func applica(id) -> bool:
		var g: String = s["richiesta"]["gestore"] + ":" + str(id).get_slice(":", 0)
		var a := Time.get_ticks_usec()
		var r := super(id)
		t[g] = t.get(g, 0) + Time.get_ticks_usec() - a
		n[g] = n.get(g, 0) + 1
		return r
	func _menu() -> void:
		var a := Time.get_ticks_usec()
		super()
		t["_menu"] = t.get("_menu", 0) + Time.get_ticks_usec() - a
		n["_menu"] = n.get("_menu", 0) + 1
	func clona() -> Motore:
		var a := Time.get_ticks_usec()
		var c := MC.new()
		for k in s:
			var v = s[k]
			if k == "log": c.s[k] = []
			elif v is Dictionary or v is Array: c.s[k] = v.duplicate(true)
			else: c.s[k] = v
		t["_clona"] = t.get("_clona", 0) + Time.get_ticks_usec() - a
		n["_clona"] = n.get("_clona", 0) + 1
		return c
class IC extends IA:
	static var t := 0
	static var n := 0
	func _valuta(m: Motore, gi: int) -> float:
		var a := Time.get_ticks_usec()
		var v := super(m, gi)
		t += Time.get_ticks_usec() - a
		n += 1
		return v
func _init() -> void:
	Dati.carica()
	ReteValore.imposta(JSON.parse_string(FileAccess.get_file_as_string("/home/claude/allena/dati/pesi_0.json")))
	var m := MC.new()
	m.nuova_partita({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": 4321})
	var ia := IC.new(2)
	ia.usa_rete = true
	ia.profondita = 1
	var t0 := Time.get_ticks_usec()
	var d := 0
	while not m.s["finita"]:
		m.applica(ia.scegli(m))
		d += 1
	print("tot ms ", (Time.get_ticks_usec() - t0) / 1000, " decisioni ", d, " valuta ", IC.n, " ms ", IC.t / 1000)
	var ks := MC.t.keys()
	ks.sort_custom(func(a, b): return MC.t[a] > MC.t[b])
	for k in ks.slice(0, 22):
		print("%-28s n %5d  ms %6.1f  us %d" % [k, MC.n[k], MC.t[k] / 1000.0, MC.t[k] / MC.n[k]])
	quit()
