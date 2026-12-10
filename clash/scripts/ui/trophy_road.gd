extends Control
## Trilha de troféus: lista as arenas, marca a atual e as já conquistadas.

var _list: VBoxContainer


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
	title.text = "Trilha de troféus"
	title.add_theme_font_size_override("font_size", 48)
	root.add_child(title)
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
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn"))
	root.add_child(back)
	var state := SaveSystem.load_state()
	var current := Arenas.index_for(int(state["trophies"]))
	var list: Array = Balance.section("arenas").get("list", [])
	for i in range(list.size()):
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 30)
		var status := "Atual" if i == current else ("Conquistada" if i < current else "Bloqueada")
		label.text = "%s  •  a partir de %d troféus  •  %s" % [str(list[i].get("name", "")), int(list[i].get("min_trophies", 0)), status]
		_list.add_child(label)
