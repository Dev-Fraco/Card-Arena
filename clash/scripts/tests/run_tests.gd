extends SceneTree
## Testes headless das regras base. Rodar: godot --headless --path clash -s res://scripts/tests/run_tests.gd
## Sai com código 1 se algum teste falhar (o CI usa isso).

var passes := 0
var failures := 0


func _init() -> void:
	_test_catalog()
	_test_elixir()
	_test_clock()
	_test_deck()
	_test_progression()
	_test_save()
	_test_arena()
	_test_battle()
	_test_ai()
	_test_rewards()
	_test_chests()
	_test_effects()
	_test_assets()
	print("Resultado: %d passaram, %d falharam" % [passes, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("  ok      %s" % label)
	else:
		failures += 1
		print("  FALHOU  %s" % label)


func _test_catalog() -> void:
	print("Catálogo de cartas")
	var ids := CardDB.all_ids()
	check(ids.size() >= 12, "há pelo menos 12 cartas (%d)" % ids.size())
	var rarities := {}
	var ok_fields := true
	for id in ids:
		var c := CardDB.get_card(id)
		rarities[c["rarity"]] = true
		for field in ["name", "rarity", "elixir", "type"]:
			if not c.has(field):
				ok_fields = false
	check(ok_fields, "toda carta tem nome, raridade, custo e tipo")
	for r in CardDB.RARITIES:
		check(rarities.has(r), "existe carta na raridade %s" % r)


func _test_elixir() -> void:
	print("Elixir")
	var e := ElixirMeter.new()
	check(is_equal_approx(e.amount, 5.0), "começa com 5 de elixir")
	check(is_equal_approx(e.multiplier_at(0.0), 1.0), "primeiro minuto é normal")
	check(is_equal_approx(e.multiplier_at(90.0), 1.0), "segundo minuto é normal")
	check(is_equal_approx(e.multiplier_at(130.0), 2.0), "terceiro minuto é dobrado")
	check(is_equal_approx(e.multiplier_at(200.0), 2.0), "quarto minuto (prorrogação) é dobrado")
	check(is_equal_approx(e.multiplier_at(260.0), 3.0), "quinto minuto (prorrogação) é triplicado")
	e.update(2.8, 0.0)
	check(is_equal_approx(e.amount, 6.0), "recupera 1 elixir em 2,8 s no ritmo normal")
	e.update(100.0, 0.0)
	check(is_equal_approx(e.amount, 10.0), "não passa do máximo de 10")
	check(e.pay(4) and is_equal_approx(e.amount, 6.0), "pagar 4 desconta na hora")
	check(not e.pay(7) and is_equal_approx(e.amount, 6.0), "não paga sem elixir suficiente")


func _test_clock() -> void:
	print("Cronômetro")
	var c := BattleClock.new()
	c.update(179.0)
	check(c.phase == BattleClock.Phase.REGULAR, "179 s ainda é tempo normal")
	c.update(2.0)
	check(c.phase == BattleClock.Phase.OVERTIME, "após 3 minutos começa a prorrogação")
	c.update(200.0)
	check(c.phase == BattleClock.Phase.ENDED, "após a prorrogação a batalha termina")


func _test_deck() -> void:
	print("Baralho")
	var ids: Array[String] = ["a", "b", "c", "d", "e", "f", "g", "h"]
	var d := Deck.new(ids, 4)
	check(d.hand == ["a", "b", "c", "d"], "mão começa com quatro cartas")
	check(d.next_card() == "e", "próxima carta é a primeira da fila")
	check(d.play("a") and d.hand == ["e", "b", "c", "d"], "usar 'a' põe 'e' no lugar dela")
	check(d.next_card() == "f", "depois da rotação, a próxima é 'f'")
	check(d.play("c") and d.hand == ["e", "b", "f", "d"], "rotação continua correta")
	check(not d.can_play("g"), "carta fora da mão não pode ser usada")
	check(not d.play("g"), "tentar usar carta fora da mão falha")
	var real: Array[String] = []
	var catalog := CardDB.all_ids()
	for i in range(8):
		real.append(catalog[i])
	var owned: Array[String] = real.duplicate()
	check(Deck.validate(real, owned, 8) == "", "baralho válido passa na validação")
	var short: Array[String] = [real[0], real[1]]
	check(Deck.validate(short, owned, 8) != "", "baralho com menos cartas é recusado")
	var dup: Array[String] = [real[0], real[0], real[2], real[3], real[4], real[5], real[6], real[7]]
	check(Deck.validate(dup, owned, 8) != "", "carta repetida é recusada")
	var missing: Array[String] = [real[0], real[1], real[2], real[3], real[4], real[5], real[6], "rainha_ferro"]
	check(Deck.validate(missing, owned, 8) != "", "carta não desbloqueada é recusada")


func _test_progression() -> void:
	print("Evolução das cartas")
	var base := CardProgression.stats_at("duelista", 1)
	var up := CardProgression.stats_at("duelista", 16)
	check(is_equal_approx(base["hp"], 600.0), "nível 1 usa a vida base")
	check(up["hp"] > base["hp"] * 2.0, "nível 16 tem bem mais vida")
	check(up["damage"] > base["damage"], "nível 16 tem mais dano")
	check(CardProgression.stats_at("duelista", 99)["level"] == 16, "nível é limitado a 16")
	var c1 := CardProgression.upgrade_cost(1)
	var c2 := CardProgression.upgrade_cost(2)
	check(int(c2["copies"]) > int(c1["copies"]) and int(c2["gold"]) > int(c1["gold"]), "custo sobe com o nível")
	var state := SaveSystem.default_state()
	state["gold"] = 0
	check(not CardProgression.upgrade(state, "duelista"), "não evolui sem ouro")
	state["gold"] = 1000
	state["cards"]["duelista"]["copies"] = 0
	check(not CardProgression.upgrade(state, "duelista"), "não evolui sem cópias")
	state["cards"]["duelista"]["copies"] = 10
	check(CardProgression.upgrade(state, "duelista"), "evolui com cópias e ouro")
	check(int(state["cards"]["duelista"]["level"]) == 2, "nível sobe de fato")
	check(int(state["gold"]) < 1000, "ouro é descontado")
	CardProgression.grant_copies(state, "lanceiro", 3)
	check(bool(state["cards"]["lanceiro"]["unlocked"]), "cópias desbloqueiam carta nova")


func _test_save() -> void:
	print("Salvamento")
	SaveSystem.delete_save()
	var s := SaveSystem.load_state()
	check(s["deck"].size() == 8, "progresso inicial tem baralho de 8 cartas")
	s["gold"] = 1234
	s["trophies"] = 77
	check(SaveSystem.save_state(s) == OK, "salva em user://")
	var loaded := SaveSystem.load_state()
	check(int(loaded["gold"]) == 1234 and int(loaded["trophies"]) == 77, "carregar devolve o que foi salvo")
	SaveSystem.delete_save()
	check(int(SaveSystem.load_state()["gold"]) == 0, "apagar o save volta ao progresso inicial")


func _test_arena() -> void:
	print("Arena")
	check(ArenaLayout.side_of(Vector3(0, 0, 8)) == ArenaLayout.Side.PLAYER, "ponto em Z positivo é do jogador")
	check(ArenaLayout.side_of(Vector3(0, 0, -8)) == ArenaLayout.Side.ENEMY, "ponto em Z negativo é do adversário")
	check(ArenaLayout.side_of(Vector3(0, 0, 0)) == ArenaLayout.Side.RIVER, "centro do rio é área de rio")
	check(ArenaLayout.is_on_bridge(Vector3(3.0, 0, 0)), "ponte direita fica sobre o rio")
	check(ArenaLayout.is_on_bridge(Vector3(-3.0, 0, 0.5)), "ponte esquerda fica sobre o rio")
	check(not ArenaLayout.is_on_bridge(Vector3(0, 0, 0)), "meio do rio não é ponte")
	check(ArenaLayout.is_inside(Vector3(5.9, 0, 9.9)), "canto válido está dentro da arena")
	check(not ArenaLayout.is_inside(Vector3(7.0, 0, 0)), "fora da largura não está dentro")
	var wp := ArenaLayout.waypoint_towards(Vector3(-4, 0, 8), Vector3(-4, 0, -8))
	check(absf(wp.x) == ArenaLayout.bridge_x() and wp.z == 0.0, "atravessar o rio passa por uma ponte")
	check(ArenaLayout.waypoint_towards(Vector3(0, 0, 8), Vector3(2, 0, 6)) == Vector3(2, 0, 6), "dentro do mesmo lado segue direto")


func _sample_deck(offset: int) -> Array[String]:
	var ids := CardDB.all_ids()
	var deck: Array[String] = []
	for i in range(8):
		deck.append(str(ids[(offset + i) % ids.size()]))
	return deck


func _count_units(sim: BattleSim, side: int) -> int:
	var n := 0
	for e in sim.entities:
		if e.alive and not e.is_tower and e.side == side:
			n += 1
	return n


func _test_battle() -> void:
	print("Partida")
	var first: Array[String] = ["explosao_brasas", "duelista", "batedores", "atiradora", "colosso", "mago_brasas", "dracinho", "engenheira"]
	var sim := BattleSim.new(first, _sample_deck(4))
	check(not sim.tower_of(BattleSim.PLAYER, true).active, "rei começa inativo")
	check(sim.tower_of(BattleSim.PLAYER, false).active, "princesa começa ativa")
	var target := sim.tower_of(BattleSim.ENEMY, false)
	var before := target.hp
	check(sim.play_card(BattleSim.PLAYER, "explosao_brasas", target.pos), "explosão é jogada sobre a torre inimiga")
	check(is_equal_approx(target.hp, before - 300.0), "explosão tira 300 de vida da torre")
	check(sim.elixir[BattleSim.PLAYER].amount < 5.0, "jogar carta gasta elixir")
	var sim2 := BattleSim.new(first, _sample_deck(4))
	check(sim2.play_card(BattleSim.PLAYER, "batedores", Vector3(-3.0, 0.0, 8.0)), "batedores são jogados no lado do jogador")
	check(_count_units(sim2, BattleSim.PLAYER) == 4, "batedores geram quatro unidades")
	check(not sim2.play_card(BattleSim.PLAYER, "duelista", Vector3(0.0, 0.0, -8.0)), "tropa não pode ser jogada no lado do adversário")
	check(not sim2.play_card(BattleSim.PLAYER, "colosso", Vector3(0.0, 0.0, 8.0)), "sem elixir suficiente, carta não é jogada")
	var full := BattleSim.new(_sample_deck(0), _sample_deck(4))
	var ai_a := EnemyAI.new("hard", 7, BattleSim.PLAYER)
	var ai_b := EnemyAI.new("easy", 9, BattleSim.ENEMY)
	var frames := 0
	while full.winner == BattleSim.ONGOING and frames < 30 * 400:
		ai_a.update(full, 1.0 / 30.0)
		ai_b.update(full, 1.0 / 30.0)
		full.step(1.0 / 30.0)
		frames += 1
	check(full.winner != BattleSim.ONGOING, "partida simulada termina (%d quadros, %s)" % [frames, full.end_reason])
	check(full.clock.elapsed <= 300.0 + 0.5, "partida não passa de 5 minutos")


func _test_ai() -> void:
	print("Adversário")
	var sim := BattleSim.new(_sample_deck(0), _sample_deck(4))
	var ai := EnemyAI.new("hard", 3, BattleSim.ENEMY)
	var before: Array[String] = []
	for id in sim.decks[BattleSim.ENEMY].hand:
		before.append(str(id))
	for i in range(30 * 30):
		ai.update(sim, 1.0 / 30.0)
		sim.step(1.0 / 30.0)
	check(sim.decks[BattleSim.ENEMY].hand != before or sim.winner != BattleSim.ONGOING, "adversário difícil joga cartas nos primeiros 30 s")


func _test_rewards() -> void:
	print("Recompensas e arenas")
	var st := SaveSystem.default_state()
	st["trophies"] = 10
	st["gold"] = 0
	BattleRewards.apply(st, BattleRewards.for_result(BattleSim.PLAYER, BattleSim.PLAYER))
	check(int(st["trophies"]) == 40 and int(st["gold"]) == 50, "vitória dá 30 troféus e 50 ouro")
	BattleRewards.apply(st, BattleRewards.for_result(BattleSim.ENEMY, BattleSim.PLAYER))
	check(int(st["trophies"]) == 20 and int(st["gold"]) == 60, "derrota tira 20 troféus e dá 10 ouro")
	st["trophies"] = 5
	BattleRewards.apply(st, BattleRewards.for_result(BattleSim.ENEMY, BattleSim.PLAYER))
	check(int(st["trophies"]) == 0, "troféus nunca ficam negativos")
	check(Arenas.index_for(450) == 2, "450 troféus está na terceira arena")
	check(str(Arenas.for_trophies(0).get("name", "")) == "Arena 1", "sem troféus começa na arena 1")
	check(Arenas.index_for(99999) == 9, "acima do último limite fica na última arena")


func _test_chests() -> void:
	print("Baús")
	var st := SaveSystem.default_state()
	check(Chests.add(st, "bronze", 1000.0), "primeiro baú entra no slot vazio")
	check(not Chests.is_ready(st, 0, 1100.0), "baú de bronze ainda não abre 100 s depois")
	check(is_equal_approx(Chests.seconds_left(st, 0, 1100.0), 80.0), "tempo restante do baú está certo")
	check(Chests.is_ready(st, 0, 1180.0), "baú de bronze abre 180 s depois")
	for i in range(3):
		Chests.add(st, "bronze", 1000.0)
	check(not Chests.add(st, "bronze", 1000.0), "quinto baú não cabe nos quatro slots")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var before_gold := int(st["gold"])
	var reward := Chests.open(st, 0, 1200.0, rng)
	check(not reward.is_empty(), "baú pronto gera recompensa")
	check(int(reward["gold"]) >= 20 and int(reward["gold"]) <= 60, "ouro do bronze está no intervalo")
	check(int(st["gold"]) == before_gold + int(reward["gold"]), "ouro da recompensa entra no saldo")
	check(st["chests"][0] == null, "baú aberto esvazia o slot")
	check(Chests.open(st, 0, 1200.0, rng).is_empty(), "slot vazio não abre de novo")


func _test_effects() -> void:
	print("Efeitos e sons")
	var stream := Sfx.tone_stream(440.0, 660.0, 0.1, 0.3)
	check(stream.data.size() == int(Sfx.RATE * 0.1) * 2, "tom gerado tem a duração pedida em 16 bits")
	check(Sfx.stream_for("deploy") == Sfx.stream_for("deploy"), "sons são reaproveitados do cache")
	var sim := BattleSim.new(_sample_deck(0), _sample_deck(4))
	var deck: Deck = sim.decks[BattleSim.PLAYER]
	var card := str(deck.hand[0])
	sim.play_card(BattleSim.PLAYER, card, Vector3(0.0, 0.0, 8.0))
	var events := sim.drain_events()
	check(events.size() == 1 and str(events[0]["type"]) == "deploy", "jogar carta gera evento de posicionamento")
	check(sim.drain_events().is_empty(), "eventos são entregues uma única vez")


func _test_assets() -> void:
	print("Recursos")
	var tower := load("res://assets/models/towers/castle/scene.gltf") as PackedScene
	check(tower != null, "modelo da torre carrega")
	check(FileAccess.file_exists("res://assets/models/towers/castle/license.txt"), "licença do modelo está junto dos arquivos")
	if tower != null:
		var inst := tower.instantiate()
		check(inst is Node3D, "modelo da torre vira um nó 3D")
		inst.free()
