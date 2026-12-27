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
				princ._avvia_partita({"giocatori": [{"nome": "Stefano", "capo": "professore"}, {"nome": "Prof. Kutil", "ia": true, "capo": "mistico"}, {"nome": "Ruby", "ia": true, "capo": "falconiera"}], "seme": 42})
	if f == 5 and modo == "regole":
		princ.get_child(princ.get_child_count() - 1)._mostra(8)
	if f == 6 and modo == "partita" and mosse > 0:
		var m: Motore = princ.tavolo.m
		var ia := IA.new(2)
		var k := 0
		while k < mosse and not m.s["finita"]:
			m.applica(ia.scegli(m))
			k += 1
		# riporta il turno a un umano in attesa
		princ.tavolo.aggiorna()
	if f == 25:
		root.get_viewport().get_texture().get_image().save_png(a[0])
		quit()
	return false
