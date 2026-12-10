class_name EnemyAI
extends RefCounted
## Controla um lado da partida: decide quando e qual carta jogar, conforme a dificuldade.
## Fácil espera mais e erra às vezes; difícil escolhe a carta mais cara que consegue pagar.

var difficulty: String = "normal"
var side: int = BattleSim.ENEMY
var think_time: float = 2.5
var min_elixir: float = 5.0
var skill: float = 0.7
var _timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init(level: String = "normal", seed_value: int = 1, controlled_side: int = BattleSim.ENEMY) -> void:
	difficulty = level
	side = controlled_side
	var conf: Dictionary = Balance.section("ai").get(level, {})
	think_time = float(conf.get("think", 2.5))
	min_elixir = float(conf.get("min_elixir", 5))
	skill = float(conf.get("skill", 0.7))
	_rng.seed = seed_value
	_timer = think_time


func update(sim: BattleSim, delta: float) -> void:
	if sim.winner != BattleSim.ONGOING:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = think_time
	var meter: ElixirMeter = sim.elixir[side]
	if meter.amount < min_elixir:
		return
	var deck: Deck = sim.decks[side]
	var options: Array[String] = []
	for id in deck.hand:
		var cid := str(id)
		if meter.can_pay(int(CardDB.get_card(cid).get("elixir", 99))):
			options.append(cid)
	if options.is_empty() or _rng.randf() > skill:
		return
	var pick := _choose(options)
	var card: Dictionary = CardDB.get_card(pick)
	var point := _spell_point(sim) if str(card.get("type", "")) == "spell" else _troop_point()
	sim.play_card(side, pick, point)


func _choose(options: Array[String]) -> String:
	if difficulty == "hard":
		var best: String = options[0]
		for id in options:
			if int(CardDB.get_card(id).get("elixir", 0)) > int(CardDB.get_card(best).get("elixir", 0)):
				best = id
		return best
	return options[_rng.randi_range(0, options.size() - 1)]


func _troop_point() -> Vector3:
	var z := 7.5 if side == BattleSim.PLAYER else -7.5
	return Vector3(_rng.randf_range(-3.5, 3.5), 0.0, z)


func _spell_point(sim: BattleSim) -> Vector3:
	var foe := 1 - side
	for e in sim.entities:
		if e.alive and e.side == foe and not e.is_tower:
			return e.pos
	var tower := sim.tower_of(foe, false)
	return tower.pos if tower != null else Vector3.ZERO
