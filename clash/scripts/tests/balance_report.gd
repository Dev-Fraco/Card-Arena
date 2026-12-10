extends SceneTree
## Relatório de equilíbrio: roda partidas IA contra IA sem janela e imprime vitórias e duração.
## Rodar: godot --headless --path clash -s res://scripts/tests/balance_report.gd

const GAMES := 60


func _init() -> void:
	var matchups := [["hard", "easy"], ["normal", "normal"], ["hard", "normal"], ["easy", "normal"]]
	for m in matchups:
		_run(str(m[0]), str(m[1]))
	quit(0)


func _run(level_a: String, level_b: String) -> void:
	var wins := [0, 0, 0]  # jogador, adversário, empate
	var total_seconds := 0.0
	var reasons := {}
	for g in range(GAMES):
		var sim := BattleSim.new(_deck(g), _deck(g + 5))
		var ai_a := EnemyAI.new(level_a, 100 + g, BattleSim.PLAYER)
		var ai_b := EnemyAI.new(level_b, 900 + g, BattleSim.ENEMY)
		while sim.winner == BattleSim.ONGOING:
			ai_a.update(sim, 1.0 / 30.0)
			ai_b.update(sim, 1.0 / 30.0)
			sim.step(1.0 / 30.0)
		total_seconds += sim.clock.elapsed
		reasons[sim.end_reason] = int(reasons.get(sim.end_reason, 0)) + 1
		if sim.winner == BattleSim.DRAW:
			wins[2] += 1
		else:
			wins[sim.winner] += 1
	print("%s (jogador) x %s (adversário): jogador %d, adversário %d, empate %d | duração média %.0f s" % [
		level_a, level_b, wins[0], wins[1], wins[2], total_seconds / GAMES])
	print("   motivos: %s" % str(reasons))


func _deck(offset: int) -> Array[String]:
	var ids := CardDB.all_ids()
	var deck: Array[String] = []
	for i in range(8):
		deck.append(str(ids[(offset * 3 + i) % ids.size()]))
	return deck
