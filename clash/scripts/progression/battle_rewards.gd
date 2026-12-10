class_name BattleRewards
extends RefCounted
## Troféus e ouro de cada resultado, lidos de balance.json (seção "rewards").


static func for_result(winner: int, player_side: int) -> Dictionary:
	var key := "lose"
	if winner == BattleSim.DRAW:
		key = "draw"
	elif winner == player_side:
		key = "win"
	var conf: Dictionary = Balance.section("rewards").get(key, {})
	return {"trophies": int(conf.get("trophies", 0)), "gold": int(conf.get("gold", 0))}


static func apply(state: Dictionary, reward: Dictionary) -> void:
	state["trophies"] = maxi(0, int(state.get("trophies", 0)) + int(reward.get("trophies", 0)))
	state["gold"] = int(state.get("gold", 0)) + int(reward.get("gold", 0))
	state["arena"] = Arenas.index_for(int(state["trophies"]))
