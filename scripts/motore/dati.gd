## Dati statici del gioco caricati dai file JSON in data/.
class_name Dati
extends RefCounted

static var _carte: Dictionary = {}
static var _tessere: Dictionary = {}
static var _mazzi_iniziali: Dictionary = {}
static var _caricati := false

static func carica() -> void:
	if _caricati:
		return
	var c = JSON.parse_string(FileAccess.get_file_as_string("res://data/carte.json"))
	_carte = c["carte"]
	_mazzi_iniziali = c["mazzi_iniziali"]
	_tessere = JSON.parse_string(FileAccess.get_file_as_string("res://data/tessere.json"))
	_caricati = true

## Definizione di una carta da un identificativo d'istanza "id#n" o da un id.
static func carta(uid: String) -> Dictionary:
	carica()
	var id := uid.get_slice("#", 0)
	return _carte.get(id, {})

static func tutte_le_carte() -> Dictionary:
	carica()
	return _carte

static func mazzo_iniziale(colore: String) -> Array:
	carica()
	return _mazzi_iniziali.get(colore, [])

static func tessere() -> Dictionary:
	carica()
	return _tessere

static func lista(nome: String) -> Array:
	carica()
	return _tessere.get(nome, [])

static func per_id(nome_lista: String, id: String) -> Dictionary:
	for t in lista(nome_lista):
		if t["id"] == id:
			return t
	return {}

static func tabellone(lato: String = "uccello") -> Dictionary:
	carica()
	return _tessere["tabellone"].get(lato, _tessere["tabellone"]["uccello"])
