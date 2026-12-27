## Regolamento consultabile a pagine (niente scorrimento): indice, pagina precedente e successiva.
extends Control

var pagine: Array = []
var corrente := -1
var corpo: VBoxContainer

func _ready() -> void:
	theme = Stile.tema()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pagine = JSON.parse_string(FileAccess.get_file_as_string("res://data/regolamento.json"))["pagine"]
	var sf := ColorRect.new()
	sf.color = Color(0.04, 0.08, 0.05, 0.92)
	sf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sf)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Stile.riquadro(Stile.PERGAMENA, Stile.ORO, 18, 4))
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.offset_left = 40
	pc.offset_top = 30
	pc.offset_right = -40
	pc.offset_bottom = -30
	add_child(pc)
	corpo = VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 10)
	pc.add_child(corpo)
	_indice()

func _pulsanti_basso(h: HBoxContainer) -> void:
	var chiudi := Stile.pulsante("Chiudi", 22)
	chiudi.pressed.connect(queue_free)
	h.add_child(chiudi)

func _indice() -> void:
	corrente = -1
	for ch in corpo.get_children():
		ch.queue_free()
	corpo.add_child(Stile.etichetta("Regolamento – Le Rovine Perdute di Arnak", 40, Stile.INCHIOSTRO, "titolo"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_child(g)
	for i in pagine.size():
		var b := Stile.pulsante("%d. %s" % [i + 1, pagine[i]["titolo"]], 22)
		b.custom_minimum_size = Vector2(520, 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_mostra.bind(i))
		g.add_child(b)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	corpo.add_child(h)
	_pulsanti_basso(h)

func _mostra(i: int) -> void:
	corrente = i
	for ch in corpo.get_children():
		ch.queue_free()
	var p: Dictionary = pagine[i]
	corpo.add_child(Stile.etichetta("%d. %s" % [i + 1, p["titolo"]], 38, Stile.INCHIOSTRO, "titolo"))
	var testo := Stile.etichetta(p["testo"], 24, Stile.INCHIOSTRO, "testo")
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	testo.custom_minimum_size = Vector2(400, 0)
	testo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	testo.clip_text = true
	corpo.add_child(testo)
	# riduce il carattere finché il testo sta nella pagina
	_adatta.call_deferred(testo)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	corpo.add_child(h)
	var ind := Stile.pulsante("Indice", 22)
	ind.pressed.connect(_indice)
	h.add_child(ind)
	var prec := Stile.pulsante("Pagina precedente", 22)
	prec.disabled = i == 0
	prec.pressed.connect(func(): _mostra(i - 1))
	h.add_child(prec)
	var succ := Stile.pulsante("Pagina successiva", 22)
	succ.disabled = i >= pagine.size() - 1
	succ.pressed.connect(func(): _mostra(i + 1))
	h.add_child(succ)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	_pulsanti_basso(h)

func _adatta(l: Label) -> void:
	# la misura della pagina è giusta solo dopo che la grafica si è disposta
	for k in 2:
		await get_tree().process_frame
		if not is_instance_valid(l) or not is_inside_tree():
			return
	var dim := 34
	while dim > 15:
		l.add_theme_font_size_override("font_size", dim)
		var f := Stile.font("testo")
		var alt := f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, dim).y
		if alt <= l.size.y:
			break
		dim -= 1
