## Avvia una partita di prova, gioca qualche mossa con la IA e salva uno screenshot.
extends SceneTree
var fotogrammi := 0
var princ
func _init() -> void:
	var scena = load("res://scenes/principale.tscn").instantiate()
	root.add_child(scena)
	princ = scena
func _process(_d: float) -> bool:
	fotogrammi += 1
	var args := OS.get_cmdline_user_args()
	var mosse: int = int(args[1]) if args.size() > 1 else 0
	if fotogrammi == 3 and princ.tavolo == null:
		princ._avvia_partita({"giocatori": [{"nome": "Stefano"}, {"nome": "Prof. Kutil", "ia": true}], "seme": 42})
	if fotogrammi == 6 and princ.tavolo and mosse > 0:
		var m: Motore = princ.tavolo.m
		var ia := IA.new(2)
		for k in mosse:
			if m.s["finita"]:
				break
			m.applica(ia.scegli(m))
	if fotogrammi == 20:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(args[0] if args.size() > 0 else "/tmp/shot.png")
		quit()
	return false
