extends Node3D
## Visual da partida: desenha o que a BattleSim decide, recebe toques e mostra o HUD.
## Toda a regra fica na simulação; aqui só há desenho e entrada do jogador.

const PLAYER_COLOR := Color(0.2, 0.5, 1.0)
const ENEMY_COLOR := Color(0.9, 0.25, 0.2)
const TOWER_MODEL := "res://assets/models/towers/castle/scene.gltf"
const TOWER_SCALE := 0.6

var sim: BattleSim
var ai: EnemyAI
var selected_card: String = ""
var _nodes: Dictionary = {}
var _cam: Camera3D
var _hand_buttons: Array[Button] = []
var _elixir_bar: ProgressBar
var _elixir_label: Label
var _timer_label: Label
var _result_panel: PanelContainer
var _result_title: Label
var _result_detail: Label
var _rewards_applied := false
var _sfx: Sfx


func _ready() -> void:
	_cam = $Camera
	var hd := ArenaLayout.half_depth()
	_cam.position = Vector3(0, 22.0, hd + 6.0)
	_cam.look_at(Vector3.ZERO, Vector3.UP)
	$Arena.build()
	var state := SaveSystem.load_state()
	var player_deck: Array[String] = []
	for id in state["deck"]:
		player_deck.append(str(id))
	sim = BattleSim.new(player_deck, BattleSettings.enemy_deck())
	ai = EnemyAI.new(BattleSettings.difficulty, int(Time.get_ticks_usec() % 100000), BattleSim.ENEMY)
	_sfx = Sfx.new()
	add_child(_sfx)
	Engine.max_fps = 60
	_build_hud()


func _process(delta: float) -> void:
	if sim.winner == BattleSim.ONGOING:
		ai.update(sim, delta)
		sim.step(delta)
	_handle_events(sim.drain_events())
	_sync_nodes()
	_update_hud()
	if sim.winner != BattleSim.ONGOING and not _rewards_applied:
		_finish_battle()


func _unhandled_input(event: InputEvent) -> void:
	if selected_card == "" or sim.winner != BattleSim.ONGOING:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_deploy_at(mb.position)
		get_viewport().set_input_as_handled()


func _handle_events(events: Array[Dictionary]) -> void:
	for ev in events:
		var kind := str(ev["type"])
		if kind == "deploy":
			var c := PLAYER_COLOR if int(ev["side"]) == BattleSim.PLAYER else ENEMY_COLOR
			_ring(ev["pos"], c, 1.2, 0.35)
			_sfx.play("deploy")
		elif kind == "shot":
			_bolt(ev["from"], ev["to"])
			_sfx.play("shot")
			var victim: Node3D = _nodes.get(ev["target"], null)
			if victim != null:
				_pop(victim)
			_sfx.play("hit")
		elif kind == "spell" or kind == "blast":
			_ring(ev["pos"], Color(1.0, 0.6, 0.2), float(ev["radius"]), 0.4)
			_sfx.play("spell")
		elif kind == "death":
			_ring(ev["pos"], Color(0.25, 0.25, 0.25), 0.8, 0.5)
		elif kind == "tower_down":
			_ring(ev["pos"], Color(1.0, 0.85, 0.3), 3.0, 0.8)
			_sfx.play("tower")


func _ring(pos: Vector3, color: Color, radius: float, duration: float) -> void:
	var mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.05
	mi.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = Vector3(pos.x, 0.05, pos.z)
	mi.scale = Vector3(0.2, 1.0, 0.2)
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), duration)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.tween_callback(mi.queue_free)


func _bolt(from: Vector3, to: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.15
	sph.height = 0.3
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.3)
	mi.material_override = mat
	mi.position = Vector3(from.x, 1.0, from.z)
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "position", Vector3(to.x, 1.0, to.z), 0.18)
	tw.tween_callback(mi.queue_free)


func _pop(node: Node3D) -> void:
	node.scale = Vector3.ONE * 1.25
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3.ONE, 0.12)


func _deploy_at(screen_pos: Vector2) -> void:
	var origin := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return
	var t := -origin.y / dir.y
	if t < 0.0:
		return
	var point := origin + dir * t
	point.y = 0.0
	if sim.play_card(BattleSim.PLAYER, selected_card, point):
		selected_card = ""


func _on_card_pressed(index: int) -> void:
	var deck: Deck = sim.decks[BattleSim.PLAYER]
	if index >= deck.hand.size():
		return
	var id := str(deck.hand[index])
	selected_card = "" if selected_card == id else id


func _on_continue_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _sync_nodes() -> void:
	for key in _nodes.keys():
		var gone: Entity = key
		if not gone.alive:
			_nodes[key].queue_free()
			_nodes.erase(key)
	for e in sim.entities:
		if not e.alive:
			continue
		if not _nodes.has(e):
			_nodes[e] = _make_node(e)
		var node: Node3D = _nodes[e]
		var y := 1.4 if e.flying else 0.0
		node.position = Vector3(e.pos.x, y, e.pos.z)
		var label: Label3D = node.get_node("Label")
		label.text = str(int(ceil(e.hp)))


func _make_node(e: Entity) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PLAYER_COLOR if e.side == BattleSim.PLAYER else ENEMY_COLOR
	mat.roughness = 0.6
	var top := 2.0
	if e.is_tower:
		var packed := load(TOWER_MODEL) as PackedScene
		if packed != null:
			var model := packed.instantiate() as Node3D
			model.scale = Vector3.ONE * TOWER_SCALE
			root.add_child(model)
			var base := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 1.1
			disc.bottom_radius = 1.1
			disc.height = 0.08
			base.mesh = disc
			var base_mat := StandardMaterial3D.new()
			base_mat.albedo_color = mat.albedo_color
			base.material_override = base_mat
			base.position.y = 0.04
			root.add_child(base)
			top = 2.2
		else:
			var box := BoxMesh.new()
			box.size = Vector3(1.4, 2.0, 1.4)
			mi.mesh = box
			mi.position.y = 1.0
			top = 2.4
	elif e.flying:
		var sph := SphereMesh.new()
		sph.radius = e.radius
		sph.height = e.radius * 2.0
		mi.mesh = sph
		top = e.radius + 0.8
	else:
		var cap := CapsuleMesh.new()
		cap.radius = e.radius
		cap.height = e.radius * 3.0
		mi.mesh = cap
		mi.position.y = cap.height * 0.5
		top = cap.height + 0.5
	mi.material_override = mat
	root.add_child(mi)
	var label := Label3D.new()
	label.name = "Label"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.012
	label.font_size = 48
	label.outline_size = 10
	label.position.y = top
	root.add_child(label)
	add_child(root)
	return root


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_timer_label = Label.new()
	_timer_label.position = Vector2(24, 24)
	_timer_label.add_theme_font_size_override("font_size", 40)
	root.add_child(_timer_label)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 20.0
	bottom.offset_right = -20.0
	bottom.offset_top = -330.0
	bottom.offset_bottom = -20.0
	bottom.add_theme_constant_override("separation", 14)
	root.add_child(bottom)

	_elixir_label = Label.new()
	_elixir_label.add_theme_font_size_override("font_size", 30)
	bottom.add_child(_elixir_label)
	_elixir_bar = ProgressBar.new()
	_elixir_bar.max_value = float(Balance.section("elixir").get("max", 10))
	_elixir_bar.show_percentage = false
	_elixir_bar.custom_minimum_size = Vector2(0, 36)
	bottom.add_child(_elixir_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bottom.add_child(row)
	for i in range(4):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 140)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_card_pressed.bind(i))
		row.add_child(b)
		_hand_buttons.append(b)

	_result_panel = PanelContainer.new()
	_result_panel.set_anchors_preset(Control.PRESET_CENTER)
	_result_panel.custom_minimum_size = Vector2(560, 0)
	_result_panel.visible = false
	root.add_child(_result_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	_result_panel.add_child(box)
	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 60)
	box.add_child(_result_title)
	_result_detail = Label.new()
	_result_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_detail.add_theme_font_size_override("font_size", 28)
	box.add_child(_result_detail)
	var cont := Button.new()
	cont.text = "Continuar"
	cont.custom_minimum_size = Vector2(0, 120)
	cont.pressed.connect(_on_continue_pressed)
	box.add_child(cont)


func _update_hud() -> void:
	var deck: Deck = sim.decks[BattleSim.PLAYER]
	var meter: ElixirMeter = sim.elixir[BattleSim.PLAYER]
	_elixir_bar.value = meter.amount
	_elixir_label.text = "Elixir %d / %d" % [int(meter.amount), int(_elixir_bar.max_value)]
	if selected_card != "" and not deck.hand.has(selected_card):
		selected_card = ""
	for i in range(_hand_buttons.size()):
		var b := _hand_buttons[i]
		if i < deck.hand.size():
			var card_id := str(deck.hand[i])
			var card: Dictionary = CardDB.get_card(card_id)
			var cost := int(card.get("elixir", 0))
			b.visible = true
			b.text = "%s\n%d elixir" % [str(card.get("name", card_id)), cost]
			b.disabled = sim.winner != BattleSim.ONGOING or not meter.can_pay(cost)
			b.modulate = Color(1, 1, 0.5) if selected_card == card_id else Color.WHITE
		else:
			b.visible = false
	var clock := sim.clock
	var total := clock.regular_seconds + clock.overtime_seconds
	var left := maxf(0.0, total - clock.elapsed)
	var mins := int(left) / 60
	var secs := int(left) % 60
	var prefix := "Prorrogação  " if clock.phase == BattleClock.Phase.OVERTIME else "Tempo  "
	_timer_label.text = "%s%d:%02d" % [prefix, mins, secs]


func _finish_battle() -> void:
	_rewards_applied = true
	var reward := BattleRewards.for_result(sim.winner, BattleSim.PLAYER)
	var state := SaveSystem.load_state()
	BattleRewards.apply(state, reward)
	if sim.winner == BattleSim.PLAYER:
		Chests.add(state, "bronze", Time.get_unix_time_from_system())
	SaveSystem.save_state(state)
	_sfx.play("win" if sim.winner == BattleSim.PLAYER else "lose")
	if sim.winner == BattleSim.PLAYER:
		_result_title.text = "Vitória"
	elif sim.winner == BattleSim.DRAW:
		_result_title.text = "Empate"
	else:
		_result_title.text = "Derrota"
	var t := int(reward.get("trophies", 0))
	var sign := "+" if t >= 0 else ""
	_result_detail.text = "%s\n%s%d troféus  •  +%d ouro" % [sim.end_reason.capitalize(), sign, t, int(reward.get("gold", 0))]
	_result_panel.visible = true
