class_name ArenaBuilder
extends Node3D
## Monta a arena 3D a partir de ArenaLayout: chão dos dois lados, rio com água,
## duas pontes e muretas. Usa só primitivas e materiais nativos; os modelos
## realistas entram depois, no lugar destas formas.

var ground_player_color := Color(0.30, 0.52, 0.28)
var ground_enemy_color := Color(0.34, 0.46, 0.26)
var water_color := Color(0.12, 0.38, 0.62)
var bridge_color := Color(0.46, 0.34, 0.22)
var wall_color := Color(0.55, 0.52, 0.48)


func _ready() -> void:
	build()


func build() -> void:
	for child in get_children():
		child.queue_free()
	var hw := ArenaLayout.half_width()
	var hd := ArenaLayout.half_depth()
	var rh := ArenaLayout.river_half()
	_add_box("GroundPlayer", Vector3(0, -0.05, hd * 0.5 + rh * 0.5), Vector3(hw * 2, 0.1, hd - rh * 2), _mat(ground_player_color))
	_add_box("GroundEnemy", Vector3(0, -0.05, -(hd * 0.5 + rh * 0.5)), Vector3(hw * 2, 0.1, hd - rh * 2), _mat(ground_enemy_color))
	_add_box("River", Vector3(0, -0.12, 0), Vector3(hw * 2, 0.1, rh * 2), _mat(water_color, 0.15))
	var bw := float(ArenaLayout.data().get("bridge_width", 2.2))
	var bx := ArenaLayout.bridge_x()
	for sx in [-1.0, 1.0]:
		_add_box("Bridge", Vector3(sx * bx, 0.02, 0), Vector3(bw, 0.12, rh * 2 + 0.4), _mat(bridge_color))
	var wh := float(ArenaLayout.data().get("wall_height", 0.6))
	_add_box("WallSide", Vector3(-hw, wh * 0.5, 0), Vector3(0.3, wh, hd * 2), _mat(wall_color))
	_add_box("WallSide", Vector3(hw, wh * 0.5, 0), Vector3(0.3, wh, hd * 2), _mat(wall_color))
	_add_box("WallEndPlayer", Vector3(0, wh * 0.5, hd * 0.5), Vector3(hw * 2, wh, 0.3), _mat(wall_color))
	_add_box("WallEndEnemy", Vector3(0, wh * 0.5, -hd * 0.5), Vector3(hw * 2, wh, 0.3), _mat(wall_color))


func _add_box(node_name: String, pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = material
	mi.position = pos
	add_child(mi)
	return mi


func _mat(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m
