class_name HomeMenu
extends Control
## Tela inicial: a imagem de referência (assets/home/home_bg.jpg) é o fundo,
## e os botões dela recebem áreas tocáveis invisíveis por cima.
## Os números da imagem (moedas, troféus, baús) são só visuais: ainda não há
## sistema de economia ligado ao jogo.

signal battle_pressed

var msg_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := TextureRect.new()
	bg.texture = preload("res://assets/home/home_bg.jpg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Áreas tocáveis, em frações da imagem (756 x 1344 px).
	_hotspot(0.2685, 0.6049, 0.7315, 0.6944, func(): battle_pressed.emit())   # BATALHAR
	_hotspot(0.0, 0.9196, 0.3307, 1.0, func(): _show_soon())                  # LOJA
	_hotspot(0.3307, 0.9196, 0.6653, 1.0, func(): battle_pressed.emit())      # Batalhar (barra)
	_hotspot(0.6653, 0.9196, 1.0, 1.0, func(): _show_soon())                  # CARTAS
	_hotspot(0.903, 0.0387, 0.972, 0.0744, func(): _show_soon())              # configurações

	msg_label = Label.new()
	msg_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	msg_label.anchor_top = 0.86
	msg_label.anchor_bottom = 0.9
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_font_size_override("font_size", 24)
	msg_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1))
	msg_label.add_theme_constant_override("outline_size", 6)
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(msg_label)


# Botão invisível sobre uma região da imagem.
func _hotspot(x0: float, y0: float, x1: float, y1: float, action: Callable) -> void:
	var b := Button.new()
	b.anchor_left = x0
	b.anchor_top = y0
	b.anchor_right = x1
	b.anchor_bottom = y1
	b.offset_left = 0.0
	b.offset_top = 0.0
	b.offset_right = 0.0
	b.offset_bottom = 0.0
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, empty)
	b.pressed.connect(action)
	add_child(b)


func _show_soon() -> void:
	msg_label.text = "Em breve"
	get_tree().create_timer(1.5).timeout.connect(func(): msg_label.text = "")
