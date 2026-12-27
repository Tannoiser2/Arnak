extends SceneTree
func _init() -> void:
	var err := 0
	for f in ["res://scripts/gui/stile.gd", "res://scripts/gui/vista_mappa.gd", "res://scripts/gui/tavolo.gd", "res://scripts/gui/principale.gd", "res://scripts/gui/regolamento.gd", "res://scripts/gui/tutorial.gd", "res://scripts/rete/rete.gd", "res://scripts/rete/menu_online.gd", "res://scripts/ia/ia.gd", "res://scripts/motore/motore.gd"]:
		var s = load(f)
		var ok: bool = s != null and s.can_instantiate()
		if not ok:
			err += 1
		print(f, " -> ", "ok" if ok else "ERRORE")
	quit(err)
