class_name SaveSystem
extends RefCounted
## Salvamento local em user:// (JSON). Campos novos recebem valores padrão ao carregar.

const PATH := "user://save.json"
const VERSION := 1
const STARTER_DECK_SIZE := 8


static func default_state() -> Dictionary:
	var ids := CardDB.all_ids()
	var cards := {}
	var deck: Array[String] = []
	for i in range(ids.size()):
		var id := ids[i]
		var starter := i < STARTER_DECK_SIZE
		cards[id] = {"unlocked": starter, "level": 1, "copies": 1 if starter else 0}
		if starter:
			deck.append(id)
	return {
		"version": VERSION,
		"player_level": 1,
		"trophies": 0,
		"arena": 1,
		"gold": 0,
		"special_currency": 0,
		"cards": cards,
		"deck": deck,
		"chest_slots": 4,
		"chests": [],
		"rewards_claimed": [],
	}


static func load_state() -> Dictionary:
	var base := default_state()
	if not FileAccess.file_exists(PATH):
		return base
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Save corrompido; usando progresso inicial")
		return base
	for key in base.keys():
		if parsed.has(key):
			base[key] = parsed[key]
	var cards: Dictionary = base["cards"]
	for id in CardDB.all_ids():
		if not cards.has(id):
			cards[id] = {"unlocked": false, "level": 1, "copies": 0}
	return base


static func save_state(state: Dictionary) -> int:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(state, "\t"))
	f.close()
	return OK


static func delete_save() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists("save.json"):
		dir.remove("save.json")
