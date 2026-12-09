extends Node3D
## Projétil com dano aplicado na chegada. Não atravessa torres inimigas.

const FLY_HEIGHT := 1.0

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


func setup(g, shot_from, t_team: int, origin: Vector3, aim, aim_speed: float, m: String, area_r: float, damage: float, c: Color) -> void:
	game = g
	shooter = shot_from
	team = t_team
	position = Vector3(origin.x, FLY_HEIGHT, origin.z)
	speed = aim_speed
	mode = m
	area = area_r
	dmg = damage
	color = c
	if aim is Vector3:
		point = aim
	else:
		target = aim
		point = aim.position

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mi.material_override = mat
	add_child(mi)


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
	position += to.normalized() * step


func _impact() -> void:
	if mode == "explosion":
		Fx.ring(game, point, color, area)
		Fx.burst(game, point, color, 8)
		for c in game.combatants:
			if c.alive and c.team != team:
				var d := Vector2(c.position.x, c.position.z).distance_to(Vector2(point.x, point.z))
				if d <= area + c.radius:
					_deal(c)
	else:
		Fx.burst(game, point, color, 5)
		if target != null and is_instance_valid(target) and target.alive:
			_deal(target)


func _deal(victim) -> void:
	if is_instance_valid(shooter):
		shooter.deal_damage(victim, dmg)
	else:
		victim.take_damage(dmg)
