## Sala online: la TV apre una stanza su Firebase (radice arnak/rooms), i giocatori entrano
## col telefono inquadrando il QR o da un altro schermo con il codice. I posti liberi vanno all'IA.
extends Control

signal avvia_partita(m: Motore, umani: Array, tv: bool)

var rete: Rete
var posti := {}          # indice -> {nome, uid}
var tipo_posti := ["telefono", "ia", "vuoto", "vuoto"]
var lato := "uccello"
var capo_posti := ["", "", "", ""]
const CAPI_CHIAVI := ["", "casuale", "capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico", "giornalista", "meccanica"]
const CAPI_NOMI := ["Senza capo", "Capo a caso", "Capitano", "Falconiera", "Baronessa", "Professore", "Esploratrice", "Mistico", "Giornalista", "Meccanica"]
var box: VBoxContainer
var lista: VBoxContainer
var qr_rect: TextureRect
var info: Label
var motore: Motore
var mio_posto := -1
var cliente := false
var tavolo: Tavolo

func _ready() -> void:
	theme = Stile.tema()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sf := ColorRect.new()
	sf.color = Color(0.06, 0.12, 0.08, 0.96)
	sf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sf)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Stile.riquadro(Stile.PERGAMENA, Stile.ORO, 16, 4))
	c.add_child(pc)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(820, 0)
	pc.add_child(box)
	_scelta()

func _pulisci() -> void:
	for ch in box.get_children():
		ch.queue_free()

func _scelta() -> void:
	_pulisci()
	box.add_child(Stile.etichetta("TV e telefoni / Online", 40, Stile.INCHIOSTRO, "titolo"))
	var t := Stile.etichetta("La TV fa da tavolo: i giocatori entrano col telefono inquadrando il QR code e giocano da lì. Chi è lontano può entrare da un altro schermo con il codice della stanza e vede il tavolo dal vivo. La partita si salva su Firebase.", 21)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(780, 0)
	box.add_child(t)
	if not rete.web:
		var w := Stile.etichetta("L'online funziona nella versione web del gioco (dalla ludoteca). Qui puoi giocare in locale e contro l'IA.", 20, Color("#8a2b16"), "grassetto")
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size = Vector2(780, 0)
		box.add_child(w)
	var b1 := Stile.pulsante("Apri il tavolo su questo schermo (TV)", 24)
	b1.disabled = not rete.web
	b1.pressed.connect(_apri_tavolo)
	box.add_child(b1)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var cod := LineEdit.new()
	cod.placeholder_text = "Codice stanza"
	cod.custom_minimum_size = Vector2(220, 0)
	cod.add_theme_font_size_override("font_size", 24)
	h.add_child(cod)
	var nom := LineEdit.new()
	nom.placeholder_text = "Il tuo nome"
	nom.custom_minimum_size = Vector2(260, 0)
	nom.add_theme_font_size_override("font_size", 24)
	h.add_child(nom)
	var b2 := Stile.pulsante("Unisciti da questo schermo", 22)
	b2.disabled = not rete.web
	b2.pressed.connect(func(): _unisciti(cod.text.strip_edges().to_upper(), nom.text.strip_edges()))
	h.add_child(b2)
	box.add_child(h)
	var b3 := Stile.pulsante("Indietro", 22)
	b3.pressed.connect(queue_free)
	box.add_child(b3)

# --------------------------------------------------------------------- TV (host)
func _apri_tavolo() -> void:
	_pulisci()
	box.add_child(Stile.etichetta("Stanza in preparazione...", 34, Stile.INCHIOSTRO, "titolo"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	box.add_child(h)
	qr_rect = TextureRect.new()
	qr_rect.custom_minimum_size = Vector2(300, 300)
	qr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h.add_child(qr_rect)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	info = Stile.etichetta("", 24, Stile.INCHIOSTRO, "medio")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(440, 0)
	v.add_child(info)
	lista = VBoxContainer.new()
	v.add_child(lista)
	box.add_child(preload("res://scripts/gui/principale.gd").scelta_tempio(lato, func(k): lato = k, 0.85))
	var b := Stile.pulsante("Inizia la spedizione", 26)
	b.pressed.connect(_inizia_host)
	box.add_child(b)
	var ind := Stile.pulsante("Indietro", 20)
	ind.pressed.connect(queue_free)
	box.add_child(ind)
	rete.avvia()
	_aggiorna_lista()

func _aggiorna_lista() -> void:
	if lista == null:
		return
	for ch in lista.get_children():
		ch.queue_free()
	for i in 4:
		var hb := HBoxContainer.new()
		var col := ColorRect.new()
		col.color = Stile.COLORI_GIOCATORE[Motore.COLORI[i]]
		col.custom_minimum_size = Vector2(26, 26)
		hb.add_child(col)
		var testo := ""
		if posti.has(i):
			testo = "%s (telefono)" % posti[i]["nome"]
		else:
			testo = "IA" if tipo_posti[i] == "ia" else "libero"
		var l := Stile.etichetta("Posto %d: %s" % [i + 1, testo], 22)
		l.custom_minimum_size = Vector2(300, 0)
		hb.add_child(l)
		if not posti.has(i):
			var b := Stile.pulsante("IA" if tipo_posti[i] != "ia" else "Togli IA", 18)
			b.pressed.connect(func():
				tipo_posti[i] = "vuoto" if tipo_posti[i] == "ia" else "ia"
				_aggiorna_lista())
			hb.add_child(b)
		var capo := OptionButton.new()
		for t in CAPI_NOMI:
			capo.add_item(t)
		capo.selected = max(0, CAPI_CHIAVI.find(capo_posti[i]))
		capo.custom_minimum_size = Vector2(190, 0)
		capo.add_theme_font_override("font", Stile.font("medio"))
		capo.add_theme_font_size_override("font_size", 18)
		capo.item_selected.connect(func(k): capo_posti[i] = CAPI_CHIAVI[k])
		hb.add_child(capo)
		lista.add_child(hb)

func _imposta_qr(testo: String) -> void:
	var bit := rete.qr(testo)
	if bit == "":
		return
	var n := int(sqrt(bit.length()))
	var img := Image.create(n + 8, n + 8, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if bit[y * n + x] == "1":
				img.set_pixel(x + 4, y + 4, Color.BLACK)
	qr_rect.texture = ImageTexture.create_from_image(img)

func _inizia_host() -> void:
	var gioc := []
	var umani_remoti := {}
	for i in 4:
		if posti.has(i):
			umani_remoti[gioc.size()] = i
			gioc.append({"nome": posti[i]["nome"], "ia": false, "colore": Motore.COLORI[i], "posto": i})
		elif tipo_posti[i] == "ia":
			gioc.append({"nome": ["Prof. Kutil", "Ruby", "Dr. Ara", "Mina"][i], "ia": true, "livello_ia": 3, "colore": Motore.COLORI[i], "posto": i})
	if gioc.is_empty():
		return
	var liberi := ["capitano", "falconiera", "baronessa", "professore", "esploratrice", "mistico", "giornalista", "meccanica"]
	for c in capo_posti:
		liberi.erase(c)
	liberi.shuffle()
	for g in gioc:
		var c: String = capo_posti[int(g["posto"])]
		if c == "casuale":
			c = liberi.pop_back() if liberi.size() > 0 else ""
		g["capo"] = c
	motore = Motore.new()
	motore.nuova_partita({"giocatori": gioc, "lato": lato})
	motore.cambiato.connect(_pubblica)
	rete.fase("gioco")
	avvia_partita.emit(motore, [], true)
	_pubblica()
	visible = false

func _pubblica() -> void:
	if motore == null:
		return
	rete.stato(_stato_pubblico())
	rete.stato_completo(motore.s)
	rete.salva_partita({} if motore.s["finita"] else motore.s)

## Stato leggero per i telefoni: mano, risorse e opzioni del proprio posto.
func _stato_pubblico() -> Dictionary:
	var s := motore.s
	var r := motore.richiesta()
	var d := {"round": s["round"], "turno": s["turno"], "finita": s["finita"], "log": s["log"].slice(max(0, s["log"].size() - 6))}
	var gioc := []
	for i in s["n"]:
		var g: Dictionary = s["giocatori"][i]
		var mano := []
		for u in g["mano"]:
			var c := Dati.carta(u)
			mano.append({"u": u, "img": str(c.get("img", "")).replace("res://assets/", ""), "n": c.get("nome", "")})
		var ass := []
		for a in g["assistenti"]:
			var da := Dati.per_id("assistenti", a["id"])
			ass.append({"img": str(da["img_oro"] if a["oro"] else da["img"]).replace("res://assets/", ""), "stanco": a["stanco"]})
		gioc.append({"nome": g["nome"], "colore": g["colore"], "posto": g.get("posto", i), "ris": g["risorse"], "mano": mano,
			"punti": motore.punteggio(g)["totale"], "ass": ass, "passato": g["passato"], "ia": g["ia"]})
	d["giocatori"] = gioc
	if not r.is_empty():
		var opz := []
		for o in r["opzioni"]:
			var oo := {"id": str(o["id"]), "t": o.get("testo", "")}
			if o.has("carta"):
				oo["c"] = o["carta"]
				oo["img"] = str(Dati.carta(o["carta"]).get("img", "")).replace("res://assets/", "")
			opz.append(oo)
		d["richiesta"] = {"g": r["giocatore"], "testo": r["testo"], "opz": opz, "menu": r["gestore"] == "menu"}
	return d

# --------------------------------------------------------------------- eventi di rete
func _evento(e: Dictionary) -> void:
	match e.get("e", ""):
		"stanza":
			_imposta_qr(e.get("url", ""))
			if info:
				info.text = "Codice stanza: %s\nInquadra il QR col telefono oppure apri\n%s" % [e.get("codice", ""), e.get("url", "")]
		"posto":
			posti[int(e["i"])] = {"nome": e.get("nome", "Giocatore"), "uid": e.get("uid", "")}
			_aggiorna_lista()
		"via":
			posti.erase(int(e["i"]))
			_aggiorna_lista()
		"azione":
			if motore == null:
				return
			var r := motore.richiesta()
			if r.is_empty():
				return
			var g: Dictionary = motore.s["giocatori"][int(r["giocatore"])]
			if int(g.get("posto", -1)) == int(e.get("s", -2)) and not g["ia"]:
				motore.applica(str(e.get("v", "")))
		"posto_mio":
			mio_posto = int(e["i"])
		"stato":
			_stato_ricevuto(str(e.get("j", "")))
		"errore":
			if info:
				info.text = "Errore di rete: " + str(e.get("msg", ""))

# --------------------------------------------------------------------- cliente a distanza
func _unisciti(codice: String, nome: String) -> void:
	if codice.length() < 4:
		return
	cliente = true
	_pulisci()
	box.add_child(Stile.etichetta("Collegamento alla stanza %s..." % codice, 30, Stile.INCHIOSTRO, "titolo"))
	rete.segui(codice, nome if nome != "" else "Giocatore")

func _stato_ricevuto(j: String) -> void:
	var st = JSON.parse_string(j)
	if not st is Dictionary:
		return
	st = _ripara(st)
	if motore == null:
		motore = Motore.new()
		motore.s = st
		var mio := -1
		for i in st["n"]:
			if int(st["giocatori"][i].get("posto", -1)) == mio_posto:
				mio = i
		tavolo = Tavolo.new()
		tavolo.ia_locale = false
		tavolo.inoltra = func(id: String): rete.invia(mio_posto, id)
		get_parent().add_child(tavolo)
		tavolo.avvia(motore, [mio] if mio >= 0 else [999], false)
		tavolo.esci.connect(func(): tavolo.queue_free(); queue_free())
		visible = false
	else:
		motore.s = st
		tavolo.aggiorna()

func _ripara(v):
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ripara(v[k])
		return d
	if v is Array:
		var a := []
		for x in v:
			a.append(_ripara(x))
		return a
	if v is float and v == floor(v) and abs(v) < 1e15:
		return int(v)
	return v
