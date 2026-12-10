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
