## Vista con pan, zoom e rotazione per mouse, trackpad e tocco (iPad).
## Un dito: trascina. Due dita: pizzica per lo zoom, ruota seguendo il verso delle dita
## e trascina col punto medio. Al rilascio di un dito la vista non salta.
class_name VistaMappa
extends Control

var contenuto: Control
var zoom := 1.0
var rotazione := 0.0
var spostamento := Vector2.ZERO
var dim_contenuto := Vector2(2400, 3377)
var zoom_min := 0.15
var zoom_max := 3.0

var _tocchi := {}
var _rif := {}
var _trascina_mouse := false
var _ultimo_mouse := Vector2.ZERO
var _mosso := 0.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if contenuto == null:
		contenuto = Control.new()
		contenuto.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(contenuto)
	resized.connect(centra)

func imposta_contenuto(c: Control, dim: Vector2) -> void:
	if contenuto and contenuto != c:
		contenuto.queue_free()
	contenuto = c
	dim_contenuto = dim
	c.size = dim
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(c)
	move_child(c, 0)
	centra()

func centra() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	zoom = min(size.x / dim_contenuto.x, size.y / dim_contenuto.y)
	zoom_min = zoom * 0.6
	rotazione = 0.0
	spostamento = (size - dim_contenuto * zoom) / 2.0
	_applica()

func _applica() -> void:
	if contenuto == null:
		return
	contenuto.pivot_offset = Vector2.ZERO
	contenuto.scale = Vector2(zoom, zoom)
	contenuto.rotation = rotazione
	contenuto.position = spostamento

## Zoom attorno a un punto dello schermo.
func _zoom_in(p: Vector2, fattore: float) -> void:
	var nuovo: float = clamp(zoom * fattore, zoom_min, zoom_max)
	var f: float = nuovo / zoom
	spostamento = p + (spostamento - p) * f
	zoom = nuovo
	_applica()

func _ruota_in(p: Vector2, angolo: float) -> void:
	spostamento = p + (spostamento - p).rotated(angolo)
	rotazione += angolo
	_applica()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_tocchi[ev.index] = ev.position
		else:
			_tocchi.erase(ev.index)
		_rif = _tocchi.duplicate()
		accept_event()
	elif ev is InputEventScreenDrag:
		_tocchi[ev.index] = ev.position
		if _tocchi.size() == 1 and _rif.has(ev.index):
			spostamento += ev.position - _rif[ev.index]
			_applica()
		elif _tocchi.size() >= 2:
			var k: Array = _tocchi.keys()
			if _rif.has(k[0]) and _rif.has(k[1]):
				var a0: Vector2 = _rif[k[0]]
				var b0: Vector2 = _rif[k[1]]
				var a1: Vector2 = _tocchi[k[0]]
				var b1: Vector2 = _tocchi[k[1]]
				var m0 := (a0 + b0) / 2.0
				var m1 := (a1 + b1) / 2.0
				spostamento += m1 - m0
				var d0 := a0.distance_to(b0)
				if d0 > 4.0:
					_zoom_in(m1, a1.distance_to(b1) / d0)
				# la rotazione segue il verso delle dita
				var ang := (b1 - a1).angle() - (b0 - a0).angle()
				ang = wrapf(ang, -PI, PI)
				_ruota_in(m1, ang)
		_rif = _tocchi.duplicate()
		accept_event()
	elif ev is InputEventMagnifyGesture:
		_zoom_in(ev.position, ev.factor)
		accept_event()
	elif ev is InputEventPanGesture:
		spostamento -= ev.delta * 12.0
		_applica()
		accept_event()
	elif ev is InputEventMouseButton:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_zoom_in(ev.position, 1.12)
			accept_event()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_zoom_in(ev.position, 1.0 / 1.12)
			accept_event()
		elif ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_trascina_mouse = ev.pressed
			_ultimo_mouse = ev.position
	elif ev is InputEventMouseMotion and _trascina_mouse and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_mask & MOUSE_BUTTON_MASK_RIGHT and ev.shift_pressed:
			_ruota_in(size / 2.0, ev.relative.x * 0.005)
		else:
			spostamento += ev.position - _ultimo_mouse
			_applica()
		_ultimo_mouse = ev.position
