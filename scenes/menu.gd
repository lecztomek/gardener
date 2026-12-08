extends Node
## Menu główne. W tle ogrodnik sam pielęgnuje rośliny (scena gry w trybie demo).

const GAME_SCENE := "res://scenes/game.tscn"
const Game = preload("res://scenes/game.gd")
const VERSION := "etap 3.3 · próbka pixel art · M – wycisz"

var _title: Label
var _how: PanelContainer
var _buttons: Array[Button] = []
var _t := 0.0


func _ready() -> void:
	var game = load(GAME_SCENE).instantiate()
	game.demo = true
	add_child(game)

	var ui := CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.1, 0.12, 0.25, 0.55))
	grad.set_color(1, Color(0.1, 0.12, 0.25, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0.8, 0)
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	_title = _label("Balcony Rush", 92, Color("#FFF3D6"), 16)
	_place(_title, Control.PRESET_TOP_LEFT, 70, 70, 900, 190)
	_title.pivot_offset = Vector2(250, 60)
	root.add_child(_title)
	var tag := _label("Two buttons. Every second counts.\nA whole world to discover.", 28, Color("#FFE27A"), 8)
	_place(tag, Control.PRESET_TOP_LEFT, 76, 190, 900, 280)
	root.add_child(tag)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	_place(box, Control.PRESET_TOP_LEFT, 76, 280, 436, 700)
	root.add_child(box)
	_add_button(box, "GRAJ", Color("#E8573C"), _play.bind(false))
	_add_button(box, "GRAJ · PIXEL", Color("#8E5AC8"), _play.bind(true))
	_add_button(box, "JAK GRAĆ", Color("#3E9E5B"), _toggle_how)
	_add_button(box, Audio.music_label(), Color("#4F7FB8"), _toggle_music)

	var ver := _label(VERSION, 18, Color(1, 1, 1, 0.7), 4)
	_place(ver, Control.PRESET_BOTTOM_LEFT, 24, -40, 400, -12)
	root.add_child(ver)

	_how = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.97, 0.9, 0.97)
	sb.set_corner_radius_all(26)
	sb.set_content_margin_all(30)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 12
	_how.add_theme_stylebox_override("panel", sb)
	_place(_how, Control.PRESET_CENTER, -400, -250, 400, 250)
	var how_text := Label.new()
	how_text.add_theme_font_size_override("font_size", 24)
	how_text.add_theme_color_override("font_color", Color("#3B2A1A"))
	how_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how_text.text = """Jak grać

Ogrodnik sam przechodzi od rośliny do rośliny. Ty decydujesz, ile razy przyciąć.

PRZYTNIJ – strzałka w lewo (telefon: lewa połowa ekranu)
DALEJ – strzałka w prawo (telefon: prawa połowa ekranu)

Każdy gatunek wymaga stałej liczby cięć – nikt Ci jej nie powie, musisz ją zapamiętać. Gdy trafisz, roślina rozkwita. Jedno cięcie za dużo – roślina więdnie.

Idealne przycięcie dodaje czasu, błędy go zabierają. Combo daje bonus.

Esc / Enter – zamknij"""
	_how.add_child(how_text)
	_how.visible = false
	root.add_child(_how)

	_buttons[0].grab_focus()


func _add_button(box: VBoxContainer, text: String, color: Color, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 76)
	b.add_theme_font_size_override("font_size", 38)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", color.darkened(0.5))
	b.add_theme_constant_override("outline_size", 6)
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.set_corner_radius_all(28)
	normal.border_width_bottom = 8
	normal.border_color = color.darkened(0.3)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = color.lightened(0.1)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(4)
	focus.border_color = Color("#FFF3D6")
	focus.set_corner_radius_all(30)
	focus.set_expand_margin_all(6)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(cb)
	b.focus_entered.connect(_bounce.bind(b))
	b.pivot_offset = Vector2(180, 41)
	box.add_child(b)
	_buttons.append(b)


func _bounce(b: Control) -> void:
	b.scale = Vector2(1.08, 1.08)
	b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	_title.rotation = sin(_t * 1.3) * 0.015
	_title.scale = Vector2.ONE * (1.0 + sin(_t * 2.1) * 0.012)


func _unhandled_input(event: InputEvent) -> void:
	if _how.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		_toggle_how()
		get_viewport().set_input_as_handled()
	elif _how.visible and event is InputEventMouseButton and event.pressed:
		_toggle_how()


func _play(pixel: bool) -> void:
	Audio.play("click", 0.0)
	Game.pixel_mode = pixel
	get_tree().change_scene_to_file(GAME_SCENE)


func _toggle_music() -> void:
	Audio.toggle_music()
	_buttons[3].text = Audio.music_label()


func _toggle_how() -> void:
	Audio.play("click", 0.0)
	_how.visible = not _how.visible
	if _how.visible:
		_how.pivot_offset = _how.size * 0.5
		_how.scale = Vector2(0.85, 0.85)
		_how.create_tween().tween_property(_how, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for b in _buttons:
			b.focus_mode = Control.FOCUS_NONE
	else:
		for b in _buttons:
			b.focus_mode = Control.FOCUS_ALL
		_buttons[1].grab_focus()


func _label(text: String, size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.08, 0.9))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b
