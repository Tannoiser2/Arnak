## Menu principale e orchestrazione delle modalità di gioco.
extends Control

const SALVATAGGIO := "user://partita_arnak.json"
var tavolo: Tavolo
var menu: Control
var posti := []      # [{tipo: "umano"|"ia"|"vuoto", nome, livello}]

func _ready() -> void:
	theme = Stile.tema()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Dati.carica()
	posti = [{"tipo": "umano", "nome": "Stefano", "livello": 2, "capo": ""}, {"tipo": "ia", "nome": "Prof. Kutil", "livello": 2, "capo": ""},
		{"tipo": "vuoto", "nome": "Ruby", "livello": 2, "capo": ""}, {"tipo": "vuoto", "nome": "Dr. Ara", "livello": 2, "capo": ""}]
	var args := OS.get_cmdline_user_args()
	if args.has("--prova"):
		_avvia_partita({"giocatori": [{"nome": "Stefano"}, {"nome": "Prof. Kutil", "ia": true}], "seme": 42})
		return
	_mostra_menu()

var lato := "uccello"         # tempio scelto nel menu

func _mostra_menu() -> void:
	if tavolo:
		tavolo.queue_free()
		tavolo = null
	if menu:
		menu.queue_free()
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var sfondo := TextureRect.new()
	sfondo.texture = Stile.tex(Dati.tabellone()["img"])
	sfondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sfondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sfondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sfondo.modulate = Color(0.55, 0.5, 0.45)
	menu.add_child(sfondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(centro)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Stile.riquadro(Color(0.91, 0.84, 0.69, 0.96), Stile.ORO, 18, 4))
	centro.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(960, 0)
	pc.add_child(vb)
	var t1 := Stile.etichetta("Le Rovine Perdute di Arnak", 56, Stile.INCHIOSTRO, "titolo")
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t1)
	var t2 := Stile.etichetta("Esplora l'isola, scopri i siti, affronta i guardiani e trova il Tempio Perduto", 22, Stile.INCHIOSTRO, "corsivo")
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t2.custom_minimum_size = Vector2(700, 0)
	vb.add_child(t2)
	vb.add_child(HSeparator.new())
	vb.add_child(Stile.etichetta("Spedizioni al tavolo", 28, Stile.INCHIOSTRO, "titolo_medio"))
	for i in 4:
		vb.add_child(_riga_posto(i))
	var nota := Stile.etichetta("Con un solo umano e nessun altro posto, giochi in solitario contro la spedizione rivale.", 18, Stile.INCHIOSTRO, "corsivo")
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.custom_minimum_size = Vector2(700, 0)
	vb.add_child(nota)
	vb.add_child(scelta_tempio(lato, func(k): lato = k))
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(riga)
	var gioca := Stile.pulsante("Inizia la spedizione", 26)
	gioca.pressed.connect(_inizia_locale)
	riga.add_child(gioca)
	if FileAccess.file_exists(SALVATAGGIO):
		var riprendi := Stile.pulsante("Riprendi la partita", 26)
		riprendi.pressed.connect(_riprendi)
		riga.add_child(riprendi)
	var riga2 := HBoxContainer.new()
	riga2.add_theme_constant_override("separation", 10)
	riga2.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(riga2)
	var tut := Stile.pulsante("Tutorial guidato", 22)
	tut.pressed.connect(_avvia_tutorial)
	riga2.add_child(tut)
	var reg := Stile.pulsante("Regolamento", 22)
	reg.pressed.connect(_mostra_regolamento)
	riga2.add_child(reg)
	var onl := Stile.pulsante("TV e telefoni / Online", 22)
	onl.pressed.connect(_mostra_online)
	riga2.add_child(onl)

const LATI := ["uccello", "serpente", "scimmia", "lucertola", "gufo", "ragno", "albero", "cascata"]
const LATI_NOTE := {
	"uccello": "Il percorso consigliato per la prima partita.",
	"serpente": "Viaggi più insidiosi, un ponte che costa un idolo e assistenti da soccorrere.",
	"scimmia": "Tessere segrete, un artefatto custodito e due strade per lente e quaderno.",
	"lucertola": "Un guardiano sbarra la strada e un vulcano cancella i siti: per esperti.",
	"gufo": "Sentieri Tortuosi: tessere del Gufo da comprare lungo il percorso, passaggi segreti e una lanterna.",
	"ragno": "Sentieri Tortuosi: tavolette oscure per invocare gli altari e usarne gli artefatti, ma ogni tavoletta può costare punti.",
	"albero": "Spedizione Scomparsa: due camere dove offrire idoli in cambio di ricompense e pile di idoli segreti per il quaderno.",
	"cascata": "Spedizione Scomparsa: un sito nascosto dietro la cascata, costi che cambiano e una scorciatoia per il tempio."}

## Quattro pulsanti con il disegno del tempio e il nome; sotto, una riga che spiega quello scelto.
static func scelta_tempio(attuale: String, al_cambio: Callable, scala: float = 1.0) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(Stile.etichetta("Tempio da raggiungere", int(28 * scala), Stile.INCHIOSTRO, "titolo_medio"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var nota := Stile.etichetta(LATI_NOTE[attuale], int(18 * scala), Stile.INCHIOSTRO, "corsivo")
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.custom_minimum_size = Vector2(400, 0)
	var gruppo := ButtonGroup.new()
	for l in LATI:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = gruppo
		b.button_pressed = l == attuale
		b.custom_minimum_size = Vector2(80, 118) * scala
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_contents = true
		b.add_theme_stylebox_override("normal", Stile.riquadro(Color(0.2, 0.15, 0.1), Color(0.35, 0.26, 0.16), 8, 3))
		b.add_theme_stylebox_override("hover", Stile.riquadro(Color(0.2, 0.15, 0.1), Stile.PERGAMENA, 8, 3))
		b.add_theme_stylebox_override("pressed", Stile.riquadro(Color(0.2, 0.15, 0.1), Stile.ORO, 8, 6))
		var im := TextureRect.new()
		var at := AtlasTexture.new()
		at.atlas = Stile.tex(Dati.tabellone(l)["img"])
		var reg: Array = Dati.tabellone(l).get("anteprima", [1590, 1060, 780, 380])
		at.region = Rect2(reg[0], reg[1], reg[2], reg[3])
		im.texture = at
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		im.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(im)
		var t := Stile.etichetta(l.capitalize(), int(22 * scala), Color.WHITE, "titolo")
		t.add_theme_color_override("font_outline_color", Color.BLACK)
		t.add_theme_constant_override("outline_size", 8)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		b.pressed.connect(func():
			nota.text = LATI_NOTE[l]
			al_cambio.call(l))
		h.add_child(b)
	v.add_child(nota)
	return v

func _riga_posto(i: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var colore := ColorRect.new()
	colore.color = Stile.COLORI_GIOCATORE[Motore.COLORI[i]]
	colore.custom_minimum_size = Vector2(28, 28)
	h.add_child(colore)
	var tipo := OptionButton.new()
	for t in ["Umano", "IA facile", "IA normale", "IA esperta", "Vuoto"]:
		tipo.add_item(t)
	var p: Dictionary = posti[i]
	tipo.selected = 0 if p["tipo"] == "umano" else (4 if p["tipo"] == "vuoto" else int(p["livello"]))
	tipo.custom_minimum_size = Vector2(200, 0)
	tipo.add_theme_font_override("font", Stile.font("medio"))
	tipo.add_theme_font_size_override("font_size", 20)
	tipo.item_selected.connect(func(k):
		posti[i]["tipo"] = "umano" if k == 0 else ("vuoto" if k == 4 else "ia")
		if k >= 1 and k <= 3:
			posti[i]["livello"] = k)
	h.add_child(tipo)
	var nome := LineEdit.new()
	nome.text = p["nome"]
	nome.custom_minimum_size = Vector2(320, 0)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.add_theme_font_override("font", Stile.font("testo"))
	nome.add_theme_font_size_override("font_size", 20)
	nome.text_changed.connect(func(t): posti[i]["nome"] = t)
	h.add_child(nome)
	var capo := OptionButton.new()
	var chiavi := ["", "casuale", "capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico", "giornalista", "meccanica"]
	for t in ["Senza capo", "Capo a caso", "Capitano", "Falconiera", "Baronessa", "Professore", "Esploratrice", "Mistico", "Giornalista", "Meccanica"]:
		capo.add_item(t)
	capo.selected = max(0, chiavi.find(p.get("capo", "")))
	capo.custom_minimum_size = Vector2(190, 0)
	capo.add_theme_font_override("font", Stile.font("medio"))
	capo.add_theme_font_size_override("font_size", 20)
	capo.item_selected.connect(func(k): posti[i]["capo"] = chiavi[k])
	h.add_child(capo)
	return h

func _inizia_locale() -> void:
	var gioc := []
	var liberi := ["capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico", "giornalista", "meccanica"]
	for p in posti:
		if p["capo"] in liberi:
			liberi.erase(p["capo"])
	liberi.shuffle()
	for p in posti:
		if p["tipo"] == "vuoto":
			continue
		var capo: String = p.get("capo", "")
		if capo != "" and capo != "casuale" and gioc.any(func(x): return x["capo"] == capo):
			capo = "casuale"
		if capo == "casuale":
			capo = liberi.pop_back() if liberi.size() > 0 else ""
		gioc.append({"nome": p["nome"], "ia": p["tipo"] == "ia", "livello_ia": p["livello"], "colore": Motore.COLORI[posti.find(p)], "capo": capo})
	if gioc.is_empty():
		return
	_avvia_partita({"giocatori": gioc, "lato": lato})

func _avvia_partita(opzioni: Dictionary, stato = null) -> void:
	if menu:
		menu.queue_free()
		menu = null
	var m := Motore.new()
	if stato != null:
		m.s = stato
		Dati.carica()
	else:
		m.nuova_partita(opzioni)
	tavolo = Tavolo.new()
	add_child(tavolo)
	var umani := []
	for i in m.s["n"]:
		if not m.s["giocatori"][i]["ia"]:
			umani.append(i)
	# con più umani allo stesso schermo il tavolo mostra la mano di chi deve decidere
	tavolo.avvia(m, [] if umani.size() > 1 else umani)
	tavolo.esci.connect(_mostra_menu)
	m.cambiato.connect(func(): _salva(m))
	if stato != null:
		m._esegui()

func _salva(m: Motore) -> void:
	if m.s.get("finita", false):
		if FileAccess.file_exists(SALVATAGGIO):
			DirAccess.remove_absolute(SALVATAGGIO)
		return
	var f := FileAccess.open(SALVATAGGIO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(m.s))

func _riprendi() -> void:
	var testo := FileAccess.get_file_as_string(SALVATAGGIO)
	var stato = JSON.parse_string(testo)
	if stato is Dictionary:
		_avvia_partita({}, _ripara_tipi(stato))

## JSON trasforma gli interi in float: li riporta a interi dove servono.
func _ripara_tipi(v):
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ripara_tipi(v[k])
		return d
	if v is Array:
		var a := []
		for x in v:
			a.append(_ripara_tipi(x))
		return a
	if v is float and v == floor(v) and abs(v) < 1e15:
		return int(v)
	return v

func _avvia_tutorial() -> void:
	var T = load("res://scripts/gui/tutorial.gd")
	if T == null:
		return
	_avvia_partita({"giocatori": [{"nome": "Tu"}, {"nome": "Prof. Kutil", "ia": true, "livello_ia": 1}], "seme": 2020})
	tavolo.tutorial = T.new()
	tavolo.tutorial.inizia(tavolo)
	tavolo.aggiorna()

func _mostra_regolamento() -> void:
	var R = load("res://scripts/gui/regolamento.gd")
	if R == null:
		return
	var r = R.new()
	add_child(r)

func _mostra_online() -> void:
	var O = load("res://scripts/rete/menu_online.gd")
	if O == null:
		return
	var o = O.new()
	add_child(o)
	o.avvia_partita.connect(func(m, umani, tv): _avvia_da_rete(m, umani, tv))

func _avvia_da_rete(m: Motore, umani: Array, tv: bool) -> void:
	if menu:
		menu.queue_free()
		menu = null
	tavolo = Tavolo.new()
	add_child(tavolo)
	tavolo.avvia(m, umani, tv)
	tavolo.esci.connect(_mostra_menu)
