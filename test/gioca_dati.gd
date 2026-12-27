## Genera partite d'addestramento. Uso: -- <partite> <seme> <file.bin> <eps> <file pesi o ->
## Ogni riga: tratti (float32) + punteggio finale del giocatore.
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var np: int = int(a[0])
	var seme: int = int(a[1])
	var eps: float = float(a[3])
	if a[4] != "-":
		ReteValore.imposta(JSON.parse_string(FileAccess.get_file_as_string(a[4])))
	var f := FileAccess.open(a[2], FileAccess.WRITE)
	var rg := RandomNumberGenerator.new()
	rg.seed = seme
	var capi := ["capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico"]
	var somma := 0.0
	var quanti := 0
	for k in np:
		var m := Motore.new()
		var x := rg.randf()
		var n: int = 2 if x < 0.74 else (3 if x < 0.88 else 4)
		var con_capi: bool = rg.randf() < 0.2
		capi.shuffle()
		var gioc := []
		for i in n:
			gioc.append({"nome": str(i), "ia": true, "capo": capi[i] if con_capi else ""})
		m.nuova_partita({"giocatori": gioc, "seme": rg.randi() & 0xFFFFFF})
		var ias := []
		for i in n:
			var ia := IA.new(2)
			ia.usa_rete = a[4] != "-"
			ia.eps = eps * rg.randf_range(0.0, 2.0)
			ias.append(ia)
		var righe := []
		var d := 0
		while not m.s["finita"] and d < 3000:
			var r := m.richiesta()
			if r["gestore"] == "menu" and rg.randf() < 0.4:
				for i in n:
					righe.append([i, ReteValore.tratti(m, i)])
			m.applica(ias[int(r["giocatore"])].scegli(m))
			d += 1
		var fin := []
		for i in n:
			fin.append(float(m.punteggio(m.s["giocatori"][i])["totale"]))
			if n == 2 and not con_capi:
				somma += fin[i]
				quanti += 1
		for rr in righe:
			var v: PackedFloat32Array = rr[1]
			v.append(fin[rr[0]])
			f.store_buffer(v.to_byte_array())
	f.close()
	print("FATTO media2 %.2f partite %d" % [somma / max(1, quanti), np])
	quit()
