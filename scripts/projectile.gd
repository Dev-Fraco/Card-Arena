extends Node3D
## Projétil com dano aplicado na chegada. Pode seguir um arco físico (flecha, canhão).

const END_HEIGHT := 1.0   # altura do alvo (peito)

var game = null
var shooter = null
var team := 0
var target = null
var point := Vector3.ZERO
var speed := 14.0
var mode := "single"   # "single" (alvo) ou "explosion" (área no ponto)
var area := 0.0
var dmg := 0.0
var color := Color.WHITE
var style := "orb"     # "orb", "arrow" ou "cannonball"; definir antes de setup()
var arc_peak := 0.0    # altura extra do arco no meio do caminho (0 = reto)
var start_y := 0.0
var total := 0.01
var last_y := 0.0
var trail_t := 0.0


func setup(g, shot_from, t_team: int, origin: Vector3, aim, aim_speed: float, m: String, area_r: float, damage: float, c: Color, arc: float = 0.0) -> void:
	game = g
	shooter = shot_from
	team = t_team
	start_y = origin.y
	last_y = origin.y
	position = origin
	speed = aim_speed
	mode = m
	area = area_r
	dmg = damage
	color = c
	arc_peak = arc
	if aim is Vector3:
		point = aim
	else:
		target = aim
		point = aim.position
	total = maxf(0.01, Vector2(point.x - position.x, point.z - position.z).length())

	add_child(_make_mesh())


func _make_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mi.material_override = mat
	match style:
		"arrow":
			# Haste de madeira apontando para frente (+Z) e penas na ponta de trás.
			var bm := BoxMesh.new()
			bm.size = Vector3(0.05, 0.05, 0.9)
			mi.mesh = bm
			var mat_wood := StandardMaterial3D.new()
			mat_wood.albedo_color = Color(0.55, 0.38, 0.2)
			mi.material_override = mat_wood
		"cannonball":
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.44
			mi.mesh = sm
			var mat_iron := StandardMaterial3D.new()
			mat_iron.albedo_color = Color(0.12, 0.12, 0.13)
			mat_iron.metallic = 0.6
			mat_iron.roughness = 0.4
			mi.material_override = mat_iron
		_:
			var sm2 := SphereMesh.new()
			sm2.radius = 0.3
			sm2.height = 0.6
			mi.mesh = sm2
	if style == "fireball":
		# Bola de fogo: casca laranja brilhante com núcleo amarelo.
		var fire_outer := SphereMesh.new()
		fire_outer.radius = 0.28
		fire_outer.height = 0.56
		mi.mesh = fire_outer
		var mat_fire := StandardMaterial3D.new()
		mat_fire.albedo_color = Color(1.0, 0.45, 0.1)
		mat_fire.emission_enabled = true
		mat_fire.emission = Color(1.0, 0.4, 0.05)
		mat_fire.emission_energy_multiplier = 2.5
		mi.material_override = mat_fire
		var core := MeshInstance3D.new()
		var fire_core := SphereMesh.new()
		fire_core.radius = 0.15
		fire_core.height = 0.3
		core.mesh = fire_core
		var mat_core := StandardMaterial3D.new()
		mat_core.albedo_color = Color(1.0, 0.9, 0.5)
		mat_core.emission_enabled = true
		mat_core.emission = Color(1.0, 0.85, 0.4)
		mat_core.emission_energy_multiplier = 3.0
		core.material_override = mat_core
		mi.add_child(core)
	return mi


func _process(delta: float) -> void:
	if game == null or game.game_over:
		queue_free()
		return

	# Segue o alvo enquanto ele estiver vivo; senão, vai até o último ponto conhecido.
	if target != null and is_instance_valid(target) and target.alive:
		point = target.position

	var to := Vector3(point.x - position.x, 0.0, point.z - position.z)
	var dist := to.length()
	var step := speed * delta
	if dist <= step + 0.3:
		_impact()
		queue_free()
		return

	var dir := to / dist
	position += dir * step

	# Altura: sai da origem, sobe até o pico do arco e desce até o alvo.
	var progress := clampf(1.0 - dist / total, 0.0, 1.0)
	var y := lerpf(start_y, END_HEIGHT, progress) + arc_peak * 4.0 * progress * (1.0 - progress)
	position.y = y

	# Orienta a flecha na direção do voo.
	if style == "arrow" and delta > 0.0:
		var vy := (y - last_y) / delta
		rotation.y = atan2(dir.x, dir.z)
		rotation.x = -atan2(vy, speed)
	last_y = y
	# Rastro de fogo enquanto a bola voa.
	if style == "fireball":
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.06
			Fx.burst(game, position, Color(1.0, 0.5, 0.1), 2)


func _impact() -> void:
	if mode == "explosion":
		if style == "fireball":
			# Explosão de fogo: anel laranja, faísca amarela e fumaça escura.
			Fx.ring(game, point, Color(1.0, 0.5, 0.1), area)
			Fx.burst(game, point, Color(1.0, 0.7, 0.2), 14)
			Fx.burst(game, point, Color(0.25, 0.22, 0.2), 6)
		else:
			Fx.ring(game, point, color, area)
			Fx.burst(game, point, Color(0.35, 0.35, 0.35), 8)
			Fx.burst(game, point, Color(1.0, 0.6, 0.2), 6)
		for c in game.combatants:
			if c.alive and c.team != team:
				var d := Vector2(c.position.x, c.position.z).distance_to(Vector2(point.x, point.z))
				if d <= area + c.radius:
					_deal(c, point, 1.0)
	else:
		Fx.burst(game, point, color, 5)
		if target != null and is_instance_valid(target) and target.alive:
			_deal(target, (shooter.position if is_instance_valid(shooter) else point), 0.4)


func _deal(victim, origin: Vector3, strength: float) -> void:
	if is_instance_valid(shooter):
		shooter.deal_damage(victim, dmg)
	else:
		victim.take_damage(dmg)
	# Empurrão físico do impacto, a partir da origem do golpe.
	if is_instance_valid(victim):
		victim.push(origin, strength)
