## Sfida fra due set di pesi della IA. Uso: -- <pesi_A.json> <pesi_B.json> <partite> <seme>
## Stampa: RISULTATO vittorie_A vittorie_B punti_medi_A punti_medi_B
extends SceneTree
func _carica(f: String) -> Dictionary:
	if f == "-" or not FileAccess.file_exists(f):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(f))
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var pa := _carica(a[0])
	var pb := _carica(a[1])
	var n: int = int(a[2])
	var seme: int = int(a[3])
	var va := 0.0
	var vb := 0.0
	var sa := 0.0
	var sb := 0.0
	for k in n:
		var m := Motore.new()
		m.nuova_partita({"giocatori": [{"nome": "0", "ia": true}, {"nome": "1", "ia": true}], "seme": seme + k * 7919})
		var ia_a := IA.new(2)
		var ia_b := IA.new(2)
		for key in pa: ia_a.P[key] = float(pa[key])
		for key in pb: ia_b.P[key] = float(pb[key])
		# A siede al posto k%2
		var posto_a: int = k % 2
		var ias := [ia_a, ia_b] if posto_a == 0 else [ia_b, ia_a]
		var d := 0
		while not m.s["finita"] and d < 4000:
			m.applica(ias[int(m.richiesta()["giocatore"])].scegli(m))
			d += 1
		var pa_pt: int = m.punteggio(m.s["giocatori"][posto_a])["totale"]
		var pb_pt: int = m.punteggio(m.s["giocatori"][1 - posto_a])["totale"]
		sa += pa_pt
		sb += pb_pt
		if pa_pt > pb_pt: va += 1.0
		elif pb_pt > pa_pt: vb += 1.0
		else:
			va += 0.5
			vb += 0.5
	print("RISULTATO %.1f %.1f %.2f %.2f" % [va, vb, sa / n, sb / n])
	quit()
