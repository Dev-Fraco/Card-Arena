extends Node3D
## Personagem (ou torre) com movimento, combate, habilidades e animações.
## Os atributos vêm de scripts/balance.gd. O visual de personagem virá dos modelos enviados.

const ProjectileScript = preload("res://scripts/projectile.gd")

const TIER_DPS := [0.0, 10.0, 16.0, 24.0]
const TIER_MULT := [1.0, 1.15, 1.3, 1.5]
const TIER_COLORS := [Color(1, 1, 1), Color(0.4, 0.8, 1.0), Color(0.8, 0.5, 1.0), Color(1.0, 0.85, 0.3)]

const WINDUP := 0.15          # preparação padrão antes do golpe
const ATTACK_ANIM_TIME := 0.35
const DEATH_TIME := 0.8
const HIT_TIME := 0.12
const HOVER_HEIGHT := 1.1
const EXHAUST_INTERVAL := 0.25

# Asas batendo: o vertex shader sobe e desce os vértices longe do corpo.
const FLAP_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 base_color : source_color = vec4(0.35, 0.6, 0.3, 1.0);
uniform float flap_amp = 0.0;
uniform float flap_speed = 9.0;
uniform float flap_phase = 0.0;
uniform sampler2D noise_tex : repeat_enable;
uniform vec4 rim_color : source_color = vec4(0.6, 0.9, 0.5, 1.0);
uniform float rim_power = 3.0;
uniform float rim_strength = 0.35;
varying vec3 obj_pos;

void vertex() {
	// Asas: quanto mais longe do corpo, mais sobem e descem.
	float side = abs(VERTEX.x);
	float w = smoothstep(0.3, 1.2, side);
	VERTEX.y += sin(TIME * flap_speed + flap_phase) * flap_amp * w * side;
	obj_pos = VERTEX;
}

void fragment() {
	float n = texture(noise_tex, obj_pos.xz * 0.9 + obj_pos.y * 0.4).r;
	float m = texture(noise_tex, obj_pos.zy * 2.3 + vec2(0.37, 0.11)).r;
	ALBEDO = base_color.rgb * (0.8 + 0.4 * n) * (0.92 + 0.16 * m);
	ROUGHNESS = clamp(0.5 + 0.3 * (m - 0.5), 0.2, 1.0);
	SPECULAR = 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = rim_color.rgb * fres * rim_strength;
}
"""

# Torre modelada (assets/towers/tower2.obj). Medidas do modelo original, em unidades do Blender:
# base quadrada de ~8 de largura, centro em z = 3.46, topo em y = 17.43.
const TOWER_MODEL_PATH := "res://assets/towers/tower2.obj"
const TOWER_MODEL_BASE := 8.0
const TOWER_MODEL_TOP := 17.43
const TOWER_MODEL_CENTER_Z := 3.46
const TOWER_FOOTPRINT := 2.0   # largura da torre lateral em metros; a do rei é 1.35 vez maior

var id := ""
var team := 0
var team_color := Color.WHITE
var hp := 100.0
var max_hp := 100.0
var base_dmg := 0.0
var damage := 0.0
var cd := 1.0
var attack_range := 1.0
var speed := 0.0
var attack_move := 1.0
var windup := WINDUP
var aggro := 0.0
var radius := 0.5
var flying := false
var anti_air := false
var is_tower := false
var is_king := false
var attack_type := "single"
var area := 0.0
var arc_half := 0.0
var proj_speed := 0.0
var power := ""
var power_cd := 0.0
var power_dur := 0.0
var power_value := 0.0
var power_radius := 0.0
var power_trigger := 0.0
var tower_lock := true
var tower_mult := 1.0
var rarity_on := true
var alive := true
var game = null

# Estado de combate e poderes (timers em segundos)
var cooldown := 0.0
var ability_t := 0.0
var shield_t := 0.0
var invis_t := 0.0
var disabled_t := 0.0
var furia_t := 0.0
var marked_t := 0.0
var marked_mult := 1.0
var revived := false
var total_damage := 0.0
var fight_time := 0.0
var fighting := false
var tier := 0
var dying_t := 0.0
var hit_t := 0.0
var attack_t := 0.0
var jump_t := 0.0
var windup_t := 0.0
var strike_pending := false
var strike_target = null
var locked_tower = null
var facing := Vector3(0.0, 0.0, -1.0)
var vel := Vector3.ZERO
var moved := false
var exhaust_t := 0.0
var has_aim := false
var recoil_t := 0.0
var hover_h := HOVER_HEIGHT    # altura de voo do modelo
var mouth := Vector3.ZERO      # saída dos projéteis: y acima da base, z à frente
var proj_style := "orb"
var flap_amp := 0.0
var flap_speed := 9.0
var has_model := false
var proj_arc := 0.0
var model_textures: Dictionary = {}
var fixed_target = null        # alvo mantido por unidades paradas (canhão)
var knock := Vector3.ZERO      # velocidade do empurrão físico
var fall_h := 0.0              # altura de queda de um voador que morreu
var fall_v := 0.0
var shadow: MeshInstance3D = null
static var noise_cache: Texture2D = null
static var shadow_cache: Texture2D = null

# Visual
var model: Node3D
var label: Label3D
var label_height := 2.0
var bubble: MeshInstance3D
var anim_t := 0.0
var walk_phase := 0.0
var flag_pivot: Node3D
var turret: Node3D
var barrel: Node3D


func setup(unit_id: String, def: Dictionary, t: int, pos: Vector3, g) -> void:
	id = unit_id
	team = t
	game = g
	hp = float(def["hp"])
	max_hp = hp
	base_dmg = float(def.get("damage", 0))
	damage = base_dmg
	cd = float(def.get("cd", 1.0))
	attack_range = float(def.get("range", 1.0))
	speed = float(def.get("speed", 0.0))
	attack_move = float(def.get("attack_move", 1.0))
	windup = float(def.get("windup", WINDUP))
	aggro = float(def.get("aggro", 0.0))
	radius = float(def.get("radius", 0.5))
	flying = def.get("flying", false)
	anti_air = def.get("anti_air", false)
	is_tower = def["kind"] == "tower"
	is_king = def.get("king", false)
	attack_type = def.get("attack", "single")
	area = float(def.get("area", 0.0))
	arc_half = deg_to_rad(float(def.get("arc_deg", 0.0))) * 0.5
	proj_speed = float(def.get("proj_speed", 0.0))
	power = def.get("power", "")
	power_cd = float(def.get("power_cd", 0.0))
	power_dur = float(def.get("power_dur", 0.0))
	power_value = float(def.get("power_value", 0.0))
	power_radius = float(def.get("power_radius", 0.0))
	power_trigger = float(def.get("power_trigger", 0.0))
	tower_lock = Balance.motion()["tower_lock"]
	tower_mult = float(def.get("tower_mult", 1.0))
	rarity_on = def.get("rarity", true)
	hover_h = float(def.get("hover", HOVER_HEIGHT))
	mouth = def.get("mouth", Vector3.ZERO)
	proj_style = str(def.get("proj_style", "orb"))
	flap_amp = float(def.get("flap_amp", 0.0))
	flap_speed = float(def.get("flap_speed", 9.0))
	proj_arc = float(def.get("proj_arc", 0.0))
	model_textures = def.get("textures", {})
	position = Vector3(pos.x, 0.0, pos.z)

	model = Node3D.new()
	add_child(model)

	var color: Color = def["color"]
	team_color = color
	if team == 1:
		color = color.lerp(Color(1.0, 0.3, 0.3), 0.45)
	if is_tower:
		_build_tower(def)
	elif def.has("model") and ResourceLoader.exists(str(def["model"])):
		_build_model(def, color)
	else:
		_build_placeholder(color)
		model.position.y = HOVER_HEIGHT if flying else 0.0

	if power == "escudo":
		bubble = Fx.bubble(1.1, Color(0.6, 0.8, 1.0))
		model.add_child(bubble)

	if not is_tower:
		shadow = _make_shadow()
		add_child(shadow)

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
	m.roughness = 0.6
	m.metallic_specular = 0.5
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.4
	m.clearcoat_enabled = true
	m.clearcoat = 0.25
	m.clearcoat_roughness = 0.2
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


func _sphere(parent: Node3D, r: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p


# Marcador simples para um personagem que ainda não tem modelo próprio.
func _build_placeholder(color: Color) -> void:
	_cyl(model, 0.35, 0.4, 1.0, Vector3(0.0, 0.8, 0.0), color)
	_sphere(model, 0.3, Vector3(0.0, 1.5, 0.0), color)
	label_height = 2.6 if flying else 1.9


# Personagem com modelo 3D (OBJ). A base do modelo fica em y = 0; voadores flutuam em hover_h.
func _build_model(def: Dictionary, color: Color) -> void:
	var mesh := load(str(def["model"])) as Mesh
	var s: float = float(def.get("model_scale", 1.0))
	var visual := Node3D.new()
	visual.rotation.y = deg_to_rad(float(def.get("model_yaw", 0.0)))
	model.add_child(visual)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3.ONE * s
	if not model_textures.is_empty():
		mi.material_override = _pbr_material()
	elif flap_amp > 0.0:
		mi.material_override = _flap_material(color, flap_amp, flap_speed)
	else:
		mi.material_override = _mat(color)
	visual.add_child(mi)
	model.position.y = hover_h if flying else 0.0
	has_model = true
	var top: float = mesh.get_aabb().end.y * s
	label_height = (hover_h if flying else 0.0) + top + 0.6


# Material PBR com as texturas do modelo: albedo, normal, rugosidade, metálico e oclusão.
func _pbr_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0) if team == 0 else Color(1.0, 0.55, 0.55)
	m.albedo_texture = load(str(model_textures["albedo"]))
	m.normal_enabled = true
	m.normal_texture = load(str(model_textures["normal"]))
	m.roughness_texture = load(str(model_textures["roughness"]))
	m.roughness = 1.0
	m.metallic_texture = load(str(model_textures["metallic"]))
	m.metallic = 1.0
	m.ao_enabled = true
	m.ao_texture = load(str(model_textures["ao"]))
	return m


func _flap_material(color: Color, amp: float, speed: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = FLAP_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("flap_amp", amp)
	mat.set_shader_parameter("flap_speed", speed)
	mat.set_shader_parameter("flap_phase", randf() * TAU)
	mat.set_shader_parameter("noise_tex", _noise_tex())
	return mat


func _build_tower(def: Dictionary) -> void:
	var king: bool = def.get("king", false)
	var s := 1.35 if king else 1.0
	if ResourceLoader.exists(TOWER_MODEL_PATH):
		_build_tower_model(king, s)
	else:
		_build_tower_procedural(def)


func _build_tower_procedural(def: Dictionary) -> void:
	var king: bool = def.get("king", false)
	var s := 1.35 if king else 1.0
	var stone := Color(0.82, 0.8, 0.74)
	var dark := Color(0.15, 0.15, 0.2)
	var roof := team_color

	_cyl(model, 1.05 * s, 1.15 * s, 1.0 * s, Vector3(0.0, 0.5 * s, 0.0), stone)
	_box(model, Vector3(1.3, 1.6, 1.3) * s, Vector3(0.0, 1.8 * s, 0.0), stone)
	for c in [Vector3(-0.55, 0, -0.55), Vector3(0.55, 0, -0.55), Vector3(0.55, 0, 0.55), Vector3(-0.55, 0, 0.55)]:
		_box(model, Vector3(0.3, 0.35, 0.3) * s, (c * s) + Vector3(0.0, 2.95 * s, 0.0), stone)
	_box(model, Vector3(0.3, 0.45, 0.05) * s, Vector3(0.0, 1.7 * s, 0.68 * s), dark)
	_cyl(model, 0.0, 0.95 * s, 1.0 * s, Vector3(0.0, 3.5 * s, 0.0), roof)
	_box(model, Vector3(0.05, 0.9, 0.05) * s, Vector3(0.0, 4.45 * s, 0.0), dark)
	flag_pivot = _pivot(model, Vector3(0.0, 4.8 * s, 0.0))
	_box(flag_pivot, Vector3(0.5, 0.3, 0.03) * s, Vector3(0.27 * s, 0.0, 0.0), roof)

	# Ponto de tiro: arqueiro (torre lateral) ou canhão (torre central) no topo.
	turret = _pivot(model, Vector3(0.0, 4.0 * s, 0.0))
	_add_shooter(king)
	label_height = 5.4 * s


func _build_tower_model(king: bool, s: float) -> void:
	var mesh := load(TOWER_MODEL_PATH) as Mesh
	var k: float = (TOWER_FOOTPRINT * s) / TOWER_MODEL_BASE
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3.ONE * k
	mi.position = Vector3(0.0, 0.0, -TOWER_MODEL_CENTER_Z * k)
	model.add_child(mi)

	# Topo da torre: arqueiro (lateral) ou canhão (central) e a bandeira do time.
	var top: float = TOWER_MODEL_TOP * k
	turret = _pivot(model, Vector3(0.0, top, 0.0))
	_add_shooter(king)

	flag_pivot = _pivot(model, Vector3(0.0, top + 0.6, 0.0))
	_box(flag_pivot, Vector3(0.5, 0.3, 0.03), Vector3(0.27, 0.0, 0.0), team_color)
	_box(model, Vector3(0.04, 0.6, 0.04), Vector3(0.0, top + 0.3, 0.0), Color(0.15, 0.15, 0.2))

	label_height = top + 1.2


# Arqueiro simples (torre lateral) ou canhão (torre central), montados no ponto de tiro.
func _add_shooter(king: bool) -> void:
	if king:
		barrel = _pivot(turret, Vector3(0.0, 0.15, 0.0))
		var b := _cyl(barrel, 0.22, 0.28, 1.4, Vector3(0.0, 0.0, 0.5), Color(0.15, 0.15, 0.2))
		b.rotation.x = PI / 2.0
	else:
		_box(turret, Vector3(0.3, 0.5, 0.25), Vector3(0.0, 0.25, 0.0), Color(0.35, 0.45, 0.3))
		_box(turret, Vector3(0.06, 0.8, 0.06), Vector3(0.0, 0.35, 0.3), Color(0.5, 0.35, 0.18))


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
		amt *= power_value
	if marked_t > 0.0:
		amt *= marked_mult
	hp -= amt
	hit_t = HIT_TIME

	# Renascer: volta uma vez com a porcentagem de vida configurada.
	if hp <= 0.0 and power == "renascer" and not revived:
		revived = true
		hp = max_hp * power_value
		Fx.burst(game, position, team_color, 6)

	# Poderes reativos, disparados ao receber dano.
	if hp > 0.0 and ability_t <= 0.0:
		if power == "escudo" and shield_t <= 0.0:
			shield_t = power_dur
			ability_t = power_cd
		elif power == "invisivel" and hp < max_hp * power_value and invis_t <= 0.0:
			invis_t = power_dur
			ability_t = power_cd

	_refresh_label()
	if hp <= 0.0:
		alive = false
		dying_t = DEATH_TIME
		fall_h = model.position.y
		fall_v = 0.0
		label.visible = false
		Fx.burst(game, position, team_color, 10)


# Empurrão físico: o impacto afasta o personagem de quem bateu. Torres e unidades paradas não se movem.
func push(origin: Vector3, strength: float) -> void:
	if is_tower or speed <= 0.0 or not alive:
		return
	var dir := Vector3(position.x - origin.x, 0.0, position.z - origin.z)
	if dir.length() < 0.01:
		return
	knock += dir.normalized() * strength * float(Balance.motion()["knock_force"])


# Aplica dano de um ataque deste personagem e registra o resultado.
func deal_damage(victim, amount: float) -> void:
	if not is_instance_valid(victim) or not victim.alive:
		return
	var amt: float = amount * (tower_mult if victim.is_tower else 1.0)
	victim.take_damage(amt)
	total_damage += amt
	fighting = true
	if not victim.alive and power == "furia":
		furia_t = power_dur


# ---------------------------------------------------------------- Lógica

func _process(delta: float) -> void:
	if game == null:
		return

	if is_tower:
		_animate_tower(delta)

	if not alive:
		if dying_t > 0.0:
			dying_t -= delta
			_animate_death(delta)
		return

	if not game.started or game.game_over:
		if not is_tower:
			_animate_char(delta, 0.0, false)
		return

	cooldown -= delta
	ability_t -= delta
	shield_t -= delta
	invis_t -= delta
	furia_t -= delta
	marked_t -= delta
	disabled_t -= delta
	if disabled_t > 0.0:
		vel = Vector3.ZERO
		if not is_tower:
			_animate_char(delta, 0.0, false)
		return

	if fighting:
		fight_time += delta
	_update_tier()

	var target = _find_target()
	_auto_powers(target)
	has_aim = target != null and is_tower

	var want := Vector3.ZERO
	if target != null:
		var to := _flat_to(target)
		var dist := to.length()
		if dist > 0.01:
			facing = to.normalized()

		# Começa o ataque quando o alvo está no alcance e o cooldown terminou.
		if dist <= attack_range + target.radius and cooldown <= 0.0 and damage > 0.0 and not strike_pending:
			_start_attack(target)

		# Persegue o alvo até a distância de parada. Anda mais devagar enquanto ataca.
		if not is_tower and speed > 0.0 and dist > _stop_distance(target):
			var spd := speed
			if furia_t > 0.0:
				spd *= furia_mult()
			if strike_pending or attack_t > 0.0:
				spd *= attack_move
			want = _steer(to.normalized()) * spd

	# Movimento suave: acelera devagar e freia com mais força ao mudar de direção.
	if not is_tower:
		_move(want, delta)

	# Empurrão físico do impacto, freado pelo atrito.
	if not is_tower and knock.length_squared() > 0.0001:
		position += knock * delta
		knock = knock.move_toward(Vector3.ZERO, float(Balance.motion()["knock_friction"]) * delta)
		_clamp_to_arena()

	# Golpe acontece depois da preparação.
	if strike_pending:
		windup_t -= delta
		if windup_t <= 0.0:
			strike_pending = false
			_resolve_strike(strike_target)

	if is_tower:
		if recoil_t > 0.0:
			recoil_t -= delta
	else:
		_separate()
		var now_speed := Vector2(vel.x, vel.z).length()
		if now_speed > 0.05:
			facing = Vector3(vel.x, 0.0, vel.z).normalized()
		_face(facing, delta)
		var running := furia_t > 0.0 or speed >= 3.0
		_animate_char(delta, now_speed, running)
		if flying:
			exhaust_t -= delta
			if exhaust_t <= 0.0:
				exhaust_t = EXHAUST_INTERVAL
				Fx.burst(game, position + Vector3(0.0, 0.3, 0.0), Color(0.85, 0.85, 0.9), 1)


# Aceleração e desaceleração controladas pelo arquivo de balanceamento.
func _move(want: Vector3, delta: float) -> void:
	var m := Balance.motion()
	var accel: float = m["accel"]
	var decel: float = m["decel"]
	var aligned := vel.length() < 0.01 or want.length() < 0.01 or want.normalized().dot(vel.normalized()) > 0.5
	var rate := decel
	if want.length() > vel.length() and aligned:
		rate = accel
	vel = vel.move_toward(want, rate * delta)
	moved = vel.length() > 0.05
	if moved:
		position += vel * delta
		_clamp_to_arena()


func furia_mult() -> float:
	return power_value if power == "furia" else 1.0


func _stop_distance(target) -> float:
	if proj_speed > 0.0:
		return target.radius + attack_range * 0.9
	return target.radius + attack_range * 0.75


func _start_attack(target) -> void:
	cooldown = cd
	fighting = true
	attack_t = ATTACK_ANIM_TIME
	strike_pending = true
	windup_t = windup
	strike_target = target


# Resolve o golpe no momento certo, aplicando a área de dano correta.
func _resolve_strike(target) -> void:
	if not alive or game.game_over:
		return
	# O alvo pode ter morrido durante a preparação do golpe.
	if target != null and (not is_instance_valid(target) or not target.alive):
		target = null
	match attack_type:
		"single":
			if proj_speed > 0.0:
				if target != null:
					_launch(target, "single", proj_style, proj_arc)
			elif target != null and _flat_dist(target) <= attack_range + target.radius + 0.3:
				Fx.slash(game, position, facing, team_color, 0.8)
				deal_damage(target, damage)
		"circle":
			Fx.ring(game, position, Color(0.7, 0.7, 0.7), area)
			Fx.burst(game, position, Color(0.6, 0.6, 0.6), 8)
			for c in game.combatants:
				if c.alive and c.team != team and c.invis_t <= 0.0 and _flat_dist(c) <= area + c.radius:
					if not (c.flying and not _can_hit_air()):
						deal_damage(c, damage)
		"arc":
			Fx.slash(game, position, facing, team_color, 2.0)
			for c in game.combatants:
				if not c.alive or c.team == team or c.invis_t > 0.0:
					continue
				if c.flying and not _can_hit_air():
					continue
				if _flat_dist(c) > attack_range + c.radius:
					continue
				var dir := _flat_to(c)
				if dir.length() < 0.01:
					continue
				if facing.dot(dir.normalized()) >= cos(arc_half):
					deal_damage(c, damage)
		"explosion":
			if proj_speed > 0.0 and target != null:
				_launch(target, "explosion", proj_style)
			elif target != null:
				var point: Vector3 = target.position
				Fx.ring(game, point, team_color, area)
				for c in game.combatants:
					if c.alive and c.team != team and c.invis_t <= 0.0:
						var d := Vector2(c.position.x, c.position.z).distance_to(Vector2(point.x, point.z))
						if d <= area + c.radius:
							deal_damage(c, damage)
		"arrow":
			# Flecha física da torre lateral: arco, dano no alvo.
			if target != null:
				_launch(target, "single", "arrow", 0.8)
		"cannon":
			# Canhão da torre central: recuo, fumaça e explosão em área no ponto de impacto.
			if target != null:
				recoil_t = 0.5
				Fx.burst(game, _muzzle(), Color(0.45, 0.45, 0.45), 8)
				_launch(target, "explosion", "cannonball", 1.6)
		_:
			pass


# Cria um projétil. Se houver torre inimiga no caminho, ela recebe o tiro.
func _launch(target, mode: String, style: String = "orb", arc: float = 0.0) -> void:
	var aim = target
	var blocker = _find_blocker(position, target)
	if blocker != null:
		aim = blocker
	var p = ProjectileScript.new()
	p.style = style
	game.add_child(p)
	p.setup(game, self, team, _muzzle(), aim, proj_speed, mode, area, damage, team_color, arc)
	if style == "fireball":
		Fx.burst(game, _muzzle(), Color(1.0, 0.6, 0.2), 10)
	elif style == "cannonball" and not is_tower:
		Fx.burst(game, _muzzle(), Color(0.45, 0.45, 0.45), 8)


# Ponto de onde sai o tiro: arco/canhão no topo da torre, ou o peito do personagem.
func _muzzle() -> Vector3:
	if is_tower and turret != null:
		var fwd := Vector3(sin(turret.rotation.y), 0.0, cos(turret.rotation.y))
		return turret.global_position + fwd * 0.7
	if mouth != Vector3.ZERO:
		var fwd := Vector3(facing.x, 0.0, facing.z).normalized()
		return position + Vector3(0.0, model.position.y + mouth.y, 0.0) + fwd * mouth.z
	return position + Vector3(0.0, 1.0, 0.0)


# Procura uma torre inimiga entre o atirador e o alvo.
func _find_blocker(from: Vector3, target):
	var best = null
	var best_t := INF
	var a := Vector2(from.x, from.z)
	var b := Vector2(target.position.x, target.position.z)
	for c in game.combatants:
		if not c.alive or c.team == team or not c.is_tower or c == target:
			continue
		var p := Vector2(c.position.x, c.position.z)
		if _seg_dist(p, a, b) <= c.radius:
			var t := a.distance_to(p)
			if t < best_t:
				best_t = t
				best = c
	return best


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


# Raridade sobe com o DPS (dano total dividido pelo tempo de combate).
func _update_tier() -> void:
	if not fighting or is_tower or not rarity_on:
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
			if ability_t <= 0.0:
				var hit := false
				for c in game.combatants:
					if c.alive and c.team != team and _flat_dist(c) <= power_radius:
						c.disabled_t = power_dur
						hit = true
				if hit:
					Fx.bolt(game, position, Color(0.4, 0.8, 1.0))
					ability_t = power_cd
		"cura":
			if ability_t <= 0.0 and hp < max_hp * power_trigger:
				heal(max_hp * power_value)
				Fx.burst(game, position, Color(0.4, 1.0, 0.5), 6)
				for c in game.combatants:
					if c != self and c.alive and c.team == team and not c.is_tower and _flat_dist(c) <= power_radius:
						c.heal(c.max_hp * 0.15)
						Fx.burst(game, c.position, Color(0.4, 1.0, 0.5), 4)
				ability_t = power_cd
		"rastreador":
			if ability_t <= 0.0:
				var seen := false
				for c in game.combatants:
					if c.alive and c.team != team and not c.is_tower and _flat_dist(c) <= power_radius:
						c.marked_t = power_dur
						c.marked_mult = power_value
						seen = true
				if seen:
					ability_t = power_cd
		"disparada":
			if ability_t <= 0.0 and target != null and not target.is_tower:
				var to := _flat_to(target)
				var dist := to.length()
				var step := minf(power_value, dist - target.radius - attack_range)
				if step > 0.5:
					Fx.burst(game, position, Color(0.8, 0.9, 1.0), 6)
					position += to.normalized() * step
					_clamp_to_arena()
					ability_t = power_cd
					jump_t = power_dur
		_:
			pass


# Escolhe o alvo. Personagens priorizam inimigos próximos; quando não há nenhum,
# travam numa torre inimiga e só trocam quando ela cair (se tower_lock estiver ligado).
func _find_target():
	# Unidades paradas (canhão) têm regra própria: não perseguem nem travam em torres.
	if speed <= 0.0 and not is_tower:
		return _find_stationary_target()

	# 1) Já travado numa torre: não troca por personagens.
	if locked_tower != null:
		if is_instance_valid(locked_tower) and locked_tower.alive:
			return locked_tower
		locked_tower = null

	# 2) Inimigos próximos. Torres só miram personagens.
	var best = null
	var best_d := INF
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

	# 3) Torres não se movem: sem inimigo por perto, não têm alvo.
	if speed <= 0.0:
		return null

	# 4) Sem inimigos por perto: avança para a torre inimiga mais próxima.
	var tower = null
	var tower_d := INF
	for c in game.combatants:
		if not c.alive or c.team == team or not c.is_tower:
			continue
		var d2 := _flat_dist(c)
		if d2 < tower_d:
			tower = c
			tower_d = d2
	if tower != null and tower_lock:
		locked_tower = tower
	return tower


# Unidade parada (canhão): não persegue. Mira no alcance e mantém o alvo até ele morrer
# ou sair do alcance. Só troca quando aparece um alvo de prioridade maior
# (personagem antes de torre).
func _find_stationary_target():
	var cur = fixed_target
	var cur_ok: bool = cur != null and is_instance_valid(cur) and cur.alive and cur.invis_t <= 0.0 and _flat_dist(cur) <= attack_range + cur.radius
	var best = null
	var best_d := INF
	for c in game.combatants:
		if c == self or not c.alive or c.team == team or c.invis_t > 0.0:
			continue
		if c.flying and not _can_hit_air():
			continue
		var d := _flat_dist(c)
		if d > attack_range + c.radius:
			continue
		if best == null or _threat_rank(c) > _threat_rank(best) or (_threat_rank(c) == _threat_rank(best) and d < best_d):
			best = c
			best_d = d
	if cur_ok:
		if best != null and _threat_rank(best) > _threat_rank(cur):
			fixed_target = best
			return best
		return cur
	fixed_target = best
	return best


# Personagens têm prioridade sobre torres.
func _threat_rank(c) -> int:
	return 0 if c.is_tower else 1


func _can_hit_air() -> bool:
	return anti_air or is_tower or flying


# Direção para frente, desviando de torres que estiverem no caminho.
func _steer(dir: Vector3) -> Vector3:
	var out := dir
	if flying:
		return out.normalized()
	for c in game.combatants:
		if not c.alive or not c.is_tower or c == locked_tower:
			continue
		var tv := Vector2(position.x - c.position.x, position.z - c.position.z)
		var d := tv.length()
		var avoid: float = c.radius + radius + 1.0
		if d < avoid and d > 0.01:
			out += Vector3(tv.x, 0.0, tv.y) / d * ((avoid - d) / avoid) * 1.2
	if out.length() < 0.001:
		return dir
	return out.normalized()


# Não atravessa outros personagens nem torres. Voadores só se separam de voadores.
func _separate() -> void:
	# Unidades paradas (canhão) não são empurradas: ficam no lugar.
	if speed <= 0.0:
		return
	var push := Vector3.ZERO
	for c in game.combatants:
		if c == self or not c.alive:
			continue
		if c.is_tower:
			if flying:
				continue
			var tv := Vector3(position.x - c.position.x, 0.0, position.z - c.position.z)
			var min_t: float = radius + c.radius
			var lt := tv.length()
			if lt < min_t:
				if lt < 0.001:
					tv = Vector3(1.0, 0.0, 0.0)
					lt = 1.0
				push += tv / lt * (min_t - lt)
			continue
		if flying != c.flying:
			continue
		var diff := Vector3(position.x - c.position.x, 0.0, position.z - c.position.z)
		var min_d: float = radius + c.radius
		var len := diff.length()
		if len < min_d:
			if len < 0.001:
				diff = Vector3(randf() - 0.5, 0.0, randf() - 0.5)
				len = maxf(diff.length(), 0.001)
			push += diff / len * (min_d - len) * 0.5
	position += push
	_clamp_to_arena()


func _clamp_to_arena() -> void:
	position.x = clamp(position.x, -6.8, 6.8)
	position.z = clamp(position.z, -10.8, 10.8)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.001:
		return
	var want := atan2(dir.x, dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, want, minf(1.0, delta * 12.0))


func _flat_to(c) -> Vector3:
	return Vector3(c.position.x - position.x, 0.0, c.position.z - position.z)


func _flat_dist(c) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(c.position.x, c.position.z))


# ---------------------------------------------------------------- Animação

# Animação genérica de personagem: balanço no ritmo da velocidade real, voo e pulo.
func _animate_char(delta: float, now_speed: float, running: bool) -> void:
	anim_t += delta
	attack_t = maxf(0.0, attack_t - delta)
	jump_t = maxf(0.0, jump_t - delta)
	hit_t = maxf(0.0, hit_t - delta)

	var bob := 0.0
	if now_speed > 0.05:
		walk_phase += delta * now_speed * 3.4
		bob = absf(sin(walk_phase)) * clampf(now_speed * 0.04, 0.0, 0.08)
		if running:
			bob *= 1.3
	elif not flying:
		bob = sin(anim_t * 2.0) * 0.01

	var hover := hover_h if flying else 0.0
	if flying:
		hover += sin(anim_t * 3.0) * 0.12
	var arc := 0.0
	if jump_t > 0.0:
		arc = sin(PI * clampf(1.0 - jump_t / power_dur, 0.0, 1.0)) * 0.6
	model.position.y = hover + bob + arc
	_update_shadow()

	# Escudo e cor de marcado (Rastreador)
	if bubble != null:
		bubble.visible = shield_t > 0.0
	label.modulate = Color(1.0, 0.35, 0.35) if marked_t > 0.0 else TIER_COLORS[tier]

	_apply_hit_scale()


func _animate_tower(delta: float) -> void:
	anim_t += delta
	hit_t = maxf(0.0, hit_t - delta)
	if flag_pivot:
		flag_pivot.rotation.y = sin(anim_t * 2.5) * 0.35
	# Arqueiro/canhão gira para o inimigo e volta ao descanso quando não há alvo.
	if turret != null:
		var want := 0.0
		if has_aim:
			want = atan2(facing.x, facing.z)
		turret.rotation.y = lerp_angle(turret.rotation.y, want, minf(1.0, delta * 6.0))
	if barrel != null:
		barrel.position.z = -0.35 * maxf(0.0, recoil_t / 0.5)
	_apply_hit_scale()


# Leve "amassado" ao receber dano.
func _apply_hit_scale() -> void:
	if hit_t > 0.0:
		var k := hit_t / HIT_TIME
		model.scale = Vector3(1.0 + 0.12 * k, 1.0 - 0.15 * k, 1.0 + 0.12 * k)
	else:
		model.scale = Vector3.ONE


func _animate_death(delta: float) -> void:
	var p := 1.0 - dying_t / DEATH_TIME
	if is_tower:
		model.rotation.z = p * 0.5
		model.position.y = -p * 0.8
	elif flying:
		# Voador caindo: gravidade real e um quique no chão.
		var g: float = float(Balance.motion()["gravity"])
		fall_v -= g * delta
		fall_h += fall_v * delta
		if fall_h <= 0.0:
			fall_h = 0.0
			if absf(fall_v) > 2.0:
				fall_v = -fall_v * float(Balance.motion()["bounce"])
				Fx.burst(game, position, Color(0.6, 0.55, 0.5), 8)
			else:
				fall_v = 0.0
		model.position.y = fall_h
		model.rotation.z = p * PI * 0.6
	else:
		model.rotation.z = p * PI / 2.0
		model.position.y = -p * 0.3
	# Desaparecimento: a figura encolhe e some no final
	model.scale = Vector3.ONE * maxf(0.05, 1.0 - p * 0.7)
	_update_shadow()


# Sombra de contato: disco escuro e suave no chão. Encolhe conforme o personagem sobe.
func _make_shadow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var size := radius * 2.6
	pm.size = Vector2(size, size)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _shadow_tex()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.02, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _update_shadow() -> void:
	if shadow == null:
		return
	var h := maxf(0.0, model.position.y)
	shadow.scale = Vector3.ONE * clampf(1.0 - h * 0.12, 0.35, 1.0)
	shadow.visible = alive or dying_t > 0.0


static func _shadow_tex() -> Texture2D:
	if shadow_cache == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.0, 0.0, 0.0, 0.6))
		g.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		shadow_cache = gt
	return shadow_cache


# Ruído procedural (compartilhado) para variar a cor e o brilho da superfície.
static func _noise_tex() -> Texture2D:
	if noise_cache == null:
		var fn := FastNoiseLite.new()
		fn.frequency = 0.04
		var nt := NoiseTexture2D.new()
		nt.noise = fn
		nt.width = 256
		nt.height = 256
		nt.seamless = true
		noise_cache = nt
	return noise_cache
