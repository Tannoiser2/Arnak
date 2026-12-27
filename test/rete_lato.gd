## Controlla che l'IA usi la rete del tempio in gioco.
extends SceneTree
func _init() -> void:
	for lato in ["uccello", "serpente", "scimmia", "lucertola", "uccello"]:
		var m := Motore.new()
		m.nuova_partita({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": 3, "lato": lato})
		var ia := IA.new(2)
		m.applica(ia.scegli(m))
		print(lato, ": unità nascoste ", ReteValore._nh, ", ingressi ", ReteValore._w1.size(), ", tratti ", ReteValore.tratti(m, 0).size())
	quit()
