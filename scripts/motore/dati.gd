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
static var _cache_uid: Dictionary = {}
static func carta(uid: String) -> Dictionary:
	if _cache_uid.has(uid):
		return _cache_uid[uid]
	carica()
	var c: Dictionary = _carte.get(uid.get_slice("#", 0), {})
	if _cache_uid.size() > 20000:
		_cache_uid.clear()
	_cache_uid[uid] = c
	return c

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

static var _cache_id: Dictionary = {}
static func per_id(nome_lista: String, id: String) -> Dictionary:
	if not _cache_id.has(nome_lista):
		var d := {}
		for t in lista(nome_lista):
			d[t["id"]] = t
		_cache_id[nome_lista] = d
	return _cache_id[nome_lista].get(id, {})

static func tabellone(lato: String = "uccello") -> Dictionary:
	carica()
	return _tessere["tabellone"].get(lato, _tessere["tabellone"]["uccello"])
