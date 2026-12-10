class_name Chests
extends RefCounted
## Baús: slots limitados, tempo para abrir e recompensas sorteadas. Lógica pura.
## Cada slot guarda null (vazio) ou {"type", "ready_at"} com horário em segundos Unix.


static func _conf(kind: String) -> Dictionary:
	return Balance.section("chests").get(kind, {})


static func normalize(state: Dictionary) -> void:
	var slots := int(state.get("chest_slots", 4))
	var list: Array = state.get("chests", [])
	while list.size() < slots:
		list.append(null)
	state["chests"] = list


static func add(state: Dictionary, kind: String, now: float) -> bool:
	normalize(state)
	var list: Array = state["chests"]
	for i in range(list.size()):
		if list[i] == null:
			list[i] = {"type": kind, "ready_at": now + float(_conf(kind).get("seconds", 180))}
			return true
	return false


static func seconds_left(state: Dictionary, index: int, now: float) -> float:
	normalize(state)
	var list: Array = state["chests"]
	if index < 0 or index >= list.size() or list[index] == null:
		return -1.0
	return maxf(0.0, float(list[index]["ready_at"]) - now)


static func is_ready(state: Dictionary, index: int, now: float) -> bool:
	normalize(state)
	var list: Array = state["chests"]
	if index < 0 or index >= list.size() or list[index] == null:
		return false
	return now >= float(list[index]["ready_at"])


## Abre o baú se estiver pronto: soma ouro, dá cópias de uma carta sorteada e esvazia o slot.
static func open(state: Dictionary, index: int, now: float, rng: RandomNumberGenerator) -> Dictionary:
	if not is_ready(state, index, now):
		return {}
	var list: Array = state["chests"]
	var conf := _conf(str(list[index]["type"]))
	var gold_range: Array = conf.get("gold", [0, 0])
	var copies_range: Array = conf.get("copies", [1, 1])
	var gold := rng.randi_range(int(gold_range[0]), int(gold_range[1]))
	var copies := rng.randi_range(int(copies_range[0]), int(copies_range[1]))
	var ids := CardDB.all_ids()
	var card := str(ids[rng.randi_range(0, ids.size() - 1)])
	state["gold"] = int(state.get("gold", 0)) + gold
	CardProgression.grant_copies(state, card, copies)
	list[index] = null
	return {"gold": gold, "card": card, "copies": copies}
