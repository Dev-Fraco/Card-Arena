extends Node3D
## Unidade genérica: tropa, construção, torre ou goblin gerado pela fábrica.

var id := ""
var team := 0
var hp := 100.0
var max_hp := 100.0
var damage := 0.0
var attack_cd := 1.0
var attack_range := 1.0
var speed := 0.0
var aggro := 0.0
var radius := 0.5
var is_tower := false
var is_king := false
var is_building := false
var alive := true
var cooldown := 0.0
var spawn_kind := ""
var spawn_interval := 0.0
var spawn_timer := 0.0
var game = null
var label: Label3D
var body: MeshInstance3D


func setup(unit_id: String, def: Dictionary, t: int, pos: Vector3, g) -> void:
	id = unit_id
	team = t
	game = g
	hp = float(def["hp"])
	max_hp = hp
	damage = float(def.get("dmg", 0))
	attack_cd = float(def.get("cd", 1.0))
	attack_range = float(def.get("range", 1.0))
	speed = float(def.get("speed", 0.0))
	aggro = float(def.get("aggro", 0.0))
	radius = float(def.get("radius", 0.5))
	is_tower = def["kind"] == "tower"
	is_king = def.get("king", false)
	is_building = def["kind"] == "building"
	spawn_kind = def.get("spawn", "")
	spawn_interval = float(def.get("spawn_interval", 0.0))
	spawn_timer = spawn_interval
	position = Vector3(pos.x, 0.0, pos.z)

	var color: Color = def["color"]
	# Inimigos ganham um tom avermelhado para diferenciar os lados.
	if team == 1:
		color = color.lerp(Color(1.0, 0.3, 0.3), 0.5)
	_build_visual(def.get("shape", "capsule"), color)


func _build_visual(shape: String, color: Color) -> void:
	var mesh: Mesh
	var y := 0.6
	var top := 1.9
	match shape:
		"box":
			var b := BoxMesh.new()
			b.size = Vector3(1.2, 1.4, 1.2)
			mesh = b
			y = 0.7
			top = 1.9
		"cylinder":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.6
			cyl.bottom_radius = 0.7
			cyl.height = 1.1
			mesh = cyl
			y = 0.55
			top = 1.8
		"tower":
			var tb := BoxMesh.new()
			tb.size = Vector3(1.4, 2.2, 1.4)
			mesh = tb
			y = 1.1
			top = 2.9
		"king":
			var kb := BoxMesh.new()
			kb.size = Vector3(2.2, 2.4, 2.2)
			mesh = kb
			y = 1.2
			top = 3.2
		"factory":
			var fb := BoxMesh.new()
			fb.size = Vector3(1.6, 1.2, 1.6)
			mesh = fb
			y = 0.6
			top = 1.8
		"small":
			var sc := CapsuleMesh.new()
			sc.radius = 0.3
			sc.height = 0.8
			mesh = sc
			y = 0.4
			top = 1.2
		_:
			var cc := CapsuleMesh.new()
			cc.radius = 0.45
			cc.height = 1.2
			mesh = cc
			y = 0.6
			top = 1.9

	body = MeshInstance3D.new()
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	body.material_override = mat
	body.position = Vector3(0.0, y, 0.0)
	add_child(body)

	label = Label3D.new()
	label.text = str(int(hp))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.pixel_size = 0.01
	label.outline_size = 8
	label.position = Vector3(0.0, top, 0.0)
	add_child(label)


func take_damage(amount: float) -> void:
	if not alive:
		return
	hp -= amount
	label.text = str(max(0, int(hp)))
	if hp <= 0.0:
		alive = false
		visible = false


func _process(delta: float) -> void:
	if not alive or game == null or game.game_over:
		return

	cooldown -= delta

	# Fábricas geram goblins em intervalos fixos.
	if spawn_kind != "":
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = spawn_interval
			var fwd := -1.0 if team == 0 else 1.0
			for i in range(2):
				var offset := Vector3(randf_range(-0.8, 0.8), 0.0, fwd * 1.8)
				game.spawn_unit(spawn_kind, team, position + offset)

	var target = _find_target()
	if target == null:
		return

	var to: Vector3 = target.position - position
	to.y = 0.0
	var dist := to.length()

	if dist - target.radius <= attack_range:
		if cooldown <= 0.0 and damage > 0.0:
			target.take_damage(damage)
			cooldown = attack_cd
	elif speed > 0.0:
		position += to.normalized() * speed * delta
		position.x = clamp(position.x, -6.8, 6.8)
		position.z = clamp(position.z, -10.8, 10.8)


func _find_target():
	var best = null
	var best_d := INF

	# 1) Prioriza unidades inimigas dentro do alcance de percepção.
	for c in game.combatants:
		if c == self or not c.alive or c.team == team or c.is_tower:
			continue
		var d := _flat_dist(c)
		if d <= aggro and d < best_d:
			best = c
			best_d = d
	if best != null:
		return best

	# 2) Estruturas paradas só atacam o que está perto.
	if speed <= 0.0:
		return null

	# 3) Tropas sem inimigos por perto avançam para a torre inimiga mais próxima.
	for c in game.combatants:
		if not c.alive or c.team == team or not c.is_tower:
			continue
		var d2 := _flat_dist(c)
		if d2 < best_d:
			best = c
			best_d = d2
	return best


func _flat_dist(c) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(c.position.x, c.position.z))
