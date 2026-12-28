## Screenshot di prova: -- <file.png> <modo> [mosse]   modi: menu, regole, tutorial, partita
extends SceneTree
var f := 0
var princ
func _init() -> void:
	princ = load("res://scenes/principale.tscn").instantiate()
	root.add_child(princ)
func _process(_d: float) -> bool:
	f += 1
	var a := OS.get_cmdline_user_args()
	var modo: String = a[1] if a.size() > 1 else "partita"
	var mosse: int = int(a[2]) if a.size() > 2 else 0
	if f == 3:
		match modo:
			"regole":
				princ._mostra_regolamento()
			"tutorial":
				princ._avvia_tutorial()
			"partita":
				var capi: PackedStringArray = OS.get_environment("CAPI").split(",") if OS.get_environment("CAPI") != "" else PackedStringArray(["professore", "mistico", "falconiera"])
				var nomi := ["Stefano", "Prof. Kutil", "Ruby", "Dr. Ara"]
				var gioc := []
				for i in capi.size():
					gioc.append({"nome": nomi[i], "ia": i > 0, "capo": capi[i]})
				princ._avvia_partita({"giocatori": gioc, "seme": 42, "lato": a[3] if a.size() > 3 else "uccello"})
	if f == 5 and modo == "regole":
		princ.get_child(princ.get_child_count() - 1)._mostra(mosse if mosse > 0 else 8)
	if f == 6 and modo == "partita" and mosse > 0:
		var m: Motore = princ.tavolo.m
		var ia := IA.new(2)
		var k := 0
		while k < mosse and not m.s["finita"]:
			m.applica(ia.scegli(m))
			k += 1
		if a.size() > 4:   # ferma la partita davanti a una scelta: gestore indicato
			var g: Dictionary = m.s["giocatori"][0]
			m.s["turno"] = 0
			m.s["azione_fatta"] = false
			m.s["coda"] = []
			for x in g["risorse"]: g["risorse"][x] = 9
			g["idoli"] = ["i01", "i02"]
			g["lente"] = {"r": int(a[4]), "c": 0}
			g["quaderno"] = {"r": max(0, int(a[4]) - 1), "c": 0}
			m._menu()
			if a.size() > 5: m.applica(a[5])
		# riporta il turno a un umano in attesa
		princ.tavolo.aggiorna()
	if f == 25:
		root.get_viewport().get_texture().get_image().save_png(a[0])
		quit()
	return false
