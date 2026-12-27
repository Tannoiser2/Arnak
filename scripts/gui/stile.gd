## Caratteri, colori e piccole utilità grafiche a tema Arnak (pergamena, giungla, oro).
class_name Stile
extends RefCounted

const PERGAMENA := Color("#e9d8b0")
const PERGAMENA_SCURA := Color("#c9ab72")
const INCHIOSTRO := Color("#3a2714")
const ORO := Color("#e0b04a")
const GIUNGLA := Color("#1f3a2c")
const GIUNGLA_CHIARA := Color("#2f5a41")
const EVIDENZA := Color("#ffd75a")
const COLORI_GIOCATORE := {"rosso": Color("#c0392b"), "blu": Color("#2e6fb7"), "verde": Color("#3c9a4a"), "giallo": Color("#e3b51c")}

static var _font := {}
static var _tex := {}

static func font(nome: String = "testo") -> Font:
	if _font.has(nome):
		return _font[nome]
	var file: String = {"testo": "Alegreya-Regular.ttf", "medio": "Alegreya-Medium.ttf", "grassetto": "Alegreya-Bold.ttf",
		"corsivo": "Alegreya-Italic.ttf", "titolo": "AlegreyaSC-Bold.ttf", "titolo_medio": "AlegreyaSC-Medium.ttf"}[nome]
	var f := load("res://assets/font/" + file) as Font
	_font[nome] = f
	return f

static func tex(percorso: String) -> Texture2D:
	if percorso == "":
		return null
	if _tex.has(percorso):
		return _tex[percorso]
	var t: Texture2D = load(percorso) if ResourceLoader.exists(percorso) else null
	_tex[percorso] = t
	return t

static func etichetta(testo: String, dim: int = 22, colore: Color = INCHIOSTRO, nome_font: String = "testo") -> Label:
	var l := Label.new()
	l.text = testo
	l.add_theme_font_override("font", font(nome_font))
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", colore)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func riquadro(colore: Color = PERGAMENA, bordo: Color = PERGAMENA_SCURA, raggio: int = 10, spessore: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = colore
	sb.border_color = bordo
	sb.set_border_width_all(spessore)
	sb.set_corner_radius_all(raggio)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	return sb

static func pulsante(testo: String, dim: int = 22) -> Button:
	var b := Button.new()
	b.text = testo
	b.add_theme_font_override("font", font("medio"))
	b.add_theme_font_size_override("font_size", dim)
	b.add_theme_color_override("font_color", INCHIOSTRO)
	b.add_theme_color_override("font_hover_color", Color("#000000"))
	b.add_theme_color_override("font_pressed_color", Color("#000000"))
	b.add_theme_stylebox_override("normal", riquadro(PERGAMENA, PERGAMENA_SCURA, 8, 3))
	b.add_theme_stylebox_override("hover", riquadro(Color("#f6e7c4"), ORO, 8, 3))
	b.add_theme_stylebox_override("pressed", riquadro(PERGAMENA_SCURA, ORO, 8, 3))
	b.add_theme_stylebox_override("focus", riquadro(Color("#f6e7c4"), ORO, 8, 3))
	b.add_theme_stylebox_override("disabled", riquadro(Color("#9c8f78"), Color("#6c6252"), 8, 3))
	b.focus_mode = Control.FOCUS_NONE
	return b

static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = font("testo")
	t.default_font_size = 22
	return t
