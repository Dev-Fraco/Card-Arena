class_name CardDB
extends RefCounted
## Catálogo de cartas, lido de res://resources/cards/cards.json.

const PATH := "res://resources/cards/cards.json"
const RARITIES := ["comum", "rara", "epica", "lendaria", "campea"]
const RARITY_NAMES := {"comum": "Comum", "rara": "Rara", "epica": "Épica", "lendaria": "Lendária", "campea": "Campeã"}

static var _by_id: Dictionary = {}
static var _order: Array[String] = []


static func _load() -> void:
	if not _by_id.is_empty():
		return
	if not FileAccess.file_exists(PATH):
		push_error("Catálogo de cartas não encontrado: %s" % PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JSON de cartas inválido")
		return
	for c in parsed.get("cards", []):
		var id := str(c["id"])
		_by_id[id] = c
		_order.append(id)


static func get_card(card_id: String) -> Dictionary:
	_load()
	return _by_id.get(card_id, {})


static func has_card(card_id: String) -> bool:
	_load()
	return _by_id.has(card_id)


static func all_ids() -> Array[String]:
	_load()
	return _order.duplicate()


static func rarity_name(rarity: String) -> String:
	return RARITY_NAMES.get(rarity, rarity)
