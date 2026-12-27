## Conta azioni e risorse del vincitore per round, da confrontare con tools/taratura/bga_vincitori.txt
## Uso: -- <partite> <livello> <seme>
extends SceneTree
class MC extends Motore:
	var conta := {}
	func _guadagna(g: Dictionary, d: Dictionary) -> void:
		for k in d:
			var key := "%d|+%s" % [indice(g), k]
			conta[key] = conta.get(key, 0) + int(d[k])
		super(g, d)
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var np: int = int(a[0]) if a.size() > 0 else 8
	var liv: int = int(a[1]) if a.size() > 1 else 2
	var seme: int = int(a[2]) if a.size() > 2 else 777
	var tot := {}
	var punti := 0.0
	var tmax := 0
	var tsum := 0
	var nd := 0
	for k in np:
		var m := MC.new()
		m.nuova_partita({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": seme + k * 53})
		var ias := [IA.new(liv), IA.new(liv)]
		var az := {}
		while not m.s["finita"]:
			var r := m.richiesta()
			var gi: int = r["giocatore"]
			var t := Time.get_ticks_msec()
			var id: String = ias[gi].scegli(m)
			t = Time.get_ticks_msec() - t
			tmax = max(tmax, t)
			tsum += t
			nd += 1
			if r["gestore"] == "menu":
				var p := id.split(":")
				var key: String = p[0]
				if key == "ricerca":
					key += "_" + p[1]
				elif key == "compra":
					key += "_" + str(Dati.carta(id.substr(7)).get("tipo", ""))
				elif key == "c":
					key = "gioca"
				var kk := "%d|%s|%d" % [gi, key, m.s["round"]]
				az[kk] = az.get(kk, 0) + 1
			m.applica(id)
		var cl := m.classifica()
		var w: int = cl[0]["i"]
		punti += cl[0]["punti"]
		for kk in az:
			var q: PackedStringArray = kk.split("|")
			if int(q[0]) == w:
				if not tot.has(q[1]): tot[q[1]] = [0, 0, 0, 0, 0]
				tot[q[1]][int(q[2]) - 1] += az[kk]
		for kk in m.conta:
			var q2: PackedStringArray = kk.split("|")
			if int(q2[0]) == w:
				if not tot.has(q2[1]): tot[q2[1]] = [0, 0, 0, 0, 0]
				tot[q2[1]][0] += m.conta[kk]
	print("PUNTI vincitore %.1f; ms per decisione medio %d max %d" % [punti / np, tsum / max(1, nd), tmax])
	var ks := tot.keys()
	ks.sort()
	for key in ks:
		var somma := 0.0
		var righe := ""
		for r in 5:
			somma += tot[key][r]
			righe += " %4.1f" % (tot[key][r] / float(np))
		print("%-18s %5.1f  %s" % [key, somma / np, "" if key.begins_with("+") else righe])
	quit()
