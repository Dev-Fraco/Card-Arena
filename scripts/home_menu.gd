class_name HomeMenu
extends Control
## Tela inicial. Layout inspirado na referência: topo com jogador e moedas,
## banner da arena, emblema, botão BATALHAR, baús e barra inferior.
## Moedas, gemas, troféus e baús são valores de exemplo: ainda não há sistema
## de economia ligado ao jogo.

signal battle_pressed

const BG := Color(0.1, 0.15, 0.22)
const PANEL := Color(0.16, 0.22, 0.32)
const PANEL_EDGE := Color(0.32, 0.4, 0.52)
const GOLD := Color(0.98, 0.72, 0.18)
const GOLD_EDGE := Color(0.62, 0.42, 0.08)
const BLUE := Color(0.2, 0.45, 0.85)
const BLUE_EDGE := Color(0.95, 0.75, 0.3)

var msg_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16.0
	col.offset_right = -16.0
	col.offset_top = 24.0
	col.offset_bottom = -16.0
	col.add_theme_constant_override("separation", 14)
	add_child(col)

	col.add_child(_top_bar())
	col.add_child(_arena_banner())

	var space_top := Control.new()
	space_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(space_top)

	var emblem := Emblem.new()
	emblem.custom_minimum_size = Vector2(0.0, 340.0)
	col.add_child(emblem)

	var space_mid := Control.new()
	space_mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(space_mid)

	col.add_child(_battle_button())
	col.add_child(_chests())

	msg_label = Label.new()
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_font_size_override("font_size", 20)
	col.add_child(msg_label)

	col.add_child(_bottom_nav())


# ---------------------------------------------------------------- Partes da tela

func _top_bar() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	# Avatar com nível
	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = Vector2(72.0, 72.0)
	avatar.add_theme_stylebox_override("panel", _style(PANEL, 36, BLUE_EDGE, 3))
	var lvl := Label.new()
	lvl.text = "10"
	lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvl.add_theme_font_size_override("font_size", 22)
	avatar.add_child(lvl)
	row.add_child(avatar)

	# Nome e experiência
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	var name_l := Label.new()
	name_l.text = "JOGADOR"
	name_l.add_theme_font_size_override("font_size", 20)
	info.add_child(name_l)
	var exp_bar := ProgressBar.new()
	exp_bar.min_value = 0.0
	exp_bar.max_value = 20000.0
	exp_bar.value = 12450.0
	exp_bar.show_percentage = false
	exp_bar.custom_minimum_size = Vector2(0.0, 16.0)
	info.add_child(exp_bar)
	var exp_l := Label.new()
	exp_l.text = "12.450 / 20.000 EXP"
	exp_l.add_theme_font_size_override("font_size", 14)
	info.add_child(exp_l)
	row.add_child(info)

	# Moedas e gemas
	row.add_child(_pill("15.200", GOLD))
	row.add_child(_pill("350", Color(0.3, 0.8, 0.35)))

	var cfg := Button.new()
	cfg.text = "CFG"
	cfg.custom_minimum_size = Vector2(64.0, 52.0)
	cfg.pressed.connect(func(): _show_soon())
	row.add_child(cfg)
	return row


func _arena_banner() -> Control:
	var banner := PanelContainer.new()
	banner.custom_minimum_size = Vector2(0.0, 96.0)
	banner.add_theme_stylebox_override("panel", _style(BLUE, 14, BLUE_EDGE, 4))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	banner.add_child(row)

	var trophies := Label.new()
	trophies.text = "2.450"
	trophies.add_theme_font_size_override("font_size", 26)
	trophies.add_theme_color_override("font_color", GOLD)
	row.add_child(trophies)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var arena := Label.new()
	arena.text = "ARENA 5"
	arena.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arena.add_theme_font_size_override("font_size", 26)
	mid.add_child(arena)
	var prog := ProgressBar.new()
	prog.min_value = 0.0
	prog.max_value = 2600.0
	prog.value = 2450.0
	prog.show_percentage = false
	prog.custom_minimum_size = Vector2(0.0, 18.0)
	mid.add_child(prog)
	row.add_child(mid)

	for _i in range(2):
		var chest := ColorRect.new()
		chest.color = Color(0.55, 0.36, 0.18)
		chest.custom_minimum_size = Vector2(40.0, 40.0)
		row.add_child(chest)
	return banner


func _battle_button() -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0.0, 124.0)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, _style(GOLD, 18, GOLD_EDGE, 5))
	btn.text = ""
	btn.pressed.connect(func(): battle_pressed.emit())

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	v.add_child(_label("BATALHAR", 42, Color(1, 1, 1), true))
	v.add_child(_label("+30 / -25", 22, Color(1.0, 0.94, 0.7), true))
	return btn


func _chests() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_chest_slot("BAÚ DE PRATA", "ABRINDO: 01h 45m", Color(0.7, 0.72, 0.78)))
	row.add_child(_chest_slot("BAÚ DE OURO", "TOQUE PARA ABRIR", GOLD))
	row.add_child(_chest_slot("BAÚ COMUM", "BLOQUEADO", Color(0.5, 0.36, 0.22)))
	row.add_child(_chest_slot("ESPAÇO VAZIO", "", Color(0, 0, 0, 0)))
	return row


func _chest_slot(title: String, status: String, icon_color: Color) -> Control:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(0.0, 170.0)
	if icon_color.a > 0.0:
		box.add_theme_stylebox_override("panel", _style(PANEL, 14, PANEL_EDGE, 2))
	else:
		box.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0), 14, PANEL_EDGE, 2))

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)

	if icon_color.a > 0.0:
		var icon := ColorRect.new()
		icon.color = icon_color
		icon.custom_minimum_size = Vector2(70.0, 54.0)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(icon)
		v.add_child(_label(title, 16, Color(1, 1, 1), true))
		v.add_child(_label(status, 12, Color(0.75, 0.8, 0.88), true))
	else:
		v.add_child(_label("+", 48, Color(0.5, 0.56, 0.66), true))
		v.add_child(_label(title, 14, Color(0.5, 0.56, 0.66), true))
	return box


func _bottom_nav() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var loja := _nav_button("LOJA", false)
	loja.pressed.connect(func(): _show_soon())
	row.add_child(loja)
	var batalhar := _nav_button("BATALHAR", true)
	batalhar.pressed.connect(func(): battle_pressed.emit())
	row.add_child(batalhar)
	var cartas := _nav_button("CARTAS", false)
	cartas.pressed.connect(func(): _show_soon())
	row.add_child(cartas)
	return row


func _nav_button(text: String, active: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0.0, 84.0)
	b.add_theme_font_size_override("font_size", 20)
	var bg := GOLD if active else PANEL
	var edge := GOLD_EDGE if active else PANEL_EDGE
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, _style(bg, 12, edge, 3))
	return b


func _pill(text: String, color: Color) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(120.0, 46.0)
	p.add_theme_stylebox_override("panel", _style(PANEL, 22, color, 3))
	var l := _label(text, 22, Color(1, 1, 1), false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _show_soon() -> void:
	msg_label.text = "Em breve"
	get_tree().create_timer(1.5).timeout.connect(func(): msg_label.text = "")


# ---------------------------------------------------------------- Auxiliares

static func _style(bg: Color, radius: int, border: Color, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.set_border_width_all(border_w)
		sb.border_color = border
	return sb


static func _label(text: String, size: int, color: Color, center: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


# Emblema desenhado por código: escudo com duas espadas cruzadas, nome da arena e pedestal.
class Emblem extends Control:
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.42)
		# Pedestal e brilho atrás do escudo
		_ellipse(Vector2(c.x, size.y * 0.9), 170.0, 36.0, Color(0.22, 0.27, 0.34))
		_ellipse(Vector2(c.x, size.y * 0.87), 160.0, 28.0, Color(0.3, 0.36, 0.44))
		_ellipse(c + Vector2(0.0, -10.0), 150.0, 150.0, Color(0.5, 0.75, 1.0, 0.1))

		# Escudo: borda e interior
		var outer := PackedVector2Array([
			c + Vector2(-120.0, -140.0), c + Vector2(120.0, -140.0),
			c + Vector2(120.0, 10.0), c + Vector2(0.0, 150.0), c + Vector2(-120.0, 10.0)])
		draw_colored_polygon(outer, Color(0.66, 0.7, 0.78))
		var inner := PackedVector2Array()
		for p in outer:
			inner.append(c + (p - c) * 0.86)
		draw_colored_polygon(inner, Color(0.38, 0.43, 0.52))

		# Duas espadas cruzadas
		for dir in [1.0, -1.0]:
			var a := c + Vector2(-85.0 * dir, -85.0)
			var b := c + Vector2(85.0 * dir, 85.0)
			draw_line(a, b, Color(0.92, 0.94, 0.98), 14.0, true)
			var along := (b - a).normalized()
			var hilt := a + along * 46.0
			var perp := along.orthogonal()
			draw_line(hilt - perp * 34.0, hilt + perp * 34.0, Color(0.9, 0.72, 0.3), 12.0, true)

		# Nome da arena
		var font := ThemeDB.fallback_font
		var text_c := Color(1, 1, 1)
		var outline := Color(0.05, 0.07, 0.1)
		_text(font, c + Vector2(-140.0, 118.0), "BATTLE", 46, text_c, outline)
		_text(font, c + Vector2(-140.0, 172.0), "ARENA", 46, text_c, outline)

	func _text(font: Font, pos: Vector2, text: String, fsize: int, color: Color, outline: Color) -> void:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 280.0, fsize, 8, outline)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 280.0, fsize, color)

	func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(32):
			var t := TAU * float(i) / 32.0
			pts.append(center + Vector2(cos(t) * rx, sin(t) * ry))
		draw_colored_polygon(pts, color)
