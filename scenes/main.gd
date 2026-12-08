extends Control
## Etap 0: scena testowa, sprawdza że build webowy działa (klik, dotyk, klawiatura).

var _cuts := 0
var _plants := 0
var _info: Label


func _ready() -> void:
	var title := Label.new()
	title.text = "Balcony Rush – etap 0"
	title.add_theme_font_size_override("font_size", 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -500
	title.offset_right = 500
	title.offset_top = 60
	add_child(title)

	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 40)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.set_anchors_preset(Control.PRESET_CENTER)
	_info.offset_left = -500
	_info.offset_right = 500
	_info.offset_top = -60
	_info.offset_bottom = 60
	add_child(_info)

	_add_button("PRZYTNIJ", Control.PRESET_BOTTOM_LEFT, Vector2(28, -178), _on_cut)
	_add_button("DALEJ", Control.PRESET_BOTTOM_RIGHT, Vector2(-318, -178), _on_next)
	_refresh()


func _add_button(text: String, preset: Control.LayoutPreset, offset: Vector2, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 40)
	b.set_anchors_preset(preset)
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + 290
	b.offset_bottom = offset.y + 150
	b.button_down.connect(cb)
	add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_J:
			_on_cut()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_K:
			_on_next()


func _on_cut() -> void:
	_cuts += 1
	_refresh()


func _on_next() -> void:
	_plants += 1
	_cuts = 0
	_refresh()


func _refresh() -> void:
	_info.text = "Cięcia: %d   |   Rośliny: %d" % [_cuts, _plants]
