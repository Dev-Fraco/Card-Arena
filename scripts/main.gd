extends Node3D
## Card Arena - protótipo. Arena 3D com câmera fixa, elixir por tempo e IA.

const UnitScript = preload("res://scripts/unit.gd")

const ARENA_X := 6.8
const ARENA_Z := 10.8
const MATCH_TIME := 180.0
const ELIXIR_MAX := 10.0
const ELIXIR_SECONDS := 2.8   # 1 de elixir a cada 2.8 segundos
const HAND_SIZE := 4
const START_ELIXIR := 5.0

# Deck do jogador (6 cartas). A IA usa o mesmo conjunto.
var DECK_IDS = ["guerreiro", "arqueira", "gigante", "bola_fogo", "canhao", "fabrica"]

var DEFS = {
	"guerreiro": {
		"name": "Guerreiro", "kind": "unit", "cost": 3,
		"hp": 120, "dmg": 14, "cd": 1.2, "range": 1.2, "speed": 1.6, "aggro": 3.5,
		"radius": 0.45, "shape": "capsule", "color": Color(0.25, 0.55, 1.0),
		"desc": "Corpo a corpo equilibrado",
	},
	"arqueira": {
		"name": "Arqueira", "kind": "unit", "cost": 3,
		"hp": 60, "dmg": 9, "cd": 1.0, "range": 4.5, "speed": 1.3, "aggro": 5.5,
		"radius": 0.4, "shape": "capsule", "color": Color(0.4, 0.85, 0.4),
		"desc": "Ataca de longe, mas é frágil",
	},
	"gigante": {
		"name": "Gigante", "kind": "unit", "cost": 5,
		"hp": 350, "dmg": 18, "cd": 1.8, "range": 1.3, "speed": 0.9, "aggro": 3.0,
		"radius": 0.7, "shape": "box", "color": Color(0.7, 0.5, 0.3),
		"desc": "Muita vida, anda devagar",
	},
	"bola_fogo": {
		"name": "Bola de Fogo", "kind": "spell", "cost": 4,
		"dmg": 60, "splash": 2.2, "color": Color(1.0, 0.5, 0.1),
		"desc": "Dano em área, atinge torres também",
	},
	"canhao": {
		"name": "Canhão", "kind": "building", "cost": 3,
		"hp": 150, "dmg": 12, "cd": 1.0, "range": 6.0, "aggro": 6.0,
		"radius": 0.7, "shape": "cylinder", "color": Color(0.45, 0.45, 0.5),
		"desc": "Atira em tropas próximas",
	},
	"fabrica": {
		"name": "Fábrica de Goblins", "kind": "building", "cost": 5,
		"hp": 200, "dmg": 0, "cd": 1.0, "range": 0.0, "aggro": 0.0,
		"radius": 0.9, "shape": "factory", "color": Color(0.8, 0.4, 0.8),
		"spawn": "goblin", "spawn_interval": 4.0,
		"desc": "Gera goblins a cada 4 segundos",
	},
	# Unidades que não estão no deck
	"goblin": {
		"name": "Goblin", "kind": "unit",
		"hp": 45, "dmg": 8, "cd": 0.8, "range": 1.0, "speed": 2.2, "aggro": 3.5,
		"radius": 0.3, "shape": "small", "color": Color(0.5, 0.9, 0.2),
	},
	# Torres (3 por lado: 2 princesas e 1 rei)
	"torre": {
		"name": "Torre", "kind": "tower",
		"hp": 800, "dmg": 30, "cd": 0.9, "range": 5.5, "aggro": 5.5,
		"radius": 0.9, "shape": "tower", "color": Color(0.92, 0.92, 0.97),
	},
	"rei": {
		"name": "Torre do Rei", "kind": "tower", "king": true,
		"hp": 1400, "dmg": 35, "cd": 1.0, "range": 6.0, "aggro": 6.0,
		"radius": 1.2, "shape": "king", "color": Color(0.95, 0.8, 0.3),
	},
}

var combatants: Array = []
var player_elixir := START_ELIXIR
var enemy_elixir := START_ELIXIR
var time_left := MATCH_TIME
var game_over := false
var selected := ""
var player_hand: Array = []
var player_queue: Array = []
var ai_timer := 2.0
var msg_time := 0.0

var camera: Camera3D
var timer_label: Label
var msg_label: Label
var elixir_label: Label
var elixir_bar: ProgressBar
var next_label: Label
var card_buttons: Array = []
var result_panel: PanelContainer
var result_label: Label


func _ready() -> void:
	randomize()
	_build_arena()
	_build_towers()
	_build_ui()

	var deck: Array = DECK_IDS.duplicate()
	deck.shuffle()
	player_hand = deck.slice(0, HAND_SIZE)
	player_queue = deck.slice(HAND_SIZE)
	_refresh_ui()


func _process(delta: float) -> void:
	_cleanup()

	if msg_time > 0.0:
		msg_time -= delta
		if msg_time <= 0.0:
			msg_label.text = ""

	if game_over:
		return

	player_elixir = min(ELIXIR_MAX, player_elixir + delta / ELIXIR_SECONDS)
	enemy_elixir = min(ELIXIR_MAX, enemy_elixir + delta / ELIXIR_SECONDS)
	time_left = max(0.0, time_left - delta)

	ai_timer -= delta
	if ai_timer <= 0.0:
		ai_timer = randf_range(1.5, 3.0)
		_ai_play()

	_check_end()
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if game_over:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit = _screen_to_arena(event.position)
		if hit != null:
			_try_place(hit)


# ---------------------------------------------------------------- Arena

func _build_arena() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0.0, 19.0, 15.0)
	camera.fov = 50.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.0, -1.0), Vector3.UP)
	camera.current = true

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.85, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.9)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	_add_box(Vector3(0.0, -0.1, 0.0), Vector3(2.0 * ARENA_X + 0.6, 0.2, 2.0 * ARENA_Z + 0.6), Color(0.5, 0.82, 0.4))
	# Rio no meio da arena
	_add_box(Vector3(0.0, 0.03, 0.0), Vector3(2.0 * ARENA_X, 0.06, 1.4), Color(0.35, 0.65, 0.95))


func _build_towers() -> void:
	for team in [0, 1]:
		var s := 1.0 if team == 0 else -1.0
		spawn_unit("torre", team, Vector3(-4.0, 0.0, 8.0 * s))
		spawn_unit("torre", team, Vector3(4.0, 0.0, 8.0 * s))
		spawn_unit("rei", team, Vector3(0.0, 0.0, 10.2 * s))


func _add_box(pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


# ---------------------------------------------------------------- Jogo

func spawn_unit(id: String, team: int, pos: Vector3) -> void:
	if game_over:
		return
	var def: Dictionary = DEFS[id]
	var u = UnitScript.new()
	add_child(u)
	u.setup(id, def, team, pos, self)
	combatants.append(u)


func _spawn_card(id: String, team: int, pos: Vector3) -> void:
	var def: Dictionary = DEFS[id]
	if def["kind"] == "spell":
		_cast_spell(team, pos, float(def["splash"]), float(def["dmg"]))
	else:
		spawn_unit(id, team, pos)


func _cast_spell(team: int, pos: Vector3, radius: float, dmg: float) -> void:
	for c in combatants.duplicate():
		if c.alive and c.team != team:
			if Vector2(c.position.x, c.position.z).distance_to(Vector2(pos.x, pos.z)) <= radius:
				c.take_damage(dmg)

	# Efeito visual: esfera que encolhe e some.
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.5, 0.1)
	mi.material_override = mat
	mi.position = Vector3(pos.x, 0.3, pos.z)
	mi.scale = Vector3.ONE * radius
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 0.1, 0.35)
	tw.tween_callback(mi.queue_free)


func _try_place(pos: Vector3) -> void:
	if selected == "":
		_show_msg("Escolha uma carta primeiro")
		return
	var def: Dictionary = DEFS[selected]
	var cost := float(def["cost"])
	if player_elixir < cost:
		_show_msg("Elixir insuficiente")
		return
	var is_spell: bool = def["kind"] == "spell"
	if not is_spell and pos.z < 0.8:
		_show_msg("Coloque no seu lado da arena")
		return

	var id := selected
	var place := Vector3(clamp(pos.x, -ARENA_X, ARENA_X), 0.0, clamp(pos.z, -ARENA_Z, ARENA_Z))
	player_elixir -= cost
	_spawn_card(id, 0, place)

	# Ciclo do deck: a carta usada vai para o fim da fila e a próxima entra na mão.
	var idx := player_hand.find(id)
	player_queue.append(id)
	player_hand[idx] = player_queue.pop_front()
	selected = ""
	_refresh_ui()


func _ai_play() -> void:
	var options: Array = []
	for id in DECK_IDS:
		if enemy_elixir >= float(DEFS[id]["cost"]):
			options.append(id)
	if options.is_empty():
		return

	var id: String = options.pick_random()
	var def: Dictionary = DEFS[id]
	var pos := Vector3.ZERO
	if def["kind"] == "spell":
		# Feitiço da IA mira em uma unidade do jogador, se houver.
		var targets := combatants.filter(func(c): return c.alive and c.team == 0 and not c.is_tower)
		if targets.size() > 0:
			pos = targets.pick_random().position
		else:
			pos = Vector3(randf_range(-ARENA_X, ARENA_X), 0.0, randf_range(0.5, ARENA_Z))
	else:
		var lane: float = [-4.0, 4.0].pick_random()
		pos = Vector3(lane + randf_range(-0.8, 0.8), 0.0, randf_range(-ARENA_Z, -0.8))

	enemy_elixir -= float(def["cost"])
	_spawn_card(id, 1, pos)


func _screen_to_arena(p: Vector2):
	var origin: Vector3 = camera.project_ray_origin(p)
	var dir: Vector3 = camera.project_ray_normal(p)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	if hit == null:
		return null
	return Vector3(hit.x, 0.0, hit.z)


func _cleanup() -> void:
	var still_alive: Array = []
	for c in combatants:
		if c.alive:
			still_alive.append(c)
		else:
			c.queue_free()
	combatants = still_alive


func _count_towers(team: int, king_only: bool) -> int:
	var n := 0
	for c in combatants:
		if c.team == team and c.is_tower and (not king_only or c.is_king):
			n += 1
	return n


func _tower_hp(team: int) -> float:
	var total := 0.0
	for c in combatants:
		if c.team == team and c.is_tower:
			total += c.hp
	return total


func _check_end() -> void:
	if _count_towers(0, true) == 0:
		_end("Derrota")
	elif _count_towers(1, true) == 0:
		_end("Vitória")
	elif time_left <= 0.0:
		var mine := _tower_hp(0)
		var theirs := _tower_hp(1)
		if mine > theirs:
			_end("Vitória")
		elif mine < theirs:
			_end("Derrota")
		else:
			_end("Empate")


func _end(text: String) -> void:
	game_over = true
	selected = ""
	result_label.text = text
	result_panel.visible = true


# ---------------------------------------------------------------- Interface

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	timer_label = Label.new()
	timer_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	timer_label.offset_top = 30.0
	timer_label.offset_bottom = 90.0
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 44)
	layer.add_child(timer_label)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 16.0
	box.offset_right = -16.0
	box.offset_top = -330.0
	box.offset_bottom = -24.0
	box.add_theme_constant_override("separation", 10)
	layer.add_child(box)

	msg_label = Label.new()
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(msg_label)

	elixir_label = Label.new()
	box.add_child(elixir_label)

	elixir_bar = ProgressBar.new()
	elixir_bar.min_value = 0.0
	elixir_bar.max_value = ELIXIR_MAX
	elixir_bar.show_percentage = false
	elixir_bar.custom_minimum_size = Vector2(0.0, 28.0)
	box.add_child(elixir_bar)

	next_label = Label.new()
	box.add_child(next_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for i in range(HAND_SIZE):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, 110.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_card_pressed.bind(i))
		row.add_child(btn)
		card_buttons.append(btn)

	result_panel = PanelContainer.new()
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.offset_left = -220.0
	result_panel.offset_right = 220.0
	result_panel.offset_top = -150.0
	result_panel.offset_bottom = 150.0
	result_panel.visible = false
	layer.add_child(result_panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	result_panel.add_child(v)

	result_label = Label.new()
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.add_theme_font_size_override("font_size", 56)
	v.add_child(result_label)

	var again := Button.new()
	again.text = "Jogar de novo"
	again.custom_minimum_size = Vector2(0.0, 90.0)
	again.pressed.connect(func(): get_tree().reload_current_scene())
	v.add_child(again)


func _on_card_pressed(i: int) -> void:
	if game_over:
		return
	var id: String = player_hand[i]
	selected = "" if selected == id else id
	_refresh_ui()


func _show_msg(text: String) -> void:
	msg_label.text = text
	msg_time = 1.5


func _refresh_ui() -> void:
	var secs := int(ceil(time_left))
	timer_label.text = "%d:%02d" % [secs / 60, secs % 60]

	elixir_bar.value = player_elixir
	elixir_label.text = "Elixir: %d" % int(player_elixir)
	var nxt: Dictionary = DEFS[player_queue[0]]
	next_label.text = "Próxima: %s" % nxt["name"]

	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		var id: String = player_hand[i]
		var def: Dictionary = DEFS[id]
		btn.text = "%s\nCusto %d" % [def["name"], int(def["cost"])]
		var affordable: bool = player_elixir >= float(def["cost"])
		if selected == id:
			btn.modulate = Color(1.0, 0.95, 0.4)
		elif affordable:
			btn.modulate = Color.WHITE
		else:
			btn.modulate = Color(0.6, 0.6, 0.6)
