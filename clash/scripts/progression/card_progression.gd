class_name CardProgression
extends RefCounted
## Evolução das cartas: atributos que crescem por nível e custo em cópias e ouro para subir.

static func max_level() -> int:
	return int(Balance.section("cards").get("max_level", 16))


# Atributos reais usados na batalha no nível pedido (o crescimento vem de cada carta).
static func stats_at(card_id: String, level: int) -> Dictionary:
	var card := CardDB.get_card(card_id)
	if card.is_empty():
		return {}
	var base: Dictionary = card.get("troop", card.get("spell", {}))
	var lvl := clampi(level, 1, max_level())
	var steps := float(lvl - 1)
	var hp := float(base.get("hp", 0.0)) * (1.0 + float(card.get("hp_growth", 0.0)) * steps)
	var dmg := float(base.get("damage", 0.0)) * (1.0 + float(card.get("damage_growth", 0.0)) * steps)
	return {"level": lvl, "hp": hp, "damage": dmg}


# Custo para subir do nível dado ao seguinte.
static func upgrade_cost(level: int) -> Dictionary:
	var s := Balance.section("cards")
	var steps := maxi(0, level - 1)
	var copies := int(s.get("copies_base", 2)) + steps * int(s.get("copies_step", 2))
	var gold := int(round(float(s.get("gold_base", 20)) * pow(float(s.get("gold_growth", 1.35)), steps)))
	return {"copies": copies, "gold": gold}


static func can_upgrade(state: Dictionary, card_id: String) -> bool:
	var cards: Dictionary = state.get("cards", {})
	var entry: Dictionary = cards.get(card_id, {})
	if not entry.get("unlocked", false):
		return false
	var lvl := int(entry.get("level", 1))
	if lvl >= max_level():
		return false
	var cost := upgrade_cost(lvl)
	return int(entry.get("copies", 0)) >= int(cost["copies"]) and int(state.get("gold", 0)) >= int(cost["gold"])


static func upgrade(state: Dictionary, card_id: String) -> bool:
	if not can_upgrade(state, card_id):
		return false
	var entry: Dictionary = state["cards"][card_id]
	var lvl := int(entry["level"])
	var cost := upgrade_cost(lvl)
	entry["copies"] = int(entry["copies"]) - int(cost["copies"])
	entry["level"] = lvl + 1
	state["gold"] = int(state["gold"]) - int(cost["gold"])
	return true


# Entrega cópias de uma carta. A primeira cópia desbloqueia a carta.
static func grant_copies(state: Dictionary, card_id: String, amount: int) -> void:
	var cards: Dictionary = state["cards"]
	if not cards.has(card_id):
		cards[card_id] = {"unlocked": false, "level": 1, "copies": 0}
	var entry: Dictionary = cards[card_id]
	entry["copies"] = int(entry["copies"]) + amount
	if int(entry["copies"]) > 0:
		entry["unlocked"] = true
