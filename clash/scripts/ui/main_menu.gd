extends Control
## Tela principal (etapa 1): mostra o progresso salvo e permite apagá-lo para testes.

var status_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 24)
	add_child(box)

	var title := Label.new()
	title.text = "Batalha de Cartas"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	box.add_child(title)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 30)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	var arena_button := Button.new()
	arena_button.text = "Ver arena (prévia)"
	arena_button.custom_minimum_size = Vector2(0, 120)
	arena_button.pressed.connect(_on_arena_pressed)
	box.add_child(arena_button)

	var reset := Button.new()
	reset.text = "Apagar progresso (testes)"
	reset.custom_minimum_size = Vector2(0, 120)
	reset.pressed.connect(_on_reset_pressed)
	box.add_child(reset)
	_refresh()


func _refresh() -> void:
	var s := SaveSystem.load_state()
	var deck_names: Array[String] = []
	for id in s["deck"]:
		deck_names.append(str(CardDB.get_card(str(id)).get("name", id)))
	status_label.text = "Nível %d  •  Troféus %d\nOuro %d  •  Moedas %d\nBaralho: %s" % [
		int(s["player_level"]), int(s["trophies"]), int(s["gold"]), int(s["special_currency"]),
		", ".join(deck_names)]


func _on_reset_pressed() -> void:
	SaveSystem.delete_save()
	_refresh()


func _on_arena_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/battle.tscn")
