extends Control
## Tela principal: progresso salvo, dificuldade, baús, coleção e entrada na batalha.

const LEVELS := ["easy", "normal", "hard"]
const LEVEL_NAMES := ["Fácil", "Normal", "Difícil"]

var status_label: Label
var _chests_box: VBoxContainer
var _chest_status: Label


func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 22)
	scroll.add_child(box)

	var title := Label.new()
	title.text = "Batalha de Cartas"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	box.add_child(title)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 28)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	var level_option := OptionButton.new()
	level_option.custom_minimum_size = Vector2(0, 100)
	for level_name in LEVEL_NAMES:
		level_option.add_item("Dificuldade: " + level_name)
	level_option.select(maxi(0, LEVELS.find(BattleSettings.difficulty)))
	level_option.item_selected.connect(_on_level_selected)
	box.add_child(level_option)

	var battle := Button.new()
	battle.text = "Batalha contra o adversário"
	battle.custom_minimum_size = Vector2(0, 120)
	battle.pressed.connect(_on_battle_pressed)
	box.add_child(battle)

	var collection := Button.new()
	collection.text = "Coleção e evolução"
	collection.custom_minimum_size = Vector2(0, 110)
	collection.pressed.connect(_on_collection_pressed)
	box.add_child(collection)

	var chests_title := Label.new()
	chests_title.text = "Baús"
	chests_title.add_theme_font_size_override("font_size", 34)
	box.add_child(chests_title)
	_chests_box = VBoxContainer.new()
	_chests_box.add_theme_constant_override("separation", 12)
	box.add_child(_chests_box)
	_chest_status = Label.new()
	_chest_status.add_theme_font_size_override("font_size", 24)
	box.add_child(_chest_status)

	var road := Button.new()
	road.text = "Trilha de troféus"
	road.custom_minimum_size = Vector2(0, 110)
	road.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/trophy_road.tscn"))
	box.add_child(road)

	var reset := Button.new()
	reset.text = "Apagar progresso (testes)"
	reset.custom_minimum_size = Vector2(0, 110)
	reset.pressed.connect(_on_reset_pressed)
	box.add_child(reset)

	var clock := Timer.new()
	clock.wait_time = 1.0
	clock.timeout.connect(_refresh_chests)
	add_child(clock)
	clock.start()
	_refresh()


func _refresh() -> void:
	var s := SaveSystem.load_state()
	var deck_names: Array[String] = []
	for id in s["deck"]:
		deck_names.append(str(CardDB.get_card(str(id)).get("name", id)))
	var arena := Arenas.for_trophies(int(s["trophies"]))
	status_label.text = "Nível %d  •  %s\nTroféus %d  •  Ouro %d\nBaralho: %s" % [
		int(s["player_level"]), str(arena.get("name", "")), int(s["trophies"]), int(s["gold"]),
		", ".join(deck_names)]
	_refresh_chests()


func _refresh_chests() -> void:
	var state := SaveSystem.load_state()
	var now := Time.get_unix_time_from_system()
	for child in _chests_box.get_children():
		child.queue_free()
	Chests.normalize(state)
	var list: Array = state["chests"]
	for i in range(list.size()):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 100)
		var slot: Variant = list[i]
		if slot == null:
			b.text = "Espaço %d: vazio" % (i + 1)
			b.disabled = true
		elif Chests.is_ready(state, i, now):
			b.text = "Espaço %d: %s pronto — abrir" % [i + 1, str(slot["type"]).capitalize()]
			b.pressed.connect(_on_chest_pressed.bind(i))
		else:
			var left := int(Chests.seconds_left(state, i, now))
			b.text = "Espaço %d: %s abre em %d:%02d" % [i + 1, str(slot["type"]).capitalize(), left / 60, left % 60]
			b.disabled = true
		_chests_box.add_child(b)


func _on_chest_pressed(index: int) -> void:
	var state := SaveSystem.load_state()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var result := Chests.open(state, index, Time.get_unix_time_from_system(), rng)
	if result.is_empty():
		return
	SaveSystem.save_state(state)
	_chest_status.text = "Baú aberto: +%d ouro, +%d cópias de %s" % [
		int(result["gold"]), int(result["copies"]), str(CardDB.get_card(str(result["card"])).get("name", result["card"]))]
	_refresh()


func _on_level_selected(index: int) -> void:
	BattleSettings.difficulty = LEVELS[index]


func _on_battle_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


func _on_collection_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/collection.tscn")


func _on_reset_pressed() -> void:
	SaveSystem.delete_save()
	_refresh()
