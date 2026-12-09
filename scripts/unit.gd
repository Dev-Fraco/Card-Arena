extends Node3D
## Personagem em campo (também usado para as torres).
## Poderes são automáticos e a raridade sobe conforme o desempenho na partida.

# Raridade por dano por segundo (DPS) desde o primeiro ataque.
const TIER_DPS := [0.0, 10.0, 16.0, 24.0]
const TIER_MULT := [1.0, 1.15, 1.3, 1.5]
const TIER_COLORS := [Color(1, 1, 1), Color(0.4, 0.8, 1.0), Color(0.8, 0.5, 1.0), Color(1.0, 0.85, 0.3)]

var id := ""
var team := 0
var hp := 100.0
var max_hp := 100.0
var base_dmg := 0.0
var damage := 0.0
var attack_cd := 1.0
var attack_range := 1.0
var speed := 0.0
var aggro := 0.0
var radius := 0.5
var flying := false
var anti_air := false
var is_tower := false
var is_king := false
var power := ""
var alive := true
var game = null

var cooldown := 0.0
var power_cd := 0.0
var shield_t := 0.0
var invis_t := 0.0
var disabled_t := 0.0
var furia_t := 0.0
var marked_t := 0.0
var revived := false
var total_damage := 0.0
var fight_time := 0.0
var fighting := false
var tier := 0

var label: Label3D
var body: MeshInstance3D


func setup(unit_id: String, def: Dictionary, t: int, pos: Vector3, g) -> void:
	id = unit_id
	team = t
	game = g
	hp = float(def["hp"])
	max_hp = hp
	base_dmg = float(def.get("dmg", 0))
	damage = base_dmg
	attack_cd = float(def.get("cd", 1.0))
	attack_range = float(def.get("range", 1.0))
	speed = float(def.get("speed", 0.0))
	aggro = float(def.get("aggro", 0.0))
	radius = float(def.get("radius", 0.5))
	flying = def.get("flying", false)
	anti_air = def.get("anti_air", false)
	is_tower = def["kind"] == "tower"
	is_king = def.get("king", false)
	power = def.get("power", "")
	position = Vector3(pos.x, 0.0, pos.z)

	var color: Color = def["color"]
	# Inimigos ganham um tom avermelhado para diferenciar os lados.
	if team == 1:
		color = color.lerp(Color(1.0, 0.3, 0.3), 0.45)
	var lift := 1.2 if flying else 0.0
	_build_visual(def.get("shape", "capsule"), color, lift)


func _build_visual(shape: String, color: Color, lift: float) -> void:
	var mesh: Mesh
	var y := 0.5
	match shape:
		"box":
			var b := BoxMesh.new()
			b.size = Vector3(1.1, 1.2, 1.1)
			mesh = b
			y = 0.6
		"sphere":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			mesh = s
			y = 0.5
		"tower":
			var tb := BoxMesh.new()
			tb.size = Vector3(1.4, 2.2, 1.4)
			mesh = tb
			y = 1.1
		"king":
			var kb := BoxMesh.new()
			kb.size = Vector3(2.2, 2.4, 2.2)
			mesh = kb
			y = 1.2
		_:
			var c := CapsuleMesh.new()
			c.radius = 0.4
			c.height = 1.0
			mesh = c
			y = 0.5

	var top := y * 2.0 + 0.9 + lift
	y += lift

	body = MeshInstance3D.new()
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	body.material_override = mat
	body.position = Vector3(0.0, y, 0.0)
	add_child(body)

	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.pixel_size = 0.01
	label.outline_size = 8
	label.position = Vector3(0.0, top, 0.0)
	label.modulate = TIER_COLORS[0]
	add_child(label)
	_refresh_label()


func _refresh_label() -> void:
	label.text = str(maxi(0, int(hp)))


func heal(amount: float) -> void:
	if not alive:
		return
	hp = min(max_hp, hp + amount)
	_refresh_label()


func take_damage(amount: float) -> void:
	if not alive:
		return
	var amt := amount
	if shield_t > 0.0:
		amt *= 0.5
	if marked_t > 0.0:
		amt *= 1.2
	hp -= amt

	# Renascer (Fênix): volta uma vez com pouca vida.
	if hp <= 0.0 and power == "renascer" and not revived:
		revived = true
		hp = max_hp * 0.25

	# Poderes reativos, disparados ao receber dano.
	if hp > 0.0 and power_cd <= 0.0:
		if power == "escudo" and shield_t <= 0.0:
			shield_t = 3.0 + tier * 0.5
			power_cd = 10.0
		elif power == "invisivel" and hp < max_hp * 0.35 and invis_t <= 0.0:
			invis_t = 2.5 + tier * 0.5
			power_cd = 12.0

	_refresh_label()
	if hp <= 0.0:
		alive = false
		visible = false


func _process(delta: float) -> void:
	if not alive or game == null or not game.started or game.game_over:
		return

	cooldown -= delta
	power_cd -= delta
	shield_t -= delta
	invis_t -= delta
	furia_t -= delta
	marked_t -= delta
	disabled_t -= delta
	if disabled_t > 0.0:
		return

	if fighting:
		fight_time += delta
	_update_tier()

	var target = _find_target()
	_auto_powers(target)
	if target == null:
		return

	var to: Vector3 = target.position - position
	to.y = 0.0
	var dist := to.length()

	if dist - target.radius <= attack_range:
		if cooldown <= 0.0 and damage > 0.0:
			_attack(target)
	elif speed > 0.0:
		var spd := speed * (1.6 if furia_t > 0.0 else 1.0)
		position += to.normalized() * spd * delta
		_clamp_to_arena()


func _clamp_to_arena() -> void:
	position.x = clamp(position.x, -6.8, 6.8)
	position.z = clamp(position.z, -10.8, 10.8)


func _attack(target) -> void:
	cooldown = attack_cd * (0.6 if furia_t > 0.0 else 1.0)
	fighting = true
	var out := damage
	target.take_damage(out)
	total_damage += out
	# Fúria (Valk): ao eliminar um inimigo, ganha velocidade e ataca mais rápido.
	if not target.alive and power == "furia":
		furia_t = 3.0 + tier * 0.5


# Raridade sobe com o DPS (dano total dividido pelo tempo de combate).
func _update_tier() -> void:
	if not fighting or is_tower:
		return
	var dps := total_damage / maxf(3.0, fight_time)
	var new_tier := 0
	for i in range(1, TIER_DPS.size()):
		if dps >= TIER_DPS[i]:
			new_tier = i
	if new_tier > tier:
		tier = new_tier
		damage = base_dmg * TIER_MULT[tier]
		label.modulate = TIER_COLORS[tier]


# Poderes ativos de forma automática, conforme a situação.
func _auto_powers(target) -> void:
	match power:
		"pulso":
			if power_cd <= 0.0:
				var hit := false
				for c in game.combatants:
					if c.alive and c.team != team and _flat_dist(c) <= 3.5:
						c.disabled_t = 3.0
						hit = true
				if hit:
					power_cd = 8.0
		"cura":
			if power_cd <= 0.0 and hp < max_hp * 0.5:
				heal(max_hp * 0.35)
				for c in game.combatants:
					if c != self and c.alive and c.team == team and not c.is_tower and _flat_dist(c) <= 2.5:
						c.heal(c.max_hp * 0.15)
				power_cd = 8.0
		"rastreador":
			if power_cd <= 0.0:
				var seen := false
				for c in game.combatants:
					if c.alive and c.team != team and not c.is_tower and _flat_dist(c) <= 6.0:
						c.marked_t = 3.0
						seen = true
				if seen:
					power_cd = 8.0
		"disparada":
			if power_cd <= 0.0 and target != null and not target.is_tower:
				var to := Vector3(target.position.x - position.x, 0.0, target.position.z - position.z)
				var dist := to.length()
				var step := minf(2.5, dist - target.radius - attack_range)
				if step > 0.5:
					position += to.normalized() * step
					_clamp_to_arena()
					power_cd = 6.0
		_:
			pass


func _find_target():
	var best = null
	var best_d := INF

	# 1) Prioriza personagens inimigos dentro do alcance de percepção.
	for c in game.combatants:
		if c == self or not c.alive or c.team == team or c.is_tower:
			continue
		if c.invis_t > 0.0:
			continue
		if c.flying and not _can_hit_air():
			continue
		var d := _flat_dist(c)
		if d <= aggro and d < best_d:
			best = c
			best_d = d
	if best != null:
		return best

	# 2) Torres não se movem: só atacam o que está perto.
	if speed <= 0.0:
		return null

	# 3) Personagens sem inimigos por perto avançam para a torre inimiga mais próxima.
	for c in game.combatants:
		if not c.alive or c.team == team or not c.is_tower:
			continue
		var d2 := _flat_dist(c)
		if d2 < best_d:
			best = c
			best_d = d2
	return best


func _can_hit_air() -> bool:
	return anti_air or is_tower or flying


func _flat_dist(c) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(c.position.x, c.position.z))
