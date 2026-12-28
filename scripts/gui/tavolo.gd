## Tavolo di gioco 2D (TV, monitor, iPad). Disegna tabellone, plancia rifornimento,
## plance dei giocatori e mano; trasforma le opzioni del motore in elementi cliccabili.
class_name Tavolo
extends Control

signal esci

const P := 2400.0 / 1279.0          # scala dall'anteprima del tabellone (1279 px) alle unità del tabellone
const L_SINISTRA := 330.0
const L_TABELLONE := 770.0
const SLOT_X := [100, 320, 540, 760, 975, 1190]
const MAZZI := {"artefatti": Vector2(100, 130), "esilio_a": Vector2(365, 130), "paura": Vector2(640, 130), "esilio_o": Vector2(905, 130), "oggetti": Vector2(1175, 130)}
const LUNA_X := [200, 420, 640, 855, 1075]
const PILE_TEMPIO := [Vector2(1040, 590), Vector2(985, 662), Vector2(1095, 662), Vector2(930, 732), Vector2(1040, 732), Vector2(1150, 732)]
const RIF_PILE := {"siti1": Vector2(0.555, 0.71), "guardiani": Vector2(0.71, 0.71), "siti2": Vector2(0.88, 0.71)}

var m: Motore
var ias := {}
var umani_locali := []      # indici dei giocatori controllati da questo schermo
var modo_tv := false        # true: le mani sono sui telefoni, il tavolo non le mostra
var vista: VistaMappa
var tab: Control
var strato_tab: Control
var pannello_sx: VBoxContainer
var rif_box: Control
var strato_rif: Control
var plancia_box: Control
var mano_box: Control
var barra: PanelContainer
var barra_testo: Label
var barra_pulsanti: HFlowContainer
var anteprima: PanelContainer
var _timer_ia: Timer
var _pensante: IA = null
var _pensa_richiesta: Dictionary = {}
var _opz_mappa := {}         # chiave elemento -> opzione
var _opz_doppie := []        # opzioni in più sullo stesso elemento: diventano pulsanti
var _disegnate := {}         # elementi cliccabili davvero presenti sullo schermo
var _img_tab: TextureRect
var _ultimo_tocco := 0
var _tocco_lungo: Timer
var _anteprima_bloccata := false
var tutorial = null          # gestore del tutorial (facoltativo)
var ia_locale := true        # false sugli schermi remoti: l'IA gira sull'host
var inoltra: Callable        # se impostato, le scelte vengono inviate all'host invece di applicarle
var _finale_mostrato := false
var DIM := Vector2(2400, 3377)
## Sui tabelloni standard la fascia in alto con i mazzi si nasconde: i contatori stanno nel pannello a sinistra.
var TAGLIO := 0.0   # dimensioni del tabellone in unità (dipende dal tempio scelto)

func _ready() -> void:
	theme = Stile.tema()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sfondo := TextureRect.new()
	sfondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sfondo)
	var cr := ColorRect.new()
	cr.color = Stile.GIUNGLA
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cr)
	_crea_layout()
	_timer_ia = Timer.new()
	_timer_ia.one_shot = true
	_timer_ia.timeout.connect(_mossa_ia)
	add_child(_timer_ia)
	_tocco_lungo = Timer.new()
	_tocco_lungo.one_shot = true
	_tocco_lungo.wait_time = 0.45
	add_child(_tocco_lungo)
	resized.connect(_disponi)

func avvia(motore: Motore, umani: Array, tv: bool = false) -> void:
	m = motore
	umani_locali = umani
	modo_tv = tv
	for i in m.s["n"]:
		if m.s["giocatori"][i]["ia"] and ia_locale:
			ias[i] = IA.new(int(m.s["giocatori"][i].get("livello_ia", 2)))
	m.cambiato.connect(aggiorna)
	_disponi()
	aggiorna()

# --------------------------------------------------------------------- layout
func _crea_layout() -> void:
	# colonna sinistra: giocatori, area di gioco, diario
	var sx := PanelContainer.new()
	sx.name = "Sinistra"
	sx.add_theme_stylebox_override("panel", Stile.riquadro(Color("#17291f"), Color("#0d1912"), 0, 0))
	add_child(sx)
	pannello_sx = VBoxContainer.new()
	pannello_sx.add_theme_constant_override("separation", 6)
	sx.add_child(pannello_sx)
	# tabellone
	vista = VistaMappa.new()
	vista.name = "Tabellone"
	add_child(vista)
	tab = Control.new()
	var img := TextureRect.new()
	_img_tab = img
	img.texture = Stile.tex(Dati.tabellone()["img"])
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.size = Vector2(2400, 3377)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.add_child(img)
	strato_tab = Control.new()
	strato_tab.size = Vector2(2400, 3377)
	strato_tab.mouse_filter = Control.MOUSE_FILTER_PASS
	tab.add_child(strato_tab)
	tab.clip_contents = true
	_imposta_taglio()
	var centra := Stile.pulsante("Centra", 18)
	centra.position = Vector2(8, 8)
	centra.pressed.connect(vista.centra)
	vista.add_child(centra)
	# plancia rifornimento
	rif_box = Control.new()
	rif_box.name = "Rifornimento"
	add_child(rif_box)
	var rimg := Panel.new()
	rimg.name = "Img"
	rimg.add_theme_stylebox_override("panel", Stile.riquadro(Color("#0c2038"), Stile.ORO, 6, 2))
	rimg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rif_box.add_child(rimg)
	strato_rif = Control.new()
	strato_rif.mouse_filter = Control.MOUSE_FILTER_PASS
	rif_box.add_child(strato_rif)
	# plancia del giocatore e mano
	plancia_box = Control.new()
	plancia_box.name = "Plancia"
	add_child(plancia_box)
	mano_box = Control.new()
	mano_box.name = "Mano"
	add_child(mano_box)
	# barra delle decisioni
	barra = PanelContainer.new()
	barra.add_theme_stylebox_override("panel", Stile.riquadro(Stile.PERGAMENA, Stile.ORO, 10, 3))
	add_child(barra)
	var vb := VBoxContainer.new()
	barra.add_child(vb)
	barra_testo = Stile.etichetta("", 22, Stile.INCHIOSTRO, "grassetto")
	barra_testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	barra_testo.custom_minimum_size = Vector2(300, 0)
	barra_testo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(barra_testo)
	barra_pulsanti = HFlowContainer.new()
	barra_pulsanti.add_theme_constant_override("h_separation", 8)
	barra_pulsanti.add_theme_constant_override("v_separation", 6)
	vb.add_child(barra_pulsanti)
	# anteprima carta
	anteprima = PanelContainer.new()
	anteprima.visible = false
	anteprima.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anteprima.add_theme_stylebox_override("panel", Stile.riquadro(Color(0.08, 0.06, 0.03, 0.92), Stile.ORO, 14, 3))
	add_child(anteprima)

func _imposta_taglio(taglio: float = 455.0) -> void:
	TAGLIO = taglio
	_img_tab.position = Vector2(0, -TAGLIO)
	strato_tab.position = Vector2(0, -TAGLIO)
	vista.imposta_contenuto(tab, Vector2(DIM.x, DIM.y - TAGLIO))

func _disponi() -> void:
	var W := size.x
	var H := size.y
	if W <= 0:
		return
	var sx: float = clamp(W * 0.17, 250.0, L_SINISTRA)
	var largh_tab: float = min(H * DIM.x / (DIM.y - TAGLIO), W * 0.42)
	var dx: float = W - sx - largh_tab
	get_node("Sinistra").position = Vector2(0, 0)
	get_node("Sinistra").size = Vector2(sx, H)
	vista.position = Vector2(sx, 0)
	vista.size = Vector2(largh_tab, H)
	var x0 := sx + largh_tab
	# solo ciò che serve: assistenti da prendere e tessere ancora da scoprire
	var h_rif: float = min(clamp(H * 0.15, 104.0, 190.0), dx * 0.19)
	rif_box.position = Vector2(x0, 0)
	rif_box.size = Vector2(dx, h_rif)
	rif_box.get_node("Img").size = rif_box.size
	strato_rif.size = rif_box.size
	var h_pl: float = min(dx * 0.31, H * 0.26)
	plancia_box.position = Vector2(x0, h_rif)
	plancia_box.size = Vector2(dx, h_pl)
	var h_barra: float = 120.0
	barra.position = Vector2(x0 + 6, H - h_barra - 6)
	barra.size = Vector2(dx - 12, h_barra)
	mano_box.position = Vector2(x0, h_rif + h_pl)
	mano_box.size = Vector2(dx, H - h_rif - h_pl - h_barra - 12)
	if m:
		aggiorna()

# --------------------------------------------------------------------- aggiornamento
func aggiorna() -> void:
	if m == null or not is_inside_tree():
		return
	var r := m.richiesta()
	_opz_mappa.clear()
	_opz_doppie.clear()
	_disegnate.clear()
	var tav: Texture2D = Stile.tex(Dati.tabellone(m.s["lato"])["img"])
	if _img_tab.texture != tav:
		_img_tab.texture = tav
		var dd: Array = Dati.tabellone(m.s["lato"]).get("dim", [2400, 3377])
		var taglio: float = 0.0 if Dati.tabellone(m.s["lato"]).has("fila") else 455.0
		if Vector2(dd[0], dd[1]) != DIM or taglio != TAGLIO:
			DIM = Vector2(dd[0], dd[1])
			_img_tab.size = DIM
			strato_tab.size = DIM
			_imposta_taglio(taglio)
			_disponi()
			return
	var visibile := _richiesta_mia(r)
	if visibile:
		for o in r["opzioni"]:
			var k := _chiave_opzione(o)
			if k != "" and _opz_mappa.has(k):
				_opz_doppie.append(o)
			else:
				_opz_mappa[k] = o
	_disegna_tabellone()
	_disegna_rifornimento()
	_disegna_plancia()
	_disegna_mano()
	_disegna_sinistra()
	_disegna_barra(r, visibile)
	if m.s["finita"]:
		if not _finale_mostrato:
			_finale_mostrato = true
			_mostra_finale()
		return
	if not r.is_empty() and ias.has(int(r["giocatore"])):
		_timer_ia.start(0.45 if r["gestore"] == "menu" else 0.25)
	if tutorial:
		tutorial.aggiorna(self)

func _richiesta_mia(r: Dictionary) -> bool:
	if r.is_empty():
		return false
	var gi: int = r["giocatore"]
	if ias.has(gi) or m.s["giocatori"][gi]["ia"]:
		return false
	if modo_tv:
		return false
	return umani_locali.has(gi) or umani_locali.is_empty()

## Associa un'opzione a un elemento del tavolo (o "" se va mostrata come pulsante).
func _chiave_opzione(o: Dictionary) -> String:
	var id: String = str(o["id"])
	if o.has("carta"):
		return "carta:" + str(o["carta"])
	if o.has("sito"):
		return "sito:" + str(o["sito"])
	if o.get("tipo", "") == "ricerca":
		if id.begins_with("gufo:") or id.begins_with("passaggio:"):
			return id
		if int(o["casella"]) >= 100:
			return "tempio:%d" % (int(o["casella"]) - 100)
		var ponte: int = int(o.get("ponte", 0))
		return "ricerca:%s:%d" % [o["segnalino"], int(o["casella"])] + (":%d" % ponte if ponte > 0 else "")
	if o.get("tipo", "") == "altare":
		return "altare:%d" % int(o["altare"])
	if o.get("tipo", "") == "assistente":
		return "assistente:%d" % int(o["indice"])
	if o.get("tipo", "") == "dono":
		return "dono:%d" % int(o["indice"])
	if o.has("pila"):
		return "pila_ass:%d" % int(o["pila"])
	if o.has("bonus"):
		return "bonus_t:" + str(o["bonus"])
	if id.begins_with("pubblica:"):
		return id
	if id == "idolo":
		return "idoli"
	if id == "pilota":
		return "pilota"
	return ""

func _scegli(o: Dictionary) -> void:
	_nascondi_anteprima()
	if tutorial and not tutorial.consenti(self, o):
		return
	if inoltra.is_valid():
		inoltra.call(str(o["id"]))
		return
	m.applica(o["id"])

func _mossa_ia() -> void:
	var r := m.richiesta()
	if r.is_empty() or not ias.has(int(r["giocatore"])):
		return
	_pensante = ias[int(r["giocatore"])]
	_pensante.inizia(m)
	_pensa_richiesta = r

## L'IA esperta pensa a piccoli passi, un po' per fotogramma, così mappa e carte restano fluide.
func _process(_d: float) -> void:
	if _pensante == null:
		return
	if not is_same(m.richiesta(), _pensa_richiesta):
		_pensante = null
		return
	if _pensante.pensa(22):
		var id := _pensante.scelta()
		_pensante = null
		m.applica(id)

# --------------------------------------------------------------------- elementi cliccabili
## Crea un nodo immagine posizionato (centro, larghezza) con evidenza e clic se c'è un'opzione.
func _immagine(padre: Control, percorso: String, centro: Vector2, largh: float, chiave: String = "", carta: String = "", rot: float = 0.0) -> Control:
	var t := Stile.tex(percorso)
	var alt: float = largh * (float(t.get_height()) / float(t.get_width()) if t else 1.4)
	var c := Control.new()
	c.size = Vector2(largh, alt)
	c.position = centro - c.size / 2.0
	c.pivot_offset = c.size / 2.0
	c.rotation = rot
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size = c.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(tr)
	padre.add_child(c)
	_rendi_interattivo(c, chiave, carta)
	return c

func _rendi_interattivo(c: Control, chiave: String, carta: String = "") -> void:
	var opz = _opz_mappa.get(chiave) if chiave != "" else null
	_disegnate[chiave] = true
	if opz != null or carta != "":
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.gui_input.connect(_input_elemento.bind(c, chiave, carta))
		if carta != "":
			c.mouse_entered.connect(func(): if not _anteprima_bloccata: _mostra_anteprima(carta))
			c.mouse_exited.connect(func(): if not _anteprima_bloccata: _nascondi_anteprima())
	if opz != null:
		c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var bordo := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 0.85, 0.3, 0.12)
		sb.border_color = Stile.EVIDENZA
		sb.set_border_width_all(max(3, int(c.size.x * 0.035)))
		sb.set_corner_radius_all(int(c.size.x * 0.06))
		bordo.add_theme_stylebox_override("panel", sb)
		bordo.size = c.size + Vector2(8, 8)
		bordo.position = Vector2(-4, -4)
		bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(bordo)
		c.tooltip_text = str(opz.get("testo", ""))

func _input_elemento(ev: InputEvent, c: Control, chiave: String, carta: String) -> void:
	var premuto := false
	var rilasciato := false
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		premuto = ev.pressed
		rilasciato = not ev.pressed
	elif ev is InputEventScreenTouch:
		premuto = ev.pressed
		rilasciato = not ev.pressed
	if premuto:
		_ultimo_tocco = Time.get_ticks_msec()
		if carta != "":
			_tocco_lungo.start()
			if not _tocco_lungo.timeout.is_connected(_tocco_lungo_scaduto):
				_tocco_lungo.timeout.connect(_tocco_lungo_scaduto)
			_tocco_lungo.set_meta("carta", carta)
	elif rilasciato:
		var durata := Time.get_ticks_msec() - _ultimo_tocco
		_tocco_lungo.stop()
		if _anteprima_bloccata:
			_anteprima_bloccata = false
			_nascondi_anteprima()
			return
		if durata < 450 and _opz_mappa.has(chiave):
			_scegli(_opz_mappa[chiave])
		c.accept_event()

func _tocco_lungo_scaduto() -> void:
	_anteprima_bloccata = true
	_mostra_anteprima(str(_tocco_lungo.get_meta("carta", "")))

# --------------------------------------------------------------------- tabellone
func _pt(x: float, y: float) -> Vector2:
	return Vector2(x * P, y * P)

func _pos_fraz(f: Array) -> Vector2:
	return Vector2(float(f[0]) * DIM.x, float(f[1]) * DIM.y)

## Posizioni degli elementi fissi (fila delle carte, bastone, mazzi): dal tabellone se le indica.
func _fila() -> Dictionary:
	return Dati.tabellone(m.s["lato"]).get("fila", {})

func _pos_slot(i: int) -> Vector2:
	var f := _fila()
	return _pos_fraz([f["slot_x"][i], f["y"]]) if not f.is_empty() else _pt(SLOT_X[i], 430)

func _largh_carta() -> float:
	var f := _fila()
	return float(f["largh"]) * DIM.x if not f.is_empty() else 330.0

func _pos_mazzo(k: String) -> Vector2:
	var f := _fila()
	return _pos_fraz(f["mazzi"][k]) if not f.is_empty() else _pt(MAZZI[k].x, MAZZI[k].y)

func _disegna_tabellone() -> void:
	for ch in strato_tab.get_children():
		ch.queue_free()
	var s: Dictionary = m.s
	var rnd: int = s["round"]
	# fila delle carte: artefatti a sinistra del bastone, oggetti a destra
	var art: Array = s["fila"]["artefatti"]
	var ogg: Array = s["fila"]["oggetti"]
	for i in art.size():
		var slot: int = rnd - 1 - i
		if slot >= 0:
			_carta_sul_tabellone(art[i], _pos_slot(slot))
	for i in ogg.size():
		var slot: int = rnd + i
		if slot <= 5:
			_carta_sul_tabellone(ogg[i], _pos_slot(slot))
	# bastone della luna
	var luna := ColorRect.new()
	luna.color = Color(0.55, 0.85, 1.0, 0.85)
	luna.size = Vector2(26, 300)
	luna.position = _pt(LUNA_X[rnd - 1], 270) - Vector2(13, 40)
	if not _fila().is_empty():
		var a := _pos_fraz([_fila()["luna_x"][rnd - 1], _fila()["luna_y"][0]])
		var b := _pos_fraz([_fila()["luna_x"][rnd - 1], _fila()["luna_y"][1]])
		luna.size = Vector2(20, b.y - a.y)
		luna.position = a - Vector2(10, 0)
	luna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strato_tab.add_child(luna)
	# mazzi e pile
	_contatore(_pos_mazzo("artefatti"), str(s["pile"]["artefatti"].size()), 64)
	_contatore(_pos_mazzo("oggetti"), str(s["pile"]["oggetti"].size()), 64)
	_contatore(_pos_mazzo("paura"), str(s["pile"]["paura"]), 64)
	_contatore(_pos_mazzo("esilio_a"), str(s["esilio"]["artefatti"].size()), 48)
	_contatore(_pos_mazzo("esilio_o"), str(s["esilio"]["oggetti"].size()), 48)
	# cima del mazzo (Bussola di Precisione, Canna da Pesca)
	for t in ["artefatti", "oggetti"]:
		if s["pile"][t].size() > 0 and _opz_mappa.has("carta:" + str(s["pile"][t][0])):
			_carta_sul_tabellone(s["pile"][t][0], _pos_mazzo(t))
	# siti
	var tabd := Dati.tabellone(s["lato"])
	for c in tabd["campo"]:
		_disegna_sito(c, true)
	for c in tabd["livello1"] + tabd["livello2"]:
		_disegna_sito(c, false)
	# ricerca
	for r in tabd["ricerca"]:
		for ci in r["caselle"].size():
			var p := _pos_fraz(r["caselle"][ci]["pos"])
			var chiave_b := "%d_%d" % [r["riga"], ci]
			var casella: Dictionary = r["caselle"][ci]
			var bb = s["bonus"].get(chiave_b)
			if bb is String:
				_immagine(strato_tab, Dati.per_id("bonus", bb)["img"], p + Vector2(0, 40), 110)
			elif bb is Array and casella.get("segrete", false):
				# pila segreta: si vede solo quante tessere restano
				var resta: int = bb.filter(func(x): return x != "").size()
				_contatore(_pos_fraz(casella["tessere"][0]["pos"]), str(resta), 60)
			elif bb is Array:
				for k in bb.size():
					if bb[k] != "":
						_immagine(strato_tab, Dati.per_id("bonus", bb[k])["img"], _pos_fraz(casella["tessere"][k]["pos"]), 118)
			for seg in ["lente", "quaderno", "lanterna"]:
				for v in casella["costi"].size() if casella.has("costi") else 1:
					var k := "ricerca:%s:%d" % [seg, ci] + (":%d" % v if v > 0 else "")
					var o = _opz_mappa.get(k)
					if o == null or m.riga_dopo(m.s["giocatori"][int(m.richiesta()["giocatore"])], seg) != int(r["riga"]):
						continue
					if tabd.has("passaggi"):
						# Gufo: ogni ponte è un collegamento fra due lastre; le zone dei tre segnalini sono impilate
						var zg := Control.new()
						zg.size = Vector2(220, 64)
						zg.position = _pos_fraz(casella["costi"][v]["pos"]) - zg.size / 2.0 + Vector2(0, {"lente": -70, "quaderno": 0, "lanterna": 70}[seg])
						strato_tab.add_child(zg)
						_rendi_interattivo(zg, k)
						var lg := Stile.etichetta({"lente": "Lente", "quaderno": "Quaderno", "lanterna": "Lanterna"}[seg], 28, Stile.INCHIOSTRO, "titolo")
						lg.position = Vector2(14, 10)
						zg.add_child(lg)
						continue
					var due_ponti: bool = casella.has("costi") and casella["costi"].size() > 1
					var centro: Vector2 = _pos_fraz(casella["costi"][v]["pos"]) if due_ponti else p
					var zona := Control.new()
					zona.size = Vector2(190 if due_ponti else 250, 110 if due_ponti else 170)
					zona.position = centro - zona.size / 2.0 + (Vector2(0, -30 if seg == "lente" else 85) if due_ponti else Vector2(-60 if seg == "lente" else 60, 0))
					strato_tab.add_child(zona)
					_rendi_interattivo(zona, k)
					var lb := Stile.etichetta("Lente" if seg == "lente" else "Quaderno", 30, Stile.INCHIOSTRO, "titolo")
					lb.position = Vector2(20, zona.size.y - 50)
					zona.add_child(lb)
	_disegna_percorso_speciale(tabd)
	# tempio perduto
	var spazi: Array = tabd["tempio"]["spazi"]
	for k in ["lente", "quaderno"]:
		var opz_t = _opz_mappa.get("ricerca:%s:-1" % k)
		if opz_t != null:
			var z := Control.new()
			z.size = Vector2(560, 200)
			z.position = _pos_fraz(spazi[1]["pos"]) - Vector2(80, 100)
			strato_tab.add_child(z)
			_rendi_interattivo(z, "ricerca:%s:-1" % k)
	for pi in s["tempio"]["pile"].size():
		var n: int = s["tempio"]["pile"][pi]
		var pd: Dictionary = tabd["tempio"]["pile"][pi]
		var cen := _pos_fraz(pd["pos"]) if pd.has("pos") else _pt(PILE_TEMPIO[pi].x, PILE_TEMPIO[pi].y)
		if pd.has("pos") and n > 0 and tabd["tempio"].has("accesso"):
			_immagine(strato_tab, Dati.tessere()["retro_idolo"] if pd.get("idolo", false) else Dati.tessere()["immagini"]["gufo_%d" % int(pd["punti"])], cen, 150)
		_contatore(cen + (Vector2(60, 50) if pd.has("pos") else Vector2.ZERO), str(n), 40)
		var kt := "tempio:%d" % pi
		if _opz_mappa.has(kt):
			var z := Control.new()
			z.size = Vector2(190, 120)
			z.position = cen - z.size / 2.0
			strato_tab.add_child(z)
			_rendi_interattivo(z, kt)
	# segnalini di ricerca dei giocatori
	for gi in s["n"]:
		var g: Dictionary = s["giocatori"][gi]
		for seg in m.segnalini(g):
			var pos: Dictionary = g[seg]
			var punto := Vector2.ZERO
			var r: int = pos["r"]
			if pos.has("pass"):
				punto = _pos_fraz(tabd["passaggi"][int(pos["pass"])]["pos"])
			elif r == 0 and tabd.has("partenza"):
				punto = _pos_fraz(tabd["partenza"]) + Vector2(110 * gi - 165, {"lente": -40, "quaderno": 20, "lanterna": 80}[seg])
			elif r == 0:
				punto = Vector2(1584 + 160 * gi + 120, 3377 - 70 - (0 if seg == "lente" else 60))
			elif r > tabd["ricerca"].size():
				punto = _pos_fraz(spazi[min(int(g["tempio_pos"]), 3)]["pos"])
			else:
				punto = _pos_fraz(tabd["ricerca"][r - 1]["caselle"][int(pos["c"])]["pos"])
			if r > 0 or not tabd.has("partenza"):
				punto += Vector2((gi - 1.5) * 48.0, {"lente": 0, "quaderno": 46, "lanterna": 92}[seg] - 30)
			_immagine(strato_tab, "res://assets/gettoni/%s_%s.webp" % [seg, g["colore"]], punto, 70)
	if s.get("solo", false):
		var rv: Dictionary = s["rivale"]
		var r: int = rv["lente"]["r"]
		if r > 0:
			var punto: Vector2 = _pos_fraz(spazi[min(int(rv["tempio_pos"]), 3)]["pos"]) if r > tabd["ricerca"].size() else _pos_fraz(tabd["ricerca"][r - 1]["caselle"][int(rv["lente"]["c"])]["pos"])
			if rv["lente"].has("pass"):
				punto = _pos_fraz(tabd["passaggi"][int(rv["lente"]["pass"])]["pos"])
			_meeple(punto + Vector2(70, -20), "grigio", 0.8)
		var rl: int = int(rv.get("lanterna", {"r": -1})["r"])
		if rl > 0:
			_meeple(_pos_fraz(tabd["ricerca"][rl - 1]["caselle"][int(rv["lanterna"]["c"])]["pos"]) + Vector2(70, 30), "giallo", 0.7)

## Assistenti da soccorrere (Serpente), artefatto custodito (Scimmia), guardiano sul percorso (Lucertola),
## tessere e passaggi segreti del Gufo, altari e tavolette oscure del Ragno.
func _disegna_percorso_speciale(tabd: Dictionary) -> void:
	var s: Dictionary = m.s
	# Albero: camere degli idoli e pile di idoli coperti
	for rr in tabd["ricerca"]:
		var rk := str(int(rr["riga"]))
		if rr.has("camera") and s.get("camere", {}).has(rk):
			for k in rr["camera"].size():
				var occ: int = int(s["camere"][rk][k])
				if occ >= 0:
					var pc := _pos_fraz(rr["camera"][k]["pos"])
					_immagine(strato_tab, Dati.tessere()["retro_idolo"], pc, 95)
					var bordo := ColorRect.new()
					bordo.color = Stile.COLORI_GIOCATORE.get(s["giocatori"][occ]["colore"], Color.WHITE)
					bordo.size = Vector2(70, 12)
					bordo.position = pc + Vector2(-35, 50)
					bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
					strato_tab.add_child(bordo)
		if rr.has("pila_idoli") and s.get("pile_idoli", {}).has(rk):
			var n_i: int = s["pile_idoli"][rk].size()
			if n_i > 0:
				var pp := _pos_fraz(rr["pila_idoli"])
				_immagine(strato_tab, Dati.tessere()["retro_idolo"], pp, 100)
				_contatore(pp + Vector2(45, 40), str(n_i), 40)
		# Cascata: la tessera cascata copre il costo che ora non vale
		for ci in rr["caselle"].size():
			var cz: Dictionary = rr["caselle"][ci]
			if cz.get("cateratta", false) and tabd.has("cateratta_img"):
				var att: int = int(s.get("cateratte", {}).get("%s_%d" % [rk, ci], 0))
				_immagine(strato_tab, tabd["cateratta_img"], _pos_fraz(cz["costi"][1 - att]["pos"]), 230)
	if tabd.has("sito_nascosto") and s.get("sito_nascosto", []).size() > 0:
		var ps := _pos_fraz(tabd["sito_nascosto"])
		_immagine(strato_tab, Dati.tessere()["immagini"].get("retro_sito1", Dati.tessere()["retro_idolo"]), ps, 150)
		_contatore(ps + Vector2(60, 55), str(s["sito_nascosto"].size()), 48)
	if tabd.has("oscure"):
		var img_o: String = Dati.tessere()["immagini"]["tavoletta_oscura"]
		for i in s["oscure"].size():
			var po := _pos_fraz(tabd["oscure"]["pos"][i])
			if int(s["oscure"][i]) > 0:
				_immagine(strato_tab, img_o, po, 95)
				_contatore(po + Vector2(40, 40), str(s["oscure"][i]), 40)
		for k in tabd["altari"].size():
			var a: Dictionary = s["altari"][k]
			var ta: Dictionary = tabd["altari"][k]
			var pa := _pos_fraz(ta["pos"])
			if a["carta"] != "":
				_immagine(strato_tab, Dati.carta(a["carta"]).get("img", ""), pa, 190, "carta:" + str(a["carta"]), a["carta"])
			for gi in s["n"]:
				var col: String = s["giocatori"][gi]["colore"]
				if int(a["pile"][gi]) > 0 and ta["spazi"].has(col):
					var pp := _pos_fraz(ta["spazi"][col])
					# tavolette oscure del giocatore sotto l'altare: cornice nel suo colore perché si vedano sul fondo scuro
					var cornice := Panel.new()
					cornice.add_theme_stylebox_override("panel", Stile.riquadro(Color(0, 0, 0, 0.35), Stile.COLORI_GIOCATORE.get(col, Color.WHITE), 8, 6))
					cornice.size = Vector2(64, 84)
					cornice.position = pp - cornice.size / 2.0
					cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
					strato_tab.add_child(cornice)
					_immagine(strato_tab, img_o, pp, 56)
					_contatore(pp + Vector2(-10, -26), str(a["pile"][gi]), 44)
			if int(a.get("rivale", 0)) > 0:
				_contatore(pa + Vector2(0, 120), "Rivale %d" % int(a["rivale"]), 36)
			if _opz_mappa.has("altare:%d" % k):
				var z := Control.new()
				z.size = Vector2(230, 260)
				z.position = pa - z.size / 2.0
				strato_tab.add_child(z)
				_rendi_interattivo(z, "altare:%d" % k)
	for k in s.get("gufo", {}):
		var gd: Dictionary = tabd["ricerca"][int(k.get_slice("_", 0)) - 1]["caselle"][int(k.get_slice("_", 1))]["gufo"]
		_immagine(strato_tab, Dati.tessere()["immagini"]["gufo_%d" % int(s["gufo"][k])], _pos_fraz(gd["pos"]), 135, "gufo:" + k)
	for pa in s.get("passaggi", []).size():
		var st: Dictionary = s["passaggi"][pa]
		var pp := _pos_fraz(tabd["passaggi"][pa]["pos"])
		if st["premio"].has("gufo"):
			_immagine(strato_tab, Dati.tessere()["immagini"]["gufo_%d" % int(st["premio"]["gufo"])], pp, 120)
		elif str(st["premio"].get("idolo", "")) != "":
			_immagine(strato_tab, Dati.tessere()["retro_idolo"], pp, 100)
		if _opz_mappa.has("passaggio:%d" % pa):
			var z := Control.new()
			z.size = Vector2(170, 150)
			z.position = pp - z.size / 2.0
			strato_tab.add_child(z)
			_rendi_interattivo(z, "passaggio:%d" % pa)
	if tabd.has("soccorso") and s["soccorso"].size() > 0:
		var p := _pos_fraz(tabd["soccorso"])
		_immagine(strato_tab, Dati.per_id("assistenti", s["soccorso"][0])["img"], p, 150)
		_contatore(p + Vector2(100, 60), "x%d" % s["soccorso"].size(), 44)
	if tabd.has("artefatto") and s["artefatto_ricerca"] != "":
		var uid: String = s["artefatto_ricerca"]
		_immagine(strato_tab, Dati.carta(uid).get("img", ""), _pos_fraz(tabd["artefatto"]["pos"]), 290, "carta:" + uid, uid)
	if tabd.has("guardiano"):
		var gr: Dictionary = s["guardiano_ricerca"]
		var p := _pos_fraz(tabd["guardiano"]["pos"])
		if not gr["sconfitto"]:
			_immagine(strato_tab, Dati.per_id("guardiani", gr["id"])["img"] if gr["rivelato"] else Dati.tessere()["retro_guardiano"], p, 345, "sito:ric")

func _carta_sul_tabellone(uid: String, centro: Vector2) -> void:
	var c := Dati.carta(uid)
	_immagine(strato_tab, c.get("img", ""), centro, _largh_carta(), "carta:" + uid, uid)

func _contatore(centro: Vector2, testo: String, dim: int) -> void:
	var l := Stile.etichetta(testo, dim, Color.WHITE, "titolo")
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.position = centro - Vector2(dim * 0.4 * testo.length(), dim * 0.7)
	strato_tab.add_child(l)

func _disegna_sito(c: Dictionary, campo: bool) -> void:
	var s: Dictionary = m.s
	var sid: String = c["id"]
	var si: Dictionary = s["siti"][sid]
	var p := _pos_fraz(c["pos"])
	var chiave := "sito:" + sid
	if campo:
		# zona cliccabile sopra la tessera di campo
		var z := Control.new()
		z.size = Vector2(300, 330)
		z.position = p - Vector2(150, 200)
		strato_tab.add_child(z)
		_rendi_interattivo(z, chiave)
		for k in si["spazi"].size():
			var pos_sp := p + Vector2(-58 + 116 * k, 200)
			if si["bloccati"][k]:
				var b := ColorRect.new()
				b.color = Color(0.1, 0.05, 0.02, 0.75)
				b.size = Vector2(90, 90)
				b.position = pos_sp - Vector2(45, 45)
				b.mouse_filter = Control.MOUSE_FILTER_IGNORE
				strato_tab.add_child(b)
			_meeple_spazio(si["spazi"][k], pos_sp)
		return
	if si["scoperto"]:
		var t := Dati.per_id("siti1" if si["livello"] == 1 else "siti2", si["tessera"])
		# la tessera riempie la cornice del sito: bordo inferiore sulla linea della cornice
		var lw: float = 290.0 if si["livello"] == 1 else 330.0
		if not _fila().is_empty():
			lw = 235.0   # Gufo e Ragno: cornici più piccole
		var tx := Stile.tex(t.get("img", ""))
		var lh: float = lw * (float(tx.get_height()) / float(tx.get_width()) if tx else 1.27)
		var nodo := _immagine(strato_tab, t.get("img", ""), p + Vector2(0, 8 - lh / 2.0), lw, chiave)
		if si["guardiano"] != "":
			_immagine(strato_tab, Dati.per_id("guardiani", si["guardiano"])["img"], p + Vector2(lw * 0.32, -lh * 0.3), 160)
	else:
		var z := Control.new()
		z.size = Vector2(260, 230)
		z.position = p - Vector2(130, 180)
		strato_tab.add_child(z)
		_rendi_interattivo(z, chiave)
		for k in si["idoli"].size():
			if si["idoli"][k] == "":
				continue
			var dx: float = 0.0 if si["idoli"].size() == 1 else (-38.0 if k == 0 else 38.0)
			var img: String = Dati.per_id("idoli", si["idoli"][k])["img"] if k == 0 else Dati.tessere()["retro_idolo"]
			_immagine(strato_tab, img, p + Vector2(dx, -95), 90)
	if m.s.get("articoli", {}).has(sid):
		var arts: Array = Dati.tessere()["articoli"]
		_immagine(strato_tab, arts[int(m.s["articoli"][sid]) % arts.size()], p + Vector2(0, 105), 92)
	_meeple_spazio(si["spazi"][0], p + Vector2(0, 30))

func _meeple_spazio(occ: int, pos: Vector2) -> void:
	if occ < 0:
		return
	_meeple(pos, "grigio" if occ == 99 else str(m.s["giocatori"][occ]["colore"]), 1.0)

## Archeologo originale del gioco (dal modello 3D del modulo), nel colore del giocatore.
func _meeple(pos: Vector2, colore: String, sc: float, padre: Control = null) -> void:
	_immagine(padre if padre else strato_tab, "res://assets/gettoni/archeologo_%s.webp" % colore, pos, 66.0 * sc)

# --------------------------------------------------------------------- plancia rifornimento
func _disegna_rifornimento() -> void:
	for ch in strato_rif.get_children():
		ch.queue_free()
	var W := rif_box.size.x
	var H := rif_box.size.y
	var s: Dictionary = m.s
	var dim: int = max(16, int(H * 0.15))
	var titolo_a := Stile.etichetta("Assistenti da reclutare", dim, Stile.ORO, "titolo")
	titolo_a.position = Vector2(14, 3)
	strato_rif.add_child(titolo_a)
	var titolo_p := Stile.etichetta("Ancora da scoprire", dim, Stile.ORO, "titolo")
	titolo_p.position = Vector2(W * 0.60, 3)
	strato_rif.add_child(titolo_p)
	var y0 := dim * 1.45
	var alt: float = H - y0 - 8.0
	for k in 3:
		var pila: Array = s["assistenti"][k]
		if pila.is_empty():
			continue
		var a := Dati.per_id("assistenti", pila[0])
		var tx := Stile.tex(a["img"])
		var largh: float = alt * tx.get_width() / tx.get_height()
		var cx: float = 14 + largh / 2.0 + k * W * 0.185
		_immagine(strato_rif, a["img"], Vector2(cx, y0 + alt / 2.0), largh, "pila_ass:%d" % k)
		var n := Stile.etichetta("x%d" % pila.size(), int(dim * 1.15), Color.WHITE, "titolo")
		n.position = Vector2(cx + largh / 2.0 + 5, y0 + alt / 2.0 - dim * 0.8)
		strato_rif.add_child(n)
	var i := 0
	for nome in ["siti1", "siti2", "guardiani"]:
		var x: float = W * (0.60 + 0.133 * i)
		var ic := TextureRect.new()
		var at := AtlasTexture.new()
		at.atlas = Stile.tex(Dati.tessere()["immagini"]["rifornimento"])
		var c: Vector2 = RIF_PILE[nome] * at.atlas.get_size()
		at.region = Rect2(c - Vector2(42, 42), Vector2(84, 84))
		ic.texture = at
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(x, y0)
		ic.size = Vector2(alt * 0.6, alt * 0.6)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strato_rif.add_child(ic)
		var q := Stile.etichetta(str(s["pile"][nome].size()), int(dim * 1.5), Color.WHITE, "titolo")
		q.position = Vector2(x + alt * 0.62, y0 + alt * 0.3 - dim * 1.1)
		strato_rif.add_child(q)
		var l := Stile.etichetta(["Siti liv. I", "Siti liv. II", "Guardiani"][i], int(dim * 0.85), Stile.PERGAMENA, "medio")
		l.position = Vector2(x, y0 + alt * 0.66)
		strato_rif.add_child(l)
		i += 1

# --------------------------------------------------------------------- plancia del giocatore
func giocatore_mostrato() -> int:
	var r := m.richiesta()
	if not r.is_empty() and _richiesta_mia(r):
		return int(r["giocatore"])
	if umani_locali.size() == 1:
		return int(umani_locali[0])
	return int(m.s["turno"])

func _disegna_plancia() -> void:
	for ch in plancia_box.get_children():
		ch.queue_free()
	var gi := giocatore_mostrato()
	var g: Dictionary = m.s["giocatori"][gi]
	var W := plancia_box.size.x
	var H := plancia_box.size.y
	var sfondo := Panel.new()
	sfondo.add_theme_stylebox_override("panel", Stile.riquadro(Color("#24402f"), Stile.COLORI_GIOCATORE.get(g["colore"], Stile.ORO), 6, 4))
	sfondo.size = plancia_box.size
	sfondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plancia_box.add_child(sfondo)
	# immagine della plancia (base o del capo spedizione)
	var dc: Dictionary = Dati.tessere().get("capi", {}).get(g["capo"], {})
	var largh_img: float = 768.0
	if not dc.is_empty():
		largh_img = 1270.0 if g["capo"] in ["mistico", "giornalista", "meccanica"] else 984.0
	var lp: float = min(W * (0.72 if largh_img > 1200.0 else 0.66), H * largh_img / 328.0)
	var u: float = lp / largh_img
	var hp: float = 328.0 * u
	var oy: float = (H - hp) / 2.0
	var img := TextureRect.new()
	img.texture = Stile.tex(dc.get("img", Dati.tessere()["immagini"]["plancia"]))
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	img.size = Vector2(1270.0 * u, hp)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = Vector2(0, oy)
	clip.size = Vector2(lp, hp)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(img)
	plancia_box.add_child(clip)
	var base_y := oy
	# mazzo
	var lbm := Stile.etichetta("Mazzo\n%d" % g["mazzo"].size(), max(14, int(42 * u)), Color.WHITE, "titolo")
	lbm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbm.add_theme_color_override("font_outline_color", Color.BLACK)
	lbm.add_theme_constant_override("outline_size", 6)
	lbm.position = Vector2(30 * u, base_y + 110 * u)
	lbm.size = Vector2(150 * u, 120 * u)
	plancia_box.add_child(lbm)
	# spazi idolo
	var slot_x: Array = [362, 430, 497, 564]
	var slot_y: Array = [62, 62, 62, 62, 62]
	if g["capo"] == "mistico":
		slot_x = [652, 722, 802, 872, 942]
	elif g["capo"] == "giornalista":
		slot_x = [352, 423, 495, 1234, 1234]
		slot_y = [58, 58, 58, 120, 207]
	elif g["capo"] == "meccanica":
		slot_x = [358, 425, 497, 566]
		slot_y = [58, 58, 58, 58]
	elif not dc.is_empty():
		slot_x = [372, 440, 520, 590]
	for k in g["slot"].size():
		if g["slot"][k] != null and k < slot_x.size():
			_immagine(plancia_box, Dati.tessere()["retro_idolo"], Vector2(slot_x[k] * u, base_y + slot_y[k] * u), 66 * u)
	if g["capo"] == "giornalista":
		_disegna_giornali(g, u, base_y)
	elif g["capo"] == "meccanica":
		_disegna_macchina(g, u, base_y)
	# idoli nelle casse
	var zona_idoli := Control.new()
	zona_idoli.size = Vector2(190 * u, 90 * u)
	zona_idoli.position = Vector2(230 * u, base_y + 230 * u)
	plancia_box.add_child(zona_idoli)
	for k in g["idoli"].size():
		var ii := TextureRect.new()
		ii.texture = Stile.tex(Dati.tessere()["retro_idolo"])
		ii.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ii.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ii.size = Vector2(60 * u, 60 * u)
		ii.position = Vector2(k * 40 * u, 10 * u)
		ii.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zona_idoli.add_child(ii)
	_rendi_interattivo(zona_idoli, "idoli")
	# archeologi disponibili
	for k in g["archeologi"].size():
		if g["archeologi"][k] == null:
			_immagine(plancia_box, "res://assets/gettoni/archeologo_%s.webp" % g["colore"], Vector2((470 + 75 * k) * u, base_y + 200 * u), 70 * u)
	# assistenti (riquadri a destra della plancia)
	var ass_x: float = largh_img - 85.0
	if g["capo"] == "giornalista":
		ass_x = 732.0
	elif g["capo"] == "meccanica":
		ass_x = 856.0
	for k in g["assistenti"].size():
		var a: Dictionary = g["assistenti"][k]
		var da := Dati.per_id("assistenti", a["id"])
		_immagine(plancia_box, da["img_oro"] if a["oro"] else da["img"], Vector2(ass_x * u, base_y + (82 + 165 * k) * u), 120 * u,
			"assistente:%d" % k, "", PI / 2.0 if a["stanco"] else 0.0)
	# colonna destra: risorse, guardiani, punti
	var x := lp + 10
	var lr: float = W - x - 8
	var risorse := HBoxContainer.new()
	risorse.position = Vector2(x, 8)
	risorse.size = Vector2(lr, H * 0.42)
	risorse.add_theme_constant_override("separation", 4)
	plancia_box.add_child(risorse)
	for r in Motore.RISORSE:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.custom_minimum_size = Vector2(min(48.0, (lr - 18.0) / 5.0), 0)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		var ic := TextureRect.new()
		ic.texture = Stile.tex(Dati.tessere()["immagini"][r])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(min(lr / 5.6, H * 0.26), min(lr / 5.6, H * 0.26))
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(ic)
		var n := Stile.etichetta(str(g["risorse"][r]), int(H * 0.15), Color.WHITE, "titolo")
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(n)
		risorse.add_child(box)
	# sotto le risorse, in colonna e senza sovrapposizioni: viaggio, nome e punti, note del capo e guardiani
	var pu := m.punteggio(g)
	var titolo_g := "%s  –  %d punti" % [g["nome"], pu["totale"]]
	var extra := []
	match g["capo"]:
		"falconiera": extra.append("Aquila: casella %d di 5" % g["aquila"])
		"professore": extra.append("Valigetta: %d bussole, %d tavolette · Archivio: %d" % [g["valigetta"]["bussola"], g["valigetta"]["tavoletta"], g["archivio"].size()])
		"esploratrice": extra.append("Spuntini rimasti: %d" % m.spuntini_disponibili(g))
		"mistico": extra.append("Pila dei rituali: %d Paure" % g["rituali"])
		"capitano": extra.append("Specialista: %s" % ("già chiamato" if g["specialista"] else "disponibile"))
		"giornalista": extra.append("Articoli da pubblicare: %d · Scritti in tutto: %d · Approfondimenti: %d" % [g["articoli"], g["scritti"], g["speciali"]])
		"meccanica":
			var prossime: Array = g["rotelle_round"].keys()
			prossime.sort()
			extra.append("Rotelle d'oro nella macchina: %d%s" % [m.rotelle_oro(g), (" · nuove nei round " + ", ".join(prossime.map(func(x): return ["I", "II", "III", "IV", "V"][int(x) - 1]))) if prossime.size() > 0 else ""])
	var col := VBoxContainer.new()
	col.position = Vector2(x, H * 0.42)
	col.size = Vector2(lr, H * 0.56)
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plancia_box.add_child(col)
	if g["viaggio"].size() > 0:
		var lv := Stile.etichetta("Viaggio disponibile: " + ", ".join(g["viaggio"]), int(H * 0.07), Stile.PERGAMENA, "medio")
		lv.clip_text = true
		lv.custom_minimum_size = Vector2(lr, 0)
		col.add_child(lv)
	var lp_t := Stile.etichetta(titolo_g, int(H * 0.085), Stile.ORO, "titolo")
	lp_t.clip_text = true
	lp_t.custom_minimum_size = Vector2(lr, 0)
	col.add_child(lp_t)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 6)
	riga.size_flags_vertical = Control.SIZE_EXPAND_FILL
	riga.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(riga)
	var gs: float = clamp(H * 0.24, 36.0, 72.0)
	var n_g: int = g["guardiani"].size()
	if extra.size() > 0:
		var le := Stile.etichetta(" · ".join(extra), int(H * 0.062), Stile.PERGAMENA, "medio")
		le.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.custom_minimum_size = Vector2(max(80.0, lr - n_g * (gs + 6)), 0)
		riga.add_child(le)
	# guardiani sconfitti (cliccabili per il dono)
	for kg in n_g:
		var gg: Dictionary = g["guardiani"][kg]
		var img_g: String = Dati.tessere()["retro_guardiano"] if gg["usato"] else Dati.per_id("guardiani", gg["id"])["img"]
		var cg := Control.new()
		cg.custom_minimum_size = Vector2(gs, gs)
		var tg := TextureRect.new()
		tg.texture = Stile.tex(img_g)
		tg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tg.size = Vector2(gs, gs)
		tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cg.add_child(tg)
		riga.add_child(cg)
		_rendi_interattivo(cg, "dono:%d" % kg)

## Giornali della Giornalista: tessere nelle finestre, articoli pubblicati, approfondimenti.
func _disegna_giornali(g: Dictionary, u: float, base_y: float) -> void:
	var arts: Array = Dati.tessere()["articoli"]
	var centri := [Vector2(923, 186), Vector2(1117, 186)]
	var rel := [[Vector2(-0.24, -0.33), Vector2(0.24, -0.33)], [Vector2(-0.24, 0.03), Vector2(0.24, 0.03)], [Vector2(0, 0.36)]]
	for t in g["giornali"].size():
		var gg: Dictionary = g["giornali"][t]
		var dati: Dictionary = Dati.tessere()["giornali"][gg["id"]][gg["lato"]]
		var c: Vector2 = centri[t]
		# la finestra della plancia è bianca: sotto la tessera si vede il legno del tavolo
		var fondo := ColorRect.new()
		fondo.color = Color("#5b3d22")
		fondo.size = Vector2(140, 162) * u
		fondo.position = Vector2((c.x - 70) * u, base_y + 101 * u)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plancia_box.add_child(fondo)
		_immagine(plancia_box, dati["img"], Vector2(c.x * u, base_y + c.y * u), 158 * u)
		for r in 3:
			for k in gg["pub"][r].size():
				var p: Vector2 = c + rel[r][k] * 150.0
				var chiave := "pubblica:%d:%d:%d" % [t, r, k]
				if gg["pub"][r][k]:
					_immagine(plancia_box, arts[(t * 5 + r * 2 + k) % arts.size()], Vector2(p.x * u, base_y + p.y * u), 52 * u)
				elif _opz_mappa.has(chiave):
					var z := Panel.new()
					z.add_theme_stylebox_override("panel", Stile.riquadro(Color(1, 0.85, 0.3, 0.25), Stile.ORO, 6, 2))
					z.size = Vector2(66, 40) * u
					z.position = Vector2(p.x * u, base_y + p.y * u) - z.size / 2.0
					plancia_box.add_child(z)
					_rendi_interattivo(z, chiave)
	# articoli di approfondimento ancora da scrivere (tacche in alto)
	var tacche := [Vector2(925, 18), Vector2(1020, 18), Vector2(1114, 18)]
	for k in mini(int(g["speciali"]), 3):
		_immagine(plancia_box, arts[(10 + k) % arts.size()], Vector2(tacche[k].x * u, base_y + tacche[k].y * u), 56 * u)
	# articoli scritti e non ancora pubblicati, sulla cassa dei rifornimenti
	for k in int(g["articoli"]):
		_immagine(plancia_box, arts[k % arts.size()], Vector2((250 + k * 26) * u, base_y + 300 * u), 50 * u)

## Macchina della Meccanica: la ruota gira di 90 gradi a ogni ingranaggio, con le rotelle d'oro.
func _disegna_macchina(g: Dictionary, u: float, base_y: float) -> void:
	var dc: Dictionary = Dati.tessere()["capi"]["meccanica"]
	var centro := Vector2(1095 * u, base_y + 165 * u)
	var theta: float = deg_to_rad(45.0 + 90.0 * int(g["macchina"]["rot"]))
	var lato: float = 330.0 * u
	_immagine(plancia_box, dc["ruota"], centro, lato, "", "", theta)
	var basi := [225.0, 315.0, 45.0, 135.0]
	for k in 4:
		var rid = g["macchina"]["oro"][k]
		if rid == null:
			continue
		var ang: float = deg_to_rad(basi[k]) + theta
		var p: Vector2 = centro + Vector2(cos(ang), sin(ang)) * lato * 0.30
		_immagine(plancia_box, m.rotella(rid)["img"], p, 62 * u, "", "", ang + PI / 2.0)

# --------------------------------------------------------------------- mano
func _disegna_mano() -> void:
	for ch in mano_box.get_children():
		ch.queue_free()
	var gi := giocatore_mostrato()
	var g: Dictionary = m.s["giocatori"][gi]
	var nascosta: bool = modo_tv or (umani_locali.size() > 0 and not umani_locali.has(gi))
	var W := mano_box.size.x
	var H := mano_box.size.y
	var carte: Array = g["mano"]
	# carte proposte da una scelta (es. Orecchino, Kit di Pronto Soccorso): mostrate in mano
	var extra := []
	for k in _opz_mappa:
		if k.begins_with("carta:"):
			var uid: String = k.substr(6)
			var in_cima: bool = m.s["pile"]["oggetti"].slice(0, 1).has(uid) or m.s["pile"]["artefatti"].slice(0, 1).has(uid)
			if not carte.has(uid) and not g["gioco"].has(uid) and not m.s["fila"]["oggetti"].has(uid) and not m.s["fila"]["artefatti"].has(uid) and (not in_cima or TAGLIO > 0.0):
				extra.append(uid)
	var tutte: Array = carte + extra
	if tutte.is_empty():
		var l := Stile.etichetta("Nessuna carta in mano", 24, Stile.PERGAMENA, "corsivo")
		l.position = Vector2(20, 20)
		mano_box.add_child(l)
		return
	var n: int = tutte.size()
	# disposizione su una o due righe con carte il più grandi possibile
	var righe: int = 1 if n <= 4 else 2
	var per_riga: int = int(ceil(float(n) / righe))
	var lc: float = min((W - 20) / per_riga - 8, (H - 10) / righe / 1.394 - 6)
	lc = clamp(lc, 80.0, 260.0)
	var hc: float = lc * 1.394
	for i in n:
		var uid: String = tutte[i]
		var riga: int = i / per_riga
		var col: int = i % per_riga
		var centro := Vector2(14 + col * (lc + 8) + lc / 2.0, 6 + riga * (hc + 6) + hc / 2.0)
		if nascosta and not extra.has(uid):
			var dorso := Panel.new()
			dorso.add_theme_stylebox_override("panel", Stile.riquadro(Color("#5a3d1e"), Stile.ORO, 10, 3))
			dorso.size = Vector2(lc, hc)
			dorso.position = centro - dorso.size / 2.0
			mano_box.add_child(dorso)
		else:
			_immagine(mano_box, Dati.carta(uid).get("img", ""), centro, lc, "carta:" + uid, uid)
	# area di gioco del giocatore (carte usate in questo round) come striscia compatta
	if g["gioco"].size() > 0:
		var lg := Stile.etichetta("In gioco: %d" % g["gioco"].size(), 18, Stile.PERGAMENA, "medio")
		lg.position = Vector2(W - 140, H - 26)
		mano_box.add_child(lg)

# --------------------------------------------------------------------- colonna sinistra
func _disegna_sinistra() -> void:
	for ch in pannello_sx.get_children():
		ch.queue_free()
	var s: Dictionary = m.s
	var tit := Stile.etichetta("Round %s di V" % ["I", "II", "III", "IV", "V"][s["round"] - 1], 30, Stile.ORO, "titolo")
	pannello_sx.add_child(tit)
	if TAGLIO > 0.0:
		var mz := Stile.etichetta("Mazzo artefatti %d · Mazzo oggetti %d\nPaure %d · Esiliati %d artefatti, %d oggetti" % [s["pile"]["artefatti"].size(), s["pile"]["oggetti"].size(), s["pile"]["paura"], s["esilio"]["artefatti"].size(), s["esilio"]["oggetti"].size()], 17, Stile.PERGAMENA, "medio")
		mz.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mz.custom_minimum_size = Vector2(200, 0)
		pannello_sx.add_child(mz)
	for gi in s["n"]:
		var g: Dictionary = s["giocatori"][gi]
		var pc := PanelContainer.new()
		var attivo: bool = gi == int(s["turno"])
		pc.add_theme_stylebox_override("panel", Stile.riquadro(Stile.PERGAMENA if attivo else Color("#cbb88f"), Stile.COLORI_GIOCATORE.get(g["colore"], Stile.ORO), 8, 4 if attivo else 2))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		pc.add_child(vb)
		var nome := "%s%s%s" % [g["nome"], "  (IA)" if g["ia"] else "", "  – ha passato" if g["passato"] else ""]
		var l1 := Stile.etichetta(nome, 20, Stile.COLORI_GIOCATORE.get(g["colore"], Stile.INCHIOSTRO).darkened(0.25), "grassetto")
		l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l1.custom_minimum_size = Vector2(200, 0)
		vb.add_child(l1)
		var r: Dictionary = g["risorse"]
		var l2 := Stile.etichetta("Punti %d · Monete %d · Bussole %d" % [m.punteggio(g)["totale"], r["moneta"], r["bussola"]], 17)
		vb.add_child(l2)
		var l3 := Stile.etichetta("Tavolette %d%s · Frecce %d · Gioielli %d" % [r["tavoletta"], (" (oscure %d)" % g["oscure"]) if int(g.get("oscure", 0)) > 0 else "", r["freccia"], r["gioiello"]], 17)
		vb.add_child(l3)
		var l4 := Stile.etichetta("Mano %d · Mazzo %d · Archeologi %d/%d" % [g["mano"].size(), g["mazzo"].size(), m.archeologi_liberi(g), g["archeologi"].size()], 17)
		vb.add_child(l4)
		pannello_sx.add_child(pc)
	if s.get("solo", false):
		var rv: Dictionary = s["rivale"]
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Stile.riquadro(Color("#bdb5a6"), Color("#6c6c6c"), 8, 2))
		var l := Stile.etichetta("Spedizione rivale\nPunti %d · azioni rimaste %d" % [m.punteggio_rivale()["totale"], rv["pila"].size()], 18)
		pc.add_child(l)
		pannello_sx.add_child(pc)
	# diario
	var diario := Stile.etichetta("Diario", 24, Stile.ORO, "titolo")
	pannello_sx.add_child(diario)
	var log: Array = s["log"]
	var testo := "\n".join(log.slice(max(0, log.size() - 9)))
	var ld := Stile.etichetta(testo, 16, Stile.PERGAMENA)
	ld.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ld.custom_minimum_size = Vector2(200, 0)
	ld.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ld.clip_text = true
	pannello_sx.add_child(ld)
	var esci_b := Stile.pulsante("Menu principale", 18)
	esci_b.pressed.connect(func(): esci.emit())
	pannello_sx.add_child(esci_b)

# --------------------------------------------------------------------- barra delle decisioni
func _disegna_barra(r: Dictionary, mia: bool) -> void:
	for ch in barra_pulsanti.get_children():
		ch.queue_free()
	if r.is_empty():
		barra_testo.text = ""
		return
	var gi: int = r["giocatore"]
	var g: Dictionary = m.s["giocatori"][gi]
	if not mia:
		_adatta_barra.call_deferred()
		barra_testo.text = "%s sta pensando..." % g["nome"] if g["ia"] else ("Tocca a %s: scegli sul telefono." % g["nome"] if modo_tv else "In attesa di %s" % g["nome"])
		return
	var testo: String = r["testo"]
	if r["gestore"] == "menu":
		testo = "Tocca a te, %s. %s" % [g["nome"], "Scegli un'azione principale: tocca una carta, un sito, una casella di ricerca o una carta della fila." if not m.s["azione_fatta"] else "Azione principale fatta: puoi usare azioni gratuite o terminare il turno."]
	barra_testo.text = testo
	for o in r["opzioni"]:
		# chi ha un elemento sul tavolo si sceglie lì; tutto il resto è un pulsante, così nessuna scelta resta nascosta
		var ch := _chiave_opzione(o)
		if ch != "" and _disegnate.has(ch) and not _opz_doppie.has(o):
			continue
		var b := Stile.pulsante(_testo_breve(o), 20)
		var figura := ""
		if o.has("bonus"):
			figura = Dati.per_id("bonus", str(o["bonus"])).get("img", "")
		elif o.has("soccorso"):
			figura = Dati.per_id("assistenti", str(o["soccorso"])).get("img", "")
		if figura != "":
			b.icon = Stile.tex(figura)
			b.add_theme_constant_override("icon_max_width", 46)
		b.pressed.connect(_scegli.bind(o))
		barra_pulsanti.add_child(b)
	_adatta_barra.call_deferred()

## La barra delle scelte cresce verso l'alto quanto serve: nessun pulsante finisce fuori dallo schermo.
func _adatta_barra() -> void:
	for giro in 2:
		barra.size = Vector2(barra.size.x, 0)
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var h: float = max(120.0, barra.size.y)
	barra.size = Vector2(barra.size.x, h)
	barra.position.y = size.y - h - 6

func _testo_breve(o: Dictionary) -> String:
	var t: String = o.get("testo", str(o["id"]))
	return t

# --------------------------------------------------------------------- anteprima
func _mostra_anteprima(uid: String) -> void:
	if uid == "":
		return
	var c := Dati.carta(uid)
	for ch in anteprima.get_children():
		ch.queue_free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	anteprima.add_child(vb)
	var img := TextureRect.new()
	img.texture = Stile.tex(c.get("img", ""))
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var lw: float = min(400.0, size.y * 0.5 / 1.394)
	img.custom_minimum_size = Vector2(lw, lw * 1.394)
	vb.add_child(img)
	var t := Stile.etichetta(c.get("nome", ""), 26, Stile.ORO, "titolo")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var d := Stile.etichetta(c.get("testo", ""), 20, Stile.PERGAMENA)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(lw, 0)
	vb.add_child(d)
	anteprima.visible = true
	anteprima.reset_size()
	anteprima.position = Vector2(vista.position.x + 20, 20)

func _nascondi_anteprima() -> void:
	anteprima.visible = false

# --------------------------------------------------------------------- fine partita
## Salva il LOG della partita (per allenare la IA): nel browser lo scarica, altrove lo scrive nella cartella dell'utente.
func _scarica_log() -> void:
	var testo := JSON.stringify(m.log_partita(), " ")
	var nome := "arnak_%s.json" % Time.get_datetime_string_from_system().replace(":", "-")
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(testo.to_utf8_buffer(), nome, "application/json")
	else:
		var f := FileAccess.open("user://" + nome, FileAccess.WRITE)
		if f:
			f.store_string(testo)
			f.close()
			OS.shell_open(ProjectSettings.globalize_path("user://"))

func _mostra_finale() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Stile.riquadro(Stile.PERGAMENA, Stile.ORO, 16, 4))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	vb.add_child(Stile.etichetta("La spedizione è conclusa", 40, Stile.INCHIOSTRO, "titolo"))
	var griglia := GridContainer.new()
	var chiavi := ["ricerca", "templi", "idoli", "guardiani", "carte", "paura", "totale"]
	var titoli := ["Spedizione", "Ricerca", "Templi", "Idoli", "Guardiani", "Carte", "Paura", "Totale"]
	if m.s.get("altari", []).size() > 0:
		chiavi.insert(6, "altari")
		titoli.insert(7, "Altari")
	griglia.columns = titoli.size()
	griglia.add_theme_constant_override("h_separation", 18)
	vb.add_child(griglia)
	for h in titoli:
		griglia.add_child(Stile.etichetta(h, 22, Stile.INCHIOSTRO, "grassetto"))
	var righe := []
	for x in m.classifica():
		righe.append([x["nome"], x["dettaglio"]])
	if m.s.get("solo", false):
		righe.append(["Spedizione rivale", m.punteggio_rivale()])
	for rg in righe:
		var d: Dictionary = rg[1]
		griglia.add_child(Stile.etichetta(rg[0], 22, Stile.INCHIOSTRO, "medio"))
		for k in chiavi:
			griglia.add_child(Stile.etichetta(str(d.get(k, 0)), 22, Stile.INCHIOSTRO, "grassetto" if k == "totale" else "testo"))
	var riga_p := HBoxContainer.new()
	riga_p.add_theme_constant_override("separation", 16)
	vb.add_child(riga_p)
	var bl := Stile.pulsante("Scarica il log della partita", 24)
	bl.pressed.connect(_scarica_log)
	riga_p.add_child(bl)
	var b := Stile.pulsante("Torna al menu", 24)
	b.pressed.connect(func(): esci.emit())
	riga_p.add_child(b)
	add_child(pc)
	pc.reset_size()
	pc.position = (size - pc.size) / 2.0
