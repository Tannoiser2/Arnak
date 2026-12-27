extends SceneTree
func _init() -> void:
	for f in ["res://scripts/gui/stile.gd", "res://scripts/gui/vista_mappa.gd", "res://scripts/gui/tavolo.gd", "res://scripts/gui/principale.gd"]:
		var s = load(f)
		print(f, " -> ", "ok" if s != null and s.can_instantiate() else "ERRORE")
	quit()
