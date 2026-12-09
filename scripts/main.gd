extends Node3D
## Card Arena - arena 3D com câmera fixa, elixir por tempo e IA.
## Atributos de cada personagem ficam em scripts/balance.gd.

const UnitScript = preload("res://scripts/unit.gd")

const ARENA_X := 6.8
const ARENA_Z := 10.8
const MATCH_TIME := 180.0
const ELIXIR_MAX := 10.0
const ELIXIR_SECONDS := 2.8   # 1 de elixir a cada 2.8 segundos
const HAND_SIZE := 4
const DECK_SIZE := 6
const START_ELIXIR := 5.0

# Pool de 8 personagens. Cada jogador escolhe 6 antes da partida.
# Personagens cadastrados. Vazio até os novos modelos serem enviados.
var POOL: Array = ["esqueleto", "dragao", "canhao"]
var DEFS = Balance.defs()

var started := false
var combatants: Array = []
var dying: Array = []
var player_picks: Array = []
var player_hand: Array = []
var player_queue: Array = []
var ai_deck: Array = []
var player_elixir := START_ELIXIR
var enemy_elixir := START_ELIXIR
var time_left := MATCH_TIME
var game_over := false
var selected := ""
var ai_timer := 2.0
var msg_time := 0.0

var camera: Camera3D
var timer_label: Label
var msg_label: Label
var elixir_label: Label
var elixir_bar: ProgressBar
var next_label: Label
var card_buttons: Array = []
var pick_panel: PanelContainer
var pick_count_label: Label
var start_button: Button
var result_panel: PanelContainer
var result_label: Label
var home: HomeMenu


func _ready() -> void:
	randomize()
	_build_arena()
	_build_towers()
	_build_ui()
	_refresh_ui()


func _process(delta: float) -> void:
	_cleanup()

	if msg_time > 0.0:
		msg_time -= delta
		if msg_time <= 0.0:
			msg_label.text = ""

	if not started or game_over:
		_refresh_ui()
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
	if not started or game_over:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit = _screen_to_arena(event.position)
		if hit != null:
			_try_place(hit)


# ---------------------------------------------------------------- Arena

func _build_arena() -> void:
	# Câmera fixa, mais alta e inclinada. Mantém a largura fixa para caber em celular em pé.
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 48.0
	camera.position = Vector3(0.0, 20.0, 12.0)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.0, 0.5), Vector3.UP)
	camera.current = true

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.85, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.9)
	# Cor de cinema (ACES) e névoa leve de profundidade.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.85, 0.95)
	env.fog_density = 0.003
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Terreno, rio, pontes, caminhos, bases, árvores e pólen (scripts/arena_decor.gd)
	ArenaDecor.build(self, ARENA_X, ARENA_Z)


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

# Invoca o grupo do personagem (spawn_count) lado a lado, centrado no ponto escolhido.
func spawn_group(id: String, team: int, center: Vector3) -> void:
	var def: Dictionary = DEFS[id]
	var n := int(def.get("spawn_count", 1))
	var gap := float(def.get("spawn_spacing", 0.0))
	for i in range(n):
		var x := center.x + (float(i) - float(n - 1) * 0.5) * gap
		spawn_unit(id, team, Vector3(clamp(x, -ARENA_X, ARENA_X), 0.0, center.z))


func spawn_unit(id: String, team: int, pos: Vector3) -> void:
	if game_over:
		return
	var def: Dictionary = DEFS[id]
	var u = UnitScript.new()
	add_child(u)
	u.setup(id, def, team, pos, self)
	combatants.append(u)


func _try_place(pos: Vector3) -> void:
	if selected == "":
		_show_msg("Escolha uma carta primeiro")
		return
	var def: Dictionary = DEFS[selected]
	var cost := float(def["cost"])
	if player_elixir < cost:
		_show_msg("Elixir insuficiente")
		return
	if pos.z < 0.8:
		_show_msg("Coloque no seu lado da arena")
		return

	var id := selected
	var place := Vector3(clamp(pos.x, -ARENA_X, ARENA_X), 0.0, clamp(pos.z, 0.8, ARENA_Z))
	player_elixir -= cost
	spawn_group(id, 0, place)

	# Ciclo do deck: a carta usada vai para o fim da fila e a próxima entra na mão.
	var idx := player_hand.find(id)
	player_queue.append(id)
	player_hand[idx] = player_queue.pop_front()
	selected = ""
	_refresh_ui()


func _ai_play() -> void:
	var options: Array = []
	for id in ai_deck:
		if enemy_elixir >= float(DEFS[id]["cost"]):
			options.append(id)
	if options.is_empty():
		return

	var id: String = options.pick_random()
	var def: Dictionary = DEFS[id]
	var lane: float = [-4.0, 4.0].pick_random()
	var pos := Vector3(lane + randf_range(-0.8, 0.8), 0.0, randf_range(-ARENA_Z, -0.8))
	enemy_elixir -= float(def["cost"])
	spawn_group(id, 1, pos)


func _screen_to_arena(p: Vector2):
	var origin: Vector3 = camera.project_ray_origin(p)
	var dir: Vector3 = camera.project_ray_normal(p)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	if hit == null:
		return null
	return Vector3(hit.x, 0.0, hit.z)


func _cleanup() -> void:
	# Unidades mortas saem da lista de combate, mas ficam na cena até a animação de queda acabar.
	var still_alive: Array = []
	for c in combatants:
		if c.alive:
			still_alive.append(c)
		else:
			dying.append(c)
	combatants = still_alive

	var still_dying: Array = []
	for c in dying:
		if c.dying_t > 0.0:
			still_dying.append(c)
		elif not c.is_tower:
			# Torres destruídas ficam na arena como ruína; só personagens são removidos.
			c.queue_free()
	dying = still_dying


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

	_build_pick_panel(layer)
	pick_panel.visible = false

	# Tela inicial (scripts/home_menu.gd): BATALHAR abre a escolha dos personagens.
	home = HomeMenu.new()
	layer.add_child(home)
	home.battle_pressed.connect(_open_pick)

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


# Tela inicial: o jogador escolhe 6 dos 8 personagens.
func _build_pick_panel(layer: CanvasLayer) -> void:
	pick_panel = PanelContainer.new()
	pick_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pick_panel.offset_left = 14.0
	pick_panel.offset_right = -14.0
	pick_panel.offset_top = 14.0
	pick_panel.offset_bottom = -14.0
	layer.add_child(pick_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pick_panel.add_child(v)

	var title := Label.new()
	title.text = "Escolha 6 personagens"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	v.add_child(title)

	pick_count_label = Label.new()
	pick_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick_count_label.text = "0/%d escolhidos" % _deck_size()
	v.add_child(pick_count_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)

	if POOL.is_empty():
		grid.add_child(_stat_label("Nenhum personagem cadastrado ainda."))
	for id in POOL:
		var btn := _make_card(id)
		btn.pressed.connect(_on_pick.bind(id, btn))
		grid.add_child(btn)

	start_button = Button.new()
	start_button.text = "Começar"
	start_button.custom_minimum_size = Vector2(0.0, 90.0)
	start_button.disabled = _deck_size() != 0
	start_button.pressed.connect(_on_start)
	v.add_child(start_button)

	var back := Button.new()
	back.text = "Voltar"
	back.custom_minimum_size = Vector2(0.0, 70.0)
	back.pressed.connect(_close_pick)
	v.add_child(back)


func _open_pick() -> void:
	home.visible = false
	pick_panel.visible = true


func _close_pick() -> void:
	# A seleção fica guardada: as cartas continuam marcadas ao voltar.
	pick_panel.visible = false
	home.visible = true


# Carta de escolha: retrato 3D do personagem, nome e os dois valores de dano.
func _make_card(id: String) -> Button:
	var def: Dictionary = DEFS[id]
	var btn := Button.new()
	btn.toggle_mode = true
	btn.text = ""
	btn.custom_minimum_size = Vector2(300.0, 380.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	btn.add_child(v)

	var pic := TextureRect.new()
	pic.texture = _portrait(id)
	pic.custom_minimum_size = Vector2(0.0, 240.0)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)

	var name_label := _stat_label(str(def["name"]))
	name_label.add_theme_font_size_override("font_size", 28)
	v.add_child(name_label)

	var dmg_units := int(def["damage"])
	var dmg_tower := int(round(float(def["damage"]) * float(def.get("tower_mult", 1.0))))
	v.add_child(_stat_label("Dano em personagens: %d" % dmg_units))
	v.add_child(_stat_label("Dano em torres: %d" % dmg_tower))
	return btn


func _stat_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 20)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# Renderiza o personagem uma vez numa imagem fixa, usada como foto da carta.
func _portrait(id: String) -> Texture2D:
	var vp := SubViewport.new()
	vp.size = Vector2i(360, 260)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)

	var flying: bool = DEFS[id].get("flying", false)
	var look_y := 1.8 if flying else 1.2
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.position = Vector3(0.0, look_y, float(DEFS[id].get("portrait_dist", 5.2)))
	vp.add_child(cam)
	cam.current = true
	cam.look_at(Vector3(0.0, look_y - 0.2, 0.0), Vector3.UP)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 30.0, 0.0)
	vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	# Sem jogo ativo, o personagem só fica parado (não entra em combate).
	var u = UnitScript.new()
	vp.add_child(u)
	u.setup(id, DEFS[id], 0, Vector3.ZERO, null)
	u.label.visible = false
	return vp.get_texture()


func _on_pick(id: String, btn: Button) -> void:
	if btn.button_pressed:
		if player_picks.size() >= DECK_SIZE:
			btn.button_pressed = false
			return
		player_picks.append(id)
	else:
		player_picks.erase(id)
	pick_count_label.text = "%d/%d escolhidos" % [player_picks.size(), _deck_size()]
	btn.modulate = Color(1.0, 0.92, 0.5) if btn.button_pressed else Color.WHITE
	start_button.disabled = player_picks.size() != _deck_size()


# Custo sem casas decimais quando inteiro (3), com uma casa quando não (2.5).
func _fmt_cost(c) -> String:
	var f := float(c)
	if is_equal_approx(f, floorf(f)):
		return "%d" % int(f)
	return "%.1f" % f


# Quantos personagens o jogador precisa escolher (até 6, conforme o que estiver cadastrado).
func _deck_size() -> int:
	return mini(DECK_SIZE, POOL.size())


func _on_start() -> void:
	if player_picks.size() != _deck_size():
		return
	started = true
	pick_panel.visible = false

	var deck: Array = player_picks.duplicate()
	deck.shuffle()
	player_hand = deck.slice(0, HAND_SIZE)
	player_queue = deck.slice(HAND_SIZE)

	var ai: Array = POOL.duplicate()
	ai.shuffle()
	ai_deck = ai.slice(0, DECK_SIZE)
	_refresh_ui()


func _on_card_pressed(i: int) -> void:
	if not started or game_over:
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

	if not started:
		return

	elixir_bar.value = player_elixir
	elixir_label.text = "Elixir: %d" % int(player_elixir)
	if player_queue.size() > 0:
		var nxt: Dictionary = DEFS[player_queue[0]]
		next_label.text = "Próxima: %s" % nxt["name"]

	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		btn.visible = i < player_hand.size()
		if i >= player_hand.size():
			continue
		var id: String = player_hand[i]
		var def: Dictionary = DEFS[id]
		btn.text = "%s\nCusto %s" % [def["name"], _fmt_cost(def["cost"])]
		var affordable: bool = player_elixir >= float(def["cost"])
		if selected == id:
			btn.modulate = Color(1.0, 0.95, 0.4)
		elif affordable:
			btn.modulate = Color.WHITE
		else:
			btn.modulate = Color(0.6, 0.6, 0.6)
