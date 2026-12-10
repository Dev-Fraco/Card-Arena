class_name BattleSim
extends RefCounted
## Partida em lógica pura: torres, unidades, combate, elixir e fim de partida.
## Sem nós de cena, então roda igual na janela e nos testes headless.
## Lado 0 = jogador (Z positivo), lado 1 = adversário (Z negativo).

const PLAYER := 0
const ENEMY := 1
const ONGOING := -2
const DRAW := -1

var entities: Array[Entity] = []
var clock: BattleClock
var elixir: Array[ElixirMeter] = []
var decks: Array[Deck] = []
var towers_lost: Array[int] = [0, 0]
var winner: int = ONGOING
var end_reason: String = ""
## Eventos desde o último drain: a cena usa para efeitos e sons, nunca para regras.
var events: Array[Dictionary] = []
var _next_id: int = 1


func _init(player_cards: Array[String], enemy_cards: Array[String]) -> void:
	clock = BattleClock.new()
	var hand_size := int(Balance.section("deck").get("hand", 4))
	decks.append(Deck.new(player_cards, hand_size))
	decks.append(Deck.new(enemy_cards, hand_size))
	elixir.append(ElixirMeter.new())
	elixir.append(ElixirMeter.new())
	_place_towers()


func play_card(side: int, card_id: String, pos: Vector3) -> bool:
	if winner != ONGOING:
		return false
	var deck: Deck = decks[side]
	if not deck.can_play(card_id):
		return false
	var card: Dictionary = CardDB.get_card(card_id)
	if card.is_empty():
		return false
	var cost := int(card.get("elixir", 0))
	if not elixir[side].can_pay(cost):
		return false
	var is_spell := str(card.get("type", "")) == "spell"
	if not _valid_drop(side, pos, is_spell):
		return false
	elixir[side].pay(cost)
	deck.play(card_id)
	events.append({"type": "deploy", "pos": pos, "side": side})
	if is_spell:
		_cast_spell(side, card, pos)
	else:
		_spawn_troop(side, card, pos)
	return true


func drain_events() -> Array[Dictionary]:
	var out := events.duplicate()
	events.clear()
	return out


func step(delta: float) -> void:
	if winner != ONGOING or delta <= 0.0:
		return
	clock.update(delta)
	for side in [PLAYER, ENEMY]:
		elixir[side].update(delta, clock.elapsed)
	for e in entities.duplicate():
		if not e.alive:
			continue
		if e.is_tower:
			_update_tower(e, delta)
		else:
			_update_unit(e, delta)
	_remove_dead()
	_check_end()


func tower_of(side: int, king: bool) -> Entity:
	for e in entities:
		if e.is_tower and e.side == side and e.is_king == king:
			return e
	return null


func tower_hp(side: int) -> float:
	var total := 0.0
	for e in entities:
		if e.is_tower and e.side == side and e.alive:
			total += e.hp
	return total


func _place_towers() -> void:
	var towers := Balance.section("towers")
	var px := float(towers.get("princess_x", 4.2))
	var pz := float(towers.get("princess_z", 7.0))
	var kz := float(towers.get("king_z", 9.0))
	for side in [PLAYER, ENEMY]:
		var dir := 1.0 if side == PLAYER else -1.0
		_add_tower(side, false, Vector3(-px, 0.0, dir * pz))
		_add_tower(side, false, Vector3(px, 0.0, dir * pz))
		_add_tower(side, true, Vector3(0.0, 0.0, dir * kz))


func _add_tower(side: int, king: bool, pos: Vector3) -> void:
	var conf: Dictionary = Balance.section("towers").get("king" if king else "princess", {})
	var e := Entity.new()
	e.id = _next_id
	_next_id += 1
	e.side = side
	e.is_tower = true
	e.is_king = king
	e.active = not king
	e.max_hp = float(conf.get("hp", 1000))
	e.hp = e.max_hp
	e.damage = float(conf.get("damage", 100))
	e.cooldown_max = float(conf.get("cooldown", 1.0))
	e.range_value = float(conf.get("range", 7.0))
	e.radius = 1.0
	e.pos = pos
	entities.append(e)


func _valid_drop(side: int, pos: Vector3, is_spell: bool) -> bool:
	if not ArenaLayout.is_inside(pos):
		return false
	if is_spell:
		return true
	return ArenaLayout.side_of(pos) == side


func _spawn_troop(side: int, card: Dictionary, pos: Vector3) -> void:
	var t: Dictionary = card.get("troop", {})
	var count := maxi(1, int(t.get("count", 1)))
	for i in range(count):
		var e := Entity.new()
		_configure_unit(e, side, str(card.get("id", "")), t)
		e.id = _next_id
		_next_id += 1
		var offset := Vector3((float(i) - float(count - 1) * 0.5) * 0.6, 0.0, 0.0)
		e.pos = _clamp_arena(pos + offset)
		entities.append(e)


func _configure_unit(e: Entity, side: int, card_id: String, t: Dictionary) -> void:
	e.side = side
	e.card_id = card_id
	e.max_hp = float(t.get("hp", 100))
	e.hp = e.max_hp
	e.damage = float(t.get("damage", 0))
	e.speed = float(t.get("speed", 1.0)) * float(Balance.section("battle").get("unit_speed_scale", 1.5))
	e.cooldown_max = float(t.get("attack_cooldown", 1.0))
	e.range_value = float(t.get("range", 1.0))
	e.attack = str(t.get("attack", "melee"))
	e.target_mode = str(t.get("target", "any"))
	e.flying = bool(t.get("flying", false))
	e.radius = float(t.get("radius", 0.4))
	e.area = float(t.get("area", 0.0))
	e.heal_amount = float(t.get("heal", 0.0))


func _cast_spell(side: int, card: Dictionary, pos: Vector3) -> void:
	var s: Dictionary = card.get("spell", {})
	var dmg := float(s.get("damage", 0))
	var rad := float(s.get("radius", 2.0))
	events.append({"type": "spell", "pos": pos, "radius": rad})
	for e in entities:
		if e.alive and e.side != side and e.pos.distance_to(pos) <= rad + e.radius:
			e.take_damage(dmg)


func _update_tower(e: Entity, delta: float) -> void:
	e.cooldown = maxf(0.0, e.cooldown - delta)
	if not e.active or e.cooldown > 0.0:
		return
	var best: Entity = null
	var best_d := INF
	for other in entities:
		if not other.alive or other.is_tower or other.side == e.side:
			continue
		var d: float = e.pos.distance_to(other.pos) - other.radius
		if d <= e.range_value and d < best_d:
			best = other
			best_d = d
	if best != null:
		events.append({"type": "shot", "from": e.pos, "to": best.pos, "target": best})
		best.take_damage(e.damage)
		e.cooldown = e.cooldown_max


func _update_unit(e: Entity, delta: float) -> void:
	e.cooldown = maxf(0.0, e.cooldown - delta)
	e.retarget_timer -= delta
	if e.target == null or not e.target.alive or e.retarget_timer <= 0.0:
		e.target = _find_target(e)
		e.retarget_timer = float(Balance.section("battle").get("retarget", 0.4))
	var goal := _lane_goal(e)
	if e.target != null:
		goal = e.target.pos
		if e.pos.distance_to(e.target.pos) - e.target.radius <= e.range_value:
			if e.cooldown <= 0.0:
				_attack(e, e.target)
				e.cooldown = e.cooldown_max
			return
	var path := goal if e.flying else ArenaLayout.waypoint_towards(e.pos, goal)
	_move_toward(e, path, delta)


func _find_target(e: Entity) -> Entity:
	var sight := float(Balance.section("battle").get("sight", 6.0))
	var best: Entity = null
	var best_d := INF
	for other in entities:
		if not other.alive or other == e:
			continue
		var friendly := other.side == e.side
		if e.attack == "support":
			if not friendly or other.is_tower or other.hp >= other.max_hp:
				continue
		elif friendly or not _can_hit(e, other):
			continue
		var d: float = e.pos.distance_to(other.pos)
		if d <= sight and d < best_d:
			best = other
			best_d = d
	return best


func _can_hit(a: Entity, b: Entity) -> bool:
	if a.target_mode == "buildings" and not b.is_tower:
		return false
	if b.flying and not a.flying and a.attack == "melee":
		return false
	return true


func _attack(e: Entity, target: Entity) -> void:
	if e.attack == "support":
		target.heal_by(e.heal_amount)
		return
	if e.attack == "area":
		for other in entities:
			if other.alive and other.side != e.side and other.pos.distance_to(target.pos) <= e.area + other.radius:
				other.take_damage(e.damage)
		events.append({"type": "blast", "pos": target.pos, "radius": e.area})
		return
	events.append({"type": "shot", "from": e.pos, "to": target.pos, "target": target})
	target.take_damage(e.damage)


func _lane_goal(e: Entity) -> Vector3:
	var best: Entity = null
	var best_d := INF
	for other in entities:
		if other.is_tower and other.alive and other.side != e.side and not other.is_king:
			var d: float = e.pos.distance_to(other.pos)
			if d < best_d:
				best = other
				best_d = d
	if best == null:
		best = tower_of(1 - e.side, true)
	if best == null or not best.alive:
		return e.pos
	return best.pos


func _move_toward(e: Entity, goal: Vector3, delta: float) -> void:
	var to := goal - e.pos
	to.y = 0.0
	var dist := to.length()
	if dist < 0.001:
		return
	var step_len := e.speed * delta
	if dist <= step_len:
		e.pos = Vector3(goal.x, 0.0, goal.z)
	else:
		e.pos += to / dist * step_len
	e.pos = _clamp_arena(e.pos)


func _clamp_arena(p: Vector3) -> Vector3:
	var hw := ArenaLayout.half_width() - 0.3
	var hd := ArenaLayout.half_depth() - 0.3
	return Vector3(clampf(p.x, -hw, hw), 0.0, clampf(p.z, -hd, hd))


func _remove_dead() -> void:
	var kept: Array[Entity] = []
	for e in entities:
		if e.alive:
			kept.append(e)
		elif e.is_tower:
			if not e.counted:
				e.counted = true
				towers_lost[e.side] += 1
				events.append({"type": "tower_down", "pos": e.pos, "king": e.is_king})
				if not e.is_king:
					var king := tower_of(e.side, true)
					if king != null and king.alive:
						king.active = true
			kept.append(e)
		else:
			events.append({"type": "death", "pos": e.pos})
	entities = kept


func _check_end() -> void:
	for side in [PLAYER, ENEMY]:
		var king := tower_of(side, true)
		if king != null and not king.alive:
			_finish(1 - side, "rei destruído")
			return
	if clock.phase != BattleClock.Phase.ENDED:
		return
	if towers_lost[ENEMY] != towers_lost[PLAYER]:
		_finish(PLAYER if towers_lost[ENEMY] > towers_lost[PLAYER] else ENEMY, "mais torres destruídas")
		return
	var hp_player := tower_hp(PLAYER)
	var hp_enemy := tower_hp(ENEMY)
	if absf(hp_player - hp_enemy) < 0.5:
		_finish(DRAW, "empate")
	else:
		_finish(PLAYER if hp_player > hp_enemy else ENEMY, "mais vida nas torres")


func _finish(w: int, reason: String) -> void:
	winner = w
	end_reason = reason
