extends Node3D
## Personagem low poly (montado em código) ou torre.
## Animações: andar, correr, atacar, pulo do jato, voar e bater asas.

const TIER_DPS := [0.0, 10.0, 16.0, 24.0]
const TIER_MULT := [1.0, 1.15, 1.3, 1.5]
const TIER_COLORS := [Color(1, 1, 1), Color(0.4, 0.8, 1.0), Color(0.8, 0.5, 1.0), Color(1.0, 0.85, 0.3)]

const ATTACK_ANIM_TIME := 0.3
const DEATH_TIME := 0.7
const DASH_TIME := 0.4
const HOVER_HEIGHT := 1.1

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
var dying_t := 0.0

# Animação
var model: Node3D
var label: Label3D
var label_height := 2.0
var anim_t := 0.0
var attack_t := 0.0
var jump_t := 0.0
var moved := false
var legL: Node3D
var legR: Node3D
var armL: Node3D
var armR: Node3D
var wingL: Node3D
var wingR: Node3D
var flag_pivot: Node3D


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

	model = Node3D.new()
	add_child(model)

	var color: Color = def["color"]
	if team == 1:
		color = color.lerp(Color(1.0, 0.3, 0.3), 0.45)

	if is_tower:
		_build_tower(def)
	else:
		_build_character(unit_id, color)
		model.position.y = HOVER_HEIGHT if flying else 0.0

	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.pixel_size = 0.01
	label.outline_size = 8
	label.position = Vector3(0.0, label_height, 0.0)
	label.modulate = TIER_COLORS[0]
	add_child(label)
	_refresh_label()


# ---------------------------------------------------------------- Montagem

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, top_r: float, bottom_r: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	mi.mesh = cm
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p


func _build_character(look: String, color: Color) -> void:
	var skin := Color(1.0, 0.84, 0.7)
	var dark := Color(0.15, 0.15, 0.18)
	var torso_size := Vector3(0.55, 0.6, 0.36)
	var torso_y := 0.9

	# Articulações (pivôs) para as animações
	legL = _pivot(model, Vector3(-0.2, 0.6, 0.0))
	legR = _pivot(model, Vector3(0.2, 0.6, 0.0))
	armL = _pivot(model, Vector3(-0.42, 1.1, 0.0))
	armR = _pivot(model, Vector3(0.42, 1.1, 0.0))
	wingL = _pivot(model, Vector3(-0.25, 1.05, -0.15))
	wingR = _pivot(model, Vector3(0.25, 1.05, -0.15))

	_box(legL, Vector3(0.22, 0.6, 0.25), Vector3(0.0, -0.3, 0.0), dark)
	_box(legR, Vector3(0.22, 0.6, 0.25), Vector3(0.0, -0.3, 0.0), dark)
	_box(armL, Vector3(0.2, 0.6, 0.2), Vector3(0.0, -0.3, 0.0), color)
	_box(armR, Vector3(0.2, 0.6, 0.2), Vector3(0.0, -0.3, 0.0), color)

	# Tronco e cabeça
	match look:
		"brutus":
			torso_size = Vector3(0.7, 0.7, 0.45)
			torso_y = 0.95
		"ninja":
			torso_size = Vector3(0.42, 0.6, 0.3)
	_box(model, torso_size, Vector3(0.0, torso_y, 0.0), color)
	_box(model, Vector3(0.42, 0.42, 0.42), Vector3(0.0, 1.37, 0.0), skin)
	_box(model, Vector3(0.08, 0.08, 0.03), Vector3(-0.1, 1.4, 0.22), dark)
	_box(model, Vector3(0.08, 0.08, 0.03), Vector3(0.1, 1.4, 0.22), dark)

	# Detalhes de cada personagem
	match look:
		"brutus":
			_box(model, Vector3(0.5, 0.16, 0.5), Vector3(0.0, 1.66, 0.0), Color(0.7, 0.7, 0.76))
			_box(armL, Vector3(0.12, 0.7, 0.5), Vector3(-0.14, -0.25, 0.1), Color(0.8, 0.8, 0.86))
		"ninja":
			_box(model, Vector3(0.5, 0.12, 0.4), Vector3(0.0, 1.18, 0.0), Color(0.8, 0.1, 0.1))
			_box(model, Vector3(0.44, 0.08, 0.44), Vector3(0.0, 1.5, 0.0), dark)
		"volt":
			_box(model, Vector3(0.14, 0.3, 0.04), Vector3(0.0, 0.95, 0.2), Color(1.0, 1.0, 0.45))
			_box(model, Vector3(0.04, 0.3, 0.04), Vector3(0.0, 1.7, 0.0), Color(1.0, 1.0, 0.45))
		"valk":
			_box(model, Vector3(0.06, 0.3, 0.06), Vector3(-0.22, 1.6, 0.0), Color(0.95, 0.95, 0.9))
			_box(model, Vector3(0.06, 0.3, 0.06), Vector3(0.22, 1.6, 0.0), Color(0.95, 0.95, 0.9))
		"medic":
			_box(model, Vector3(0.28, 0.08, 0.03), Vector3(0.0, 0.95, 0.19), Color(0.9, 0.15, 0.15))
			_box(model, Vector3(0.08, 0.28, 0.03), Vector3(0.0, 0.95, 0.19), Color(0.9, 0.15, 0.15))
		"hunter":
			_box(model, Vector3(0.5, 0.1, 0.5), Vector3(0.0, 1.6, 0.0), Color(0.2, 0.5, 0.25))
			_box(model, Vector3(0.18, 0.4, 0.12), Vector3(0.0, 1.0, -0.26), Color(0.4, 0.25, 0.1))
		"fenix":
			_box(wingL, Vector3(0.95, 0.08, 0.5), Vector3(-0.45, 0.0, 0.0), Color(1.0, 0.55, 0.1))
			_box(wingR, Vector3(0.95, 0.08, 0.5), Vector3(0.45, 0.0, 0.0), Color(1.0, 0.55, 0.1))
			_box(model, Vector3(0.45, 0.12, 0.35), Vector3(0.0, 0.75, -0.38), Color(1.0, 0.85, 0.2))
			_cyl(model, 0.0, 0.12, 0.35, Vector3(0.0, 1.8, 0.0), Color(0.9, 0.2, 0.1))
		"jet":
			_box(wingL, Vector3(0.5, 0.07, 0.3), Vector3(-0.3, 0.0, 0.0), Color(0.6, 0.6, 0.65))
			_box(wingR, Vector3(0.5, 0.07, 0.3), Vector3(0.3, 0.0, 0.0), Color(0.6, 0.6, 0.65))
			_box(model, Vector3(0.16, 0.4, 0.16), Vector3(-0.18, 1.0, -0.26), Color(0.5, 0.5, 0.55))
			_box(model, Vector3(0.16, 0.4, 0.16), Vector3(0.18, 1.0, -0.26), Color(0.5, 0.5, 0.55))
			_box(model, Vector3(0.2, 0.12, 0.2), Vector3(-0.18, 0.7, -0.26), Color(1.0, 0.5, 0.1))
			_box(model, Vector3(0.2, 0.12, 0.2), Vector3(0.18, 0.7, -0.26), Color(1.0, 0.5, 0.1))

	label_height = 1.9 if not flying else 2.6


func _build_tower(def: Dictionary) -> void:
	var king: bool = def.get("king", false)
	var s := 1.35 if king else 1.0
	var stone := Color(0.82, 0.8, 0.74)
	var dark := Color(0.15, 0.15, 0.2)
	var roof := Color(0.2, 0.5, 1.0) if team == 0 else Color(0.9, 0.25, 0.2)

	# Base de pedra redonda
	_cyl(model, 1.05 * s, 1.15 * s, 1.0 * s, Vector3(0.0, 0.5 * s, 0.0), stone)
	# Corpo da torre
	_box(model, Vector3(1.3, 1.6, 1.3) * s, Vector3(0.0, 1.8 * s, 0.0), stone)
	# Ameias nos cantos
	for c in [Vector3(-0.55, 0, -0.55), Vector3(0.55, 0, -0.55), Vector3(0.55, 0, 0.55), Vector3(-0.55, 0, 0.55)]:
		_box(model, Vector3(0.3, 0.35, 0.3) * s, (c * s) + Vector3(0.0, 2.95 * s, 0.0), stone)
	# Janela
	_box(model, Vector3(0.3, 0.45, 0.05) * s, Vector3(0.0, 1.7 * s, 0.68 * s), dark)
	# Telhado cônico na cor do time
	_cyl(model, 0.0, 0.95 * s, 1.0 * s, Vector3(0.0, 3.5 * s, 0.0), roof)
	# Mastro e bandeira que tremula
	_box(model, Vector3(0.05, 0.9, 0.05) * s, Vector3(0.0, 4.45 * s, 0.0), dark)
	flag_pivot = _pivot(model, Vector3(0.0, 4.8 * s, 0.0))
	_box(flag_pivot, Vector3(0.5, 0.3, 0.03) * s, Vector3(0.27 * s, 0.0, 0.0), roof)

	label_height = 5.4 * s


# ---------------------------------------------------------------- Vida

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
		dying_t = DEATH_TIME
		label.visible = false


# ---------------------------------------------------------------- Lógica

func _process(delta: float) -> void:
	if game == null:
		return

	if not alive:
		if dying_t > 0.0:
			dying_t -= delta
			_animate_death(delta)
		return

	if is_tower:
		_animate_tower(delta)

	if not game.started or game.game_over:
		return

	cooldown -= delta
	power_cd -= delta
	shield_t -= delta
	invis_t -= delta
	furia_t -= delta
	marked_t -= delta
	disabled_t -= delta
	if disabled_t > 0.0:
		if not is_tower:
			_animate_char(delta, false, false)
		return

	if fighting:
		fight_time += delta
	_update_tier()

	var target = _find_target()
	_auto_powers(target)

	moved = false
	if target != null:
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
			moved = true

	if not is_tower:
		var running := furia_t > 0.0 or speed >= 1.8
		_animate_char(delta, moved, running)


func _clamp_to_arena() -> void:
	position.x = clamp(position.x, -6.8, 6.8)
	position.z = clamp(position.z, -10.8, 10.8)


func _attack(target) -> void:
	cooldown = attack_cd * (0.6 if furia_t > 0.0 else 1.0)
	fighting = true
	attack_t = ATTACK_ANIM_TIME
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
					jump_t = DASH_TIME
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


# ---------------------------------------------------------------- Animação

func _animate_char(delta: float, walking: bool, running: bool) -> void:
	anim_t += delta
	attack_t = maxf(0.0, attack_t - delta)
	jump_t = maxf(0.0, jump_t - delta)

	# Pernas e braços balançam ao andar ou correr
	var swing := 0.0
	if walking:
		var f := 13.0 if running else 8.5
		var amp := 0.8 if running else 0.5
		swing = sin(anim_t * f) * amp
	elif not flying:
		swing = sin(anim_t * 2.0) * 0.03  # respiração parada

	legL.rotation.x = swing
	legR.rotation.x = -swing
	armL.rotation.x = -swing * 0.8

	# Ataque: o braço direito sobe e golpeia para frente
	if attack_t > 0.0:
		var p := 1.0 - attack_t / ATTACK_ANIM_TIME
		armR.rotation.x = lerpf(-2.4, 0.4, p)
	else:
		armR.rotation.x = swing * 0.8

	# Asas batem quando voando
	if flying:
		wingL.rotation.z = sin(anim_t * 16.0) * 0.9
		wingR.rotation.z = -sin(anim_t * 16.0) * 0.9
	else:
		wingL.rotation.z = 0.0
		wingR.rotation.z = 0.0

	# Altura: voo flutua, pulo do jato faz um arco
	var hover := HOVER_HEIGHT if flying else 0.0
	if flying:
		hover += sin(anim_t * 3.0) * 0.12
	var arc := 0.0
	if jump_t > 0.0:
		arc = sin(PI * clampf(1.0 - jump_t / DASH_TIME, 0.0, 1.0)) * 0.6
	model.position.y = hover + arc


func _animate_tower(delta: float) -> void:
	anim_t += delta
	if flag_pivot:
		flag_pivot.rotation.y = sin(anim_t * 2.5) * 0.35


func _animate_death(delta: float) -> void:
	var p := 1.0 - dying_t / DEATH_TIME
	if is_tower:
		model.rotation.z = p * 0.5
		model.position.y = -p * 0.8
	else:
		model.rotation.z = p * PI / 2.0
		model.position.y = -p * 0.3
