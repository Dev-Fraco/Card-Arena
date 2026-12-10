extends Control
## Coleção: mostra as cartas, nível, cópias e permite evoluir quando há cópias e ouro.

var _list: VBoxContainer
var _status: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 24.0
	root.offset_right = -24.0
	root.offset_top = 24.0
	root.offset_bottom = -24.0
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	var title := Label.new()
	title.text = "Coleção"
	title.add_theme_font_size_override("font_size", 48)
	root.add_child(title)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 26)
	root.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_list)

	var back := Button.new()
	back.text = "Voltar"
	back.custom_minimum_size = Vector2(0, 110)
	back.pressed.connect(_on_back_pressed)
	root.add_child(back)
	_refresh()


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var state := SaveSystem.load_state()
	var cards: Dictionary = state["cards"]
	for id in CardDB.all_ids():
		var card := CardDB.get_card(id)
		var entry: Dictionary = cards.get(id, {"unlocked": false, "level": 1, "copies": 0})
		var unlocked := bool(entry.get("unlocked", false))
		var level := int(entry.get("level", 1))
		var row := VBoxContainer.new()
		_list.add_child(row)
		var name_label := Label.new()
		name_label.add_theme_font_size_override("font_size", 30)
		name_label.text = "%s  •  %s  •  custo %d" % [str(card.get("name", id)), CardDB.rarity_name(str(card.get("rarity", ""))), int(card.get("elixir", 0))]
		row.add_child(name_label)
		var info := Label.new()
		if not unlocked:
			info.text = "Bloqueada: %d de 1 cópia" % int(entry.get("copies", 0))
		else:
			var stats := CardProgression.stats_at(id, level)
			info.text = "Nível %d/%d  •  Vida %d  •  Dano %d  •  Cópias %d" % [
				level, CardProgression.max_level(), int(stats["hp"]), int(stats["damage"]), int(entry.get("copies", 0))]
		row.add_child(info)
		if unlocked and level < CardProgression.max_level():
			var cost := CardProgression.upgrade_cost(level)
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 90)
			b.text = "Evoluir: %d cópias e %d ouro" % [int(cost["copies"]), int(cost["gold"])]
			b.disabled = not CardProgression.can_upgrade(state, id)
			b.pressed.connect(_on_upgrade_pressed.bind(id))
			row.add_child(b)
		elif unlocked:
			var maxed := Label.new()
			maxed.text = "Nível máximo"
			row.add_child(maxed)


func _on_upgrade_pressed(card_id: String) -> void:
	var state := SaveSystem.load_state()
	if CardProgression.upgrade(state, card_id):
		SaveSystem.save_state(state)
		_status.text = "%s evoluiu para o nível %d" % [str(CardDB.get_card(card_id).get("name", card_id)), int(state["cards"][card_id]["level"])]
	else:
		_status.text = "Faltam cópias ou ouro"
	_refresh()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
