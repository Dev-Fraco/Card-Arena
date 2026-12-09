class_name Fx
extends RefCounted
## Efeitos visuais leves (partículas, anéis, raios e cortes).
## Todos se apagam sozinhos para não pesar no celular.


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


# Pedaços pequenos que voam e somem (impacto, morte, faíscas).
static func burst(parent: Node, pos: Vector3, color: Color, count: int) -> void:
	for i in range(count):
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := randf_range(0.08, 0.18)
		bm.size = Vector3.ONE * s
		p.mesh = bm
		p.material_override = _mat(color)
		p.position = pos + Vector3(0.0, 0.5, 0.0)
		parent.add_child(p)
		var dest := p.position + Vector3(randf_range(-1.2, 1.2), randf_range(0.6, 1.6), randf_range(-1.2, 1.2))
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", dest, 0.45)
		tw.tween_property(p, "scale", Vector3.ZERO, 0.45)
		tw.chain().tween_callback(p.queue_free)


# Anel que se expande no chão (ondas de choque e explosões).
static func ring(parent: Node, pos: Vector3, color: Color, radius: float) -> void:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 0.05
	m.mesh = cm
	m.material_override = _mat(color)
	m.position = pos + Vector3(0.0, 0.05, 0.0)
	m.scale = Vector3(0.2, 1.0, 0.2)
	parent.add_child(m)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(radius * 2.0, 1.0, radius * 2.0), 0.35)
	tw.tween_callback(m.queue_free)


# Corte rápido na frente do personagem (ataques corpo a corpo).
static func slash(parent: Node, pos: Vector3, facing: Vector3, color: Color, width: float) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.06, 0.12)
	m.mesh = bm
	m.material_override = _mat(color)
	m.position = pos + Vector3(0.0, 1.0, 0.0) + facing * 0.8
	m.rotation.y = atan2(facing.x, facing.z)
	parent.add_child(m)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(1.3, 1.0, 1.3), 0.12)
	tw.tween_property(m, "scale", Vector3.ZERO, 0.12)
	tw.tween_callback(m.queue_free)


# Faíscas elétricas em zigue-zague (Volt).
static func bolt(parent: Node, pos: Vector3, color: Color) -> void:
	for i in range(3):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, 0.8)
		m.mesh = bm
		m.material_override = _mat(color)
		m.position = pos + Vector3(randf_range(-0.6, 0.6), 1.0, randf_range(-0.6, 0.6))
		m.rotation.y = randf() * TAU
		parent.add_child(m)
		var tw := m.create_tween()
		tw.tween_interval(0.15)
		tw.tween_callback(m.queue_free)


# Bolha transparente (escudo do Brutus).
static func bubble(radius: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.3)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material_override = mat
	m.position = Vector3(0.0, radius, 0.0)
	m.visible = false
	return m
