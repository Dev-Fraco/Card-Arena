class_name ArenaDecor
extends RefCounted
## Cenário da arena, gerado por código (sem arquivos externos).
## Terreno com elevações fora da área de jogo, rio com pontes, caminhos de pedra,
## bases azul e vermelha, muros, árvores com vento, pedras, arbustos, flores e pólen.
## Otimizado para celular: MultiMesh (poucas chamadas de desenho), LOD por distância
## e sem sombra nos detalhes pequenos.

const SEED := 4242
const TREE_COUNT := 110
const ROCK_COUNT := 60
const BUSH_COUNT := 70
const TUFT_COUNT := 500
const FLOWER_COUNT := 90


static func build(root: Node3D, hx: float, hz: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 0.05

	_build_terrain(root, hx, hz, noise)
	_build_river(root, hx)
	_build_roads(root, hx, hz, rng)
	_build_bases(root, hx, hz)
	_build_walls(root, hx, hz)
	_build_nature(root, hx, hz, rng)
	_build_particles(root, hx, hz)


# ---------------------------------------------------------------- Terreno

# Altura: zero dentro da área de jogo; fora dela, colinas suaves que sobem aos poucos.
static func _height(x: float, z: float, hx: float, hz: float, noise: FastNoiseLite) -> float:
	var dx: float = maxf(0.0, absf(x) - (hx + 1.0))
	var dz: float = maxf(0.0, absf(z) - (hz + 1.0))
	var d: float = sqrt(dx * dx + dz * dz)
	if d <= 0.0:
		return 0.0
	var ramp: float = smoothstep(0.0, 6.0, d)
	return noise.get_noise_2d(x * 0.12, z * 0.12) * 1.6 * ramp


static func _grass_color(x: float, z: float, noise: FastNoiseLite) -> Color:
	var t: float = 0.5 + 0.5 * noise.get_noise_2d(x * 0.7 + 100.0, z * 0.7)
	var dark := Color(0.2, 0.44, 0.15)
	var light := Color(0.42, 0.66, 0.26)
	return dark.lerp(light, t)


static func _build_terrain(root: Node3D, hx: float, hz: float, noise: FastNoiseLite) -> void:
	var size := 70.0
	var n := 70
	var step := size / float(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		for j in range(n):
			var x0 := -size * 0.5 + float(i) * step
			var z0 := -size * 0.5 + float(j) * step
			var x1 := x0 + step
			var z1 := z0 + step
			_vert(st, x0, z0, hx, hz, noise)
			_vert(st, x1, z0, hx, hz, noise)
			_vert(st, x1, z1, hx, hz, noise)
			_vert(st, x0, z0, hx, hz, noise)
			_vert(st, x1, z1, hx, hz, noise)
			_vert(st, x0, z1, hx, hz, noise)
	st.generate_normals()

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	root.add_child(mi)


static func _vert(st: SurfaceTool, x: float, z: float, hx: float, hz: float, noise: FastNoiseLite) -> void:
	st.set_color(_grass_color(x, z, noise))
	st.add_vertex(Vector3(x, _height(x, z, hx, hz, noise), z))


static func _build_river(root: Node3D, hx: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0 * hx + 2.0, 0.05, 1.6)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.52, 0.85)
	mat.roughness = 0.15
	mat.metallic = 0.1
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(mi)

	# Duas pontes de pedra, uma para cada lado, alinhadas às torres laterais.
	var stone := _stone_material()
	for x in [-4.0, 4.0]:
		_box(root, Vector3(1.8, 0.18, 2.6), Vector3(x, 0.09, 0.0), stone)


# ---------------------------------------------------------------- Caminhos e bases

static func _build_roads(root: Node3D, hx: float, hz: float, rng: RandomNumberGenerator) -> void:
	var stone := _stone_material()
	for s in [1.0, -1.0]:
		_road(root, Vector3(-4.0, 0.0, 0.0), Vector3(-4.0, 0.0, 8.0 * s), 1.4, stone)
		_road(root, Vector3(4.0, 0.0, 0.0), Vector3(4.0, 0.0, 8.0 * s), 1.4, stone)
		_road(root, Vector3(0.0, 0.0, 1.2 * s), Vector3(0.0, 0.0, (hz - 0.5) * s), 1.4, stone)
		_slabs(root, Vector3(-4.0, 0.0, 0.0), Vector3(-4.0, 0.0, 8.0 * s), 1.4, rng)
		_slabs(root, Vector3(4.0, 0.0, 0.0), Vector3(4.0, 0.0, 8.0 * s), 1.4, rng)
		_slabs(root, Vector3(0.0, 0.0, 1.2 * s), Vector3(0.0, 0.0, (hz - 0.5) * s), 1.4, rng)


static func _road(root: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var d := b - a
	var length := Vector2(d.x, d.z).length()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.03, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = (a + b) * 0.5 + Vector3(0.0, 0.015, 0.0)
	mi.rotation.y = atan2(d.x, d.z)
	root.add_child(mi)


# Pedras soltas sobre o caminho, com tamanhos e giros variados.
static func _slabs(root: Node3D, a: Vector3, b: Vector3, width: float, rng: RandomNumberGenerator) -> void:
	var d := b - a
	var length := Vector2(d.x, d.z).length()
	var count := int(length / 0.75)
	var transforms: Array = []
	var colors: Array = []
	for k in range(count):
		var t := (float(k) + 0.5) / float(count)
		var pos := a.lerp(b, t) + Vector3(rng.randf_range(-0.12, 0.12), 0.04, rng.randf_range(-0.12, 0.12))
		var ang := rng.randf_range(0.0, TAU)
		var sx := width * rng.randf_range(0.7, 0.9)
		var sz := rng.randf_range(0.5, 0.7)
		var basis := Basis.from_euler(Vector3(0.0, ang, 0.0)).scaled(Vector3(sx, 1.0, sz))
		transforms.append(Transform3D(basis, pos))
		var g := rng.randf_range(0.5, 0.72)
		colors.append(Color(g, g * 0.97, g * 0.92))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 0.06, 1.0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.normal_enabled = true
	mat.normal_texture = _normal_texture()
	_multimesh(root, mesh, transforms, colors, mat, true, 40.0)


static func _build_bases(root: Node3D, hx: float, hz: float) -> void:
	var blue := Color(0.2, 0.45, 0.95)
	var red := Color(0.9, 0.25, 0.25)
	for s in [1.0, -1.0]:
		var col := blue if s > 0.0 else red
		var pad := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.0 * hx - 0.4, 0.04, 4.0)
		pad.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.6
		pad.material_override = mat
		pad.position = Vector3(0.0, 0.02, s * (hz - 2.0))
		root.add_child(pad)


static func _build_walls(root: Node3D, hx: float, hz: float) -> void:
	var stone := _stone_material()
	var h := 0.7
	_box(root, Vector3(0.5, h, 2.0 * hz + 1.0), Vector3(-(hx + 0.45), h * 0.5, 0.0), stone)
	_box(root, Vector3(0.5, h, 2.0 * hz + 1.0), Vector3(hx + 0.45, h * 0.5, 0.0), stone)
	_box(root, Vector3(2.0 * hx + 1.0, h, 0.5), Vector3(0.0, h * 0.5, -(hz + 0.9)), stone)
	_box(root, Vector3(2.0 * hx + 1.0, h, 0.5), Vector3(0.0, h * 0.5, hz + 0.9), stone)


# ---------------------------------------------------------------- Natureza

static func _build_nature(root: Node3D, hx: float, hz: float, rng: RandomNumberGenerator) -> void:
	var trunk_t: Array = []
	var leaf_t: Array = []
	var rock_t: Array = []
	var bush_t: Array = []
	var bush_c: Array = []
	var tuft_t: Array = []
	var tuft_c: Array = []
	var flower_t: Array = []
	var flower_c: Array = []

	# Árvores, pedras e arbustos ficam fora da área de jogo (anel ao redor).
	var placed_tree := 0
	var tries := 0
	while placed_tree < TREE_COUNT and tries < 4000:
		tries += 1
		var p := _ring_point(rng, hx, hz, 30.0)
		if p == Vector3.INF:
			continue
		var s := rng.randf_range(0.8, 1.6)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
		trunk_t.append(Transform3D(basis, Vector3(p.x, 1.0 * s, p.z)))
		leaf_t.append(Transform3D(basis, Vector3(p.x, 2.6 * s, p.z)))
		placed_tree += 1

	var placed_rock := 0
	tries = 0
	while placed_rock < ROCK_COUNT and tries < 3000:
		tries += 1
		var p := _ring_point(rng, hx, hz, 30.0)
		if p == Vector3.INF:
			continue
		var s := rng.randf_range(0.5, 1.2)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(
			Vector3(s * rng.randf_range(0.8, 1.3), s * rng.randf_range(0.5, 0.9), s * rng.randf_range(0.8, 1.3)))
		rock_t.append(Transform3D(basis, Vector3(p.x, 0.2 * s, p.z)))
		placed_rock += 1

	var placed_bush := 0
	tries = 0
	while placed_bush < BUSH_COUNT and tries < 3000:
		tries += 1
		var p := _ring_point(rng, hx, hz, 30.0)
		if p == Vector3.INF:
			continue
		var s := rng.randf_range(0.7, 1.3)
		bush_t.append(Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.0)).scaled(Vector3(s, s * 0.8, s)), Vector3(p.x, 0.3 * s, p.z)))
		var g := rng.randf_range(0.3, 0.55)
		bush_c.append(Color(g * 0.7, g, g * 0.5))
		placed_bush += 1

	# Grama e flores: em toda a área, sem cobrir caminhos, rio nem bases.
	for k in range(TUFT_COUNT):
		var p := _anywhere(rng, 30.0)
		if not _is_clear(p, hx, hz):
			continue
		var s := rng.randf_range(0.6, 1.4)
		tuft_t.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))).scaled(Vector3(s, s, s)), Vector3(p.x, 0.12 * s, p.z)))
		var g := rng.randf_range(0.8, 1.0)
		tuft_c.append(Color(g * 0.7, g, g * 0.55))

	var flower_palette: Array = [Color(1.0, 0.9, 0.3), Color(1.0, 0.95, 0.95), Color(0.9, 0.5, 0.85), Color(0.95, 0.35, 0.35)]
	for k in range(FLOWER_COUNT):
		var p := _anywhere(rng, 30.0)
		if not _is_clear(p, hx, hz):
			continue
		flower_t.append(Transform3D(Basis(), Vector3(p.x, 0.12, p.z)))
		flower_c.append(flower_palette[rng.randi() % flower_palette.size()])

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 2.0
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.25, 0.14)
	trunk_mat.roughness = 0.95
	trunk_mat.normal_enabled = true
	trunk_mat.normal_texture = _normal_texture()
	_multimesh(root, trunk_mesh, trunk_t, [], trunk_mat, true, 55.0)

	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.2
	leaf_mesh.height = 2.2
	leaf_mesh.radial_segments = 12
	leaf_mesh.rings = 6
	_multimesh(root, leaf_mesh, leaf_t, [], _foliage_material(Color(0.22, 0.5, 0.2)), true, 55.0)

	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.5
	rock_mesh.height = 0.9
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 4
	var rock_mat := _stone_material()
	_multimesh(root, rock_mesh, rock_t, [], rock_mat, true, 55.0)

	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.5
	bush_mesh.height = 0.9
	bush_mesh.radial_segments = 8
	bush_mesh.rings = 4
	var bush_mat := _foliage_material(Color(0.3, 0.6, 0.25))
	_multimesh(root, bush_mesh, bush_t, bush_c, bush_mat, false, 45.0)

	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.0
	tuft_mesh.bottom_radius = 0.05
	tuft_mesh.height = 0.3
	tuft_mesh.radial_segments = 3
	var grass_mat := StandardMaterial3D.new()
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.albedo_color = Color(0.45, 0.7, 0.3)
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_multimesh(root, tuft_mesh, tuft_t, tuft_c, grass_mat, false, 28.0)

	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 0.08
	flower_mesh.height = 0.16
	flower_mesh.radial_segments = 6
	flower_mesh.rings = 3
	var flower_mat := StandardMaterial3D.new()
	flower_mat.vertex_color_use_as_albedo = true
	_multimesh(root, flower_mesh, flower_t, flower_c, flower_mat, false, 28.0)


# Pontos aleatórios fora da área de jogo (anel). Retorna Vector3.INF se não achar.
static func _ring_point(rng: RandomNumberGenerator, hx: float, hz: float, reach: float) -> Vector3:
	var x := rng.randf_range(-reach, reach)
	var z := rng.randf_range(-reach, reach)
	if absf(x) < hx + 1.8 and absf(z) < hz + 2.4:
		return Vector3.INF
	return Vector3(x, 0.0, z)


static func _anywhere(rng: RandomNumberGenerator, reach: float) -> Vector3:
	return Vector3(rng.randf_range(-reach, reach), 0.0, rng.randf_range(-reach, reach))


# Verdadeiro onde a grama e as flores podem aparecer (não nos caminhos, rio ou bases).
static func _is_clear(p: Vector3, hx: float, hz: float) -> bool:
	if absf(p.z) < 1.1:
		return false
	if absf(p.x) < 1.0 and absf(p.z) < hz:
		return false
	if absf(absf(p.x) - 4.0) < 1.1 and absf(p.z) < 8.5:
		return false
	if absf(p.z) > hz - 4.2 and absf(p.x) < hx + 0.5:
		return false
	return true


static func _foliage_material(color: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec4 leaf_color : source_color = vec4(0.2, 0.5, 0.18, 1.0);
uniform float sway = 0.05;
void vertex() {
	float ph = TIME * 1.7 + (MODEL_MATRIX[3].x + MODEL_MATRIX[3].z) * 0.6;
	VERTEX.x += sin(ph) * sway * (VERTEX.y + 1.0);
	VERTEX.z += cos(ph * 0.8) * sway * 0.5 * (VERTEX.y + 1.0);
}
void fragment() {
	ALBEDO = leaf_color.rgb;
	ROUGHNESS = 0.85;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("leaf_color", color)
	return mat


# ---------------------------------------------------------------- Partículas

static func _build_particles(root: Node3D, hx: float, hz: float) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(hx, 2.0, hz)
	pm.direction = Vector3(0.3, -0.2, 0.2)
	pm.spread = 60.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0.0, -0.15, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0

	var qm := QuadMesh.new()
	qm.size = Vector2(0.08, 0.08)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color(1.0, 1.0, 0.8, 0.8)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.emission_enabled = true
	qmat.emission = Color(1.0, 1.0, 0.7)
	qm.material = qmat

	var p := GPUParticles3D.new()
	p.amount = 28
	p.lifetime = 7.0
	p.process_material = pm
	p.draw_pass_1 = qm
	p.position = Vector3(0.0, 2.5, 0.0)
	p.visibility_aabb = AABB(Vector3(-hx - 2.0, -1.0, -hz - 2.0), Vector3((hx + 2.0) * 2.0, 6.0, (hz + 2.0) * 2.0))
	root.add_child(p)


# ---------------------------------------------------------------- Auxiliares

static func _stone_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.58, 0.54)
	mat.roughness = 0.9
	mat.normal_enabled = true
	mat.normal_texture = _normal_texture()
	return mat


# Textura de relevo gerada por ruído, usada como normal map nas pedras.
static func _normal_texture() -> NoiseTexture2D:
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 3.0
	var n := FastNoiseLite.new()
	n.seed = SEED
	n.frequency = 0.08
	nt.noise = n
	return nt


static func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	root.add_child(mi)


# Cria várias cópias de um mesh em uma única chamada de desenho.
static func _multimesh(root: Node3D, mesh: Mesh, transforms: Array, colors: Array, mat: Material, casts_shadow: bool, lod_end: float) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not casts_shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = lod_end
	root.add_child(mmi)
