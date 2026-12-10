class_name BattleSettings
extends RefCounted
## Escolhas da próxima batalha feitas no menu: dificuldade e baralho do adversário.

static var difficulty: String = "normal"


static func enemy_deck() -> Array[String]:
	var pool: Array[String] = []
	for id in CardDB.all_ids():
		pool.append(str(id))
	pool.shuffle()
	var deck: Array[String] = []
	var size := int(Balance.section("deck").get("size", 8))
	for i in range(mini(size, pool.size())):
		deck.append(pool[i])
	return deck
