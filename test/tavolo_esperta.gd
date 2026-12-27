## Il tavolo vero con IA esperte: controlla che i turni avanzino e la grafica resti fluida.
extends SceneTree
var princ
var f := 0
var peggio := 0
var t := 0
func _init() -> void:
	princ = load("res://scenes/principale.tscn").instantiate()
	root.add_child(princ)
func _process(_d: float) -> bool:
	f += 1
	var ora := Time.get_ticks_msec()
	if f > 10: peggio = max(peggio, ora - t)
	t = ora
	if f == 3:
		princ._avvia_partita({"giocatori": [{"nome": "Ruby", "ia": true, "livello_ia": 3}, {"nome": "Kutil", "ia": true, "livello_ia": 3}], "seme": 42})
	if f > 5 and ora > 60000:
		print("round ", princ.tavolo.m.s["round"], " righe diario ", princ.tavolo.m.s["log"].size(), " fotogramma peggiore ms ", peggio)
		root.get_viewport().get_texture().get_image().save_png("/tmp/esperta.png")
		quit()
	return false
