extends Control
## Ilustrowana mapa Rzymu: trasa przez dzielnice (poziomy). Gwiazdki odblokowują kolejne.
## ←/→ wybór, Enter – graj, Esc – menu. Dotyk: stuknij dzielnicę, potem GRAJ.

const JsonData = preload("res://scripts/core/json_data.gd")
const DrawUtil = preload("res://scripts/view/draw_util.gd")
const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const DESIGN := Vector2(1280, 720)

const PAPER := Color("#F0E0BE")
const INK := Color("#5B3A22")
const RIVER := Color("#8EC3D6")
const TERRA := Color("#C9573A")
const GREEN := Color("#3E9E5B")

var levels: Array = []
var species := {}
var sel := 0
var _t := 0.0
var _token := Vector2.ZERO  # pozycja ogrodnika na mapie (współrzędne projektu)
var _pop := {}  # indeks -> skala animacji odblokowania
var _busy := false
var _font: Font
var _play_btn: Button
var _back_btn: Button
var _info: Label
var _map_tex: Texture2D = preload("res://assets/map/rome.jpg")


func _ready() -> void:
	_font = ThemeDB.fallback_font
	levels = JsonData.load_dict("res://data/cities/rome.json").get("levels", [])
	species = JsonData.load_species()
	Audio.music("rome")
	sel = clampi(Progress.current, 0, levels.size() - 1)
	while sel > 0 and not Progress.is_unlocked(levels, sel):
		sel -= 1
	_token = _pos(sel)

	_play_btn = _button("GRAJ", TERRA)
	_place(_play_btn, Control.PRESET_TOP_RIGHT, -250, 168, -24, 240)
	_play_btn.pressed.connect(_play)
	add_child(_play_btn)
	_back_btn = _button("Menu", Color("#7A6A58"))
	_back_btn.add_theme_font_size_override("font_size", 24)
	_place(_back_btn, Control.PRESET_TOP_LEFT, 24, 20, 150, 74)
	_back_btn.pressed.connect(func(): get_tree().change_scene_to_file(MENU_SCENE))
	add_child(_back_btn)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 22)
	_info.add_theme_color_override("font_color", INK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var card := StyleBoxFlat.new()
	card.bg_color = Color(1.0, 0.96, 0.86, 0.93)
	card.set_corner_radius_all(18)
	card.set_content_margin_all(14)
	card.border_color = INK.lightened(0.2)
	card.set_border_width_all(2)
	card.shadow_color = Color(0, 0, 0, 0.2)
	card.shadow_size = 6
	_info.add_theme_stylebox_override("normal", card)
	_info.add_theme_font_size_override("font_size", 19)
	_place(_info, Control.PRESET_TOP_RIGHT, -430, 20, -24, 156)
	add_child(_info)
	_refresh()

	# animacja po wygranej: ogrodnik idzie do nowo odblokowanej dzielnicy
	var last: Dictionary = Progress.last
	Progress.last = {}
	if last.get("unlocked", false) and sel + 1 < levels.size() and int(last.get("level", -1)) == sel:
		_busy = true
		var to := sel + 1
		_pop[to] = 0.0
		var tw := create_tween()
		tw.tween_interval(0.5)
		tw.tween_callback(func(): Audio.play("bloom"))
		tw.tween_method(func(v: float): _pop[to] = v, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.2)
		tw.tween_callback(func(): Audio.play("jump"))
		tw.tween_property(self, "_token", _pos(to), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func():
			Audio.play("land")
			_pop.erase(to)
			_busy = false
			_select(to))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _pos(i: int) -> Vector2:
	var m: Array = levels[i].get("map", [640, 360])
	return Vector2(float(m[0]), float(m[1]))


## Mapa wypełnia cały ekran (przycięta na brzegach przy innych proporcjach).
func _scale() -> float:
	return maxf(size.x / DESIGN.x, size.y / DESIGN.y)


func _origin() -> Vector2:
	return (size - DESIGN * _scale()) * 0.5


func _select(i: int) -> void:
	if i < 0 or i >= levels.size() or _busy:
		return
	if not Progress.is_unlocked(levels, i):
		Audio.play("error", 0.0, -6.0)
		return
	if i != sel:
		Audio.play("click", 0.05, -4.0)
		sel = i
		var tw := create_tween()
		tw.tween_property(self, "_token", _pos(i), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_refresh()


func _refresh() -> void:
	var l: Dictionary = levels[sel]
	var obj: Dictionary = l.get("objective", {})
	var names := []
	for id in l.get("species", []):
		var sp: Dictionary = species.get(id, {})
		names.append("%s (%d)" % [sp.get("name", id), int(sp.get("cuts", 0))])
	_info.text = "%d. %s\nCel: %d idealnych · max błędów: %d\nRośliny (cięcia): %s" % [
		sel + 1, l.get("name", ""), int(obj.get("target", 0)), int(obj.get("max_errors", 0)), ", ".join(names)]


func _play() -> void:
	if _busy:
		return
	Progress.current = sel
	Progress.save()
	Audio.play("click")
	get_tree().change_scene_to_file(GAME_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A, KEY_DOWN:
				_select(sel - 1)
			KEY_RIGHT, KEY_D, KEY_UP:
				_select(sel + 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_play()
			KEY_ESCAPE:
				get_tree().change_scene_to_file(MENU_SCENE)
			KEY_U:
				# odblokuj wszystko (do testów)
				Progress.unlock_all(levels)
				_refresh()
	elif (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != -1):
		var p: Vector2 = (event.position - _origin()) / _scale()
		for i in levels.size():
			if p.distance_to(_pos(i)) < 48.0:
				if i == sel:
					_play()
				else:
					_select(i)
				return


# ------------------------------------------------------------------ rysowanie

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_set_transform(_origin(), 0.0, Vector2.ONE * _scale())
	draw_texture_rect(_map_tex, Rect2(Vector2.ZERO, DESIGN), false)
	_draw_route()
	for i in levels.size():
		_draw_node(i)
	_draw_token()
	_draw_title()
	draw_set_transform(Vector2.ZERO)
	# winieta krawędzi
	for k in 6:
		var a := 0.05 * (6 - k)
		var w := 10.0 * k
		draw_rect(Rect2(w, w, size.x - 2 * w, size.y - 2 * w), Color(0.45, 0.28, 0.12, a), false, 10.0)


func _route_pts() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in levels.size():
		pts.append(_pos(i))
	return pts


func _draw_route() -> void:
	var pts := _route_pts()
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var open := Progress.is_unlocked(levels, i + 1)
		var col := TERRA if open else INK.lightened(0.4)
		var n := int(a.distance_to(b) / 16.0)
		for k in n:
			if k % 2 == 1:
				continue
			var t0 := float(k) / float(n)
			var t1 := float(k + 1) / float(n)
			draw_line(a.lerp(b, t0), a.lerp(b, t1), Color(1, 0.97, 0.88, 0.9), 9.0)
			draw_line(a.lerp(b, t0), a.lerp(b, t1), col, 5.0)


func _draw_node(i: int) -> void:
	var p := _pos(i)
	var l: Dictionary = levels[i]
	var open := Progress.is_unlocked(levels, i) and not _pop.has(i)
	var best := Progress.best(String(l.get("id", "")))
	var k := 1.0
	if _pop.has(i):
		k = 1.0 + float(_pop[i]) * 0.0
		open = float(_pop[i]) > 0.5
	if i == sel:
		var pulse := 1.0 + 0.08 * sin(_t * 5.0)
		draw_circle(p, 44.0 * pulse, Color(1, 0.85, 0.3, 0.45))
	var r := 32.0 * k
	draw_circle(p + Vector2(0, 4), r + 3, Color(0, 0, 0, 0.18))
	draw_circle(p, r + 3, INK)
	var fill := (GREEN if best > 0 else TERRA) if open else Color("#A89C8A")
	draw_circle(p, r, fill)
	draw_circle(p + Vector2(-8, -9), r * 0.35, fill.lightened(0.25))
	if open:
		_text(str(i + 1), p + Vector2(0, 11), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		# kłódka
		draw_arc(p + Vector2(0, -5), 9.0, PI, TAU, 12, Color("#5B5148"), 4.0)
		draw_rect(Rect2(p.x - 12, p.y - 5, 24, 18), Color("#5B5148"))
		draw_circle(p + Vector2(0, 3), 3.0, Color("#A89C8A"))
	# gwiazdki
	for s in 3:
		var c := p + Vector2((s - 1) * 22.0, 46.0)
		var pts := DrawUtil.star_points(c, 10.0, 4.5)
		draw_colored_polygon(pts, Color("#FFC93C") if s < best else Color(0.35, 0.25, 0.15, 0.25))
	# nazwa
	_text(String(l.get("name", "")), p + Vector2(0, 76), 23, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	if _pop.has(i):
		var v := float(_pop[i])
		draw_circle(p, (40.0 + v * 40.0), Color(1, 0.9, 0.4, (1.0 - v) * 0.6))


func _draw_token() -> void:
	var p := _token + Vector2(0, -62 - absf(sin(_t * 4.0)) * 6.0)
	draw_circle(p + Vector2(0, 54), 10.0, Color(0, 0, 0, 0.15))
	# głowa ogrodnika: twarz, siwe wąsy, słomkowy kapelusz
	draw_circle(p, 17.0, Color("#3A2418"))
	draw_circle(p, 15.5, Color("#F2C29B"))
	draw_circle(p + Vector2(7, 3), 5.0, Color("#E07A6B"))
	DrawUtil.ellipse(self, p + Vector2(2, 9), Vector2(11, 4), Color("#C9C3BB"), 14)
	draw_circle(p + Vector2(-2, -2), 2.2, Color("#3A2418"))
	DrawUtil.ellipse(self, p + Vector2(0, -12), Vector2(26, 6), Color("#3A2418"), 18)
	DrawUtil.ellipse(self, p + Vector2(0, -12), Vector2(24.5, 4.8), Color("#E8C36A"), 18)
	DrawUtil.ellipse(self, p + Vector2(0, -19), Vector2(13, 9), Color("#E8C36A"), 16)
	draw_rect(Rect2(p.x - 13, p.y - 16, 26, 4), Color("#3E8E5A"))


func _draw_title() -> void:
	_text("Roma", Vector2(640, 62), 60, TERRA, HORIZONTAL_ALIGNMENT_CENTER, true)
	_text("gwiazdki: %d / %d" % [Progress.total_stars(), levels.size() * 3], Vector2(640, 94), 22, INK, HORIZONTAL_ALIGNMENT_CENTER, true)


func _text(s: String, at: Vector2, fs: int, col: Color, align: HorizontalAlignment, outline := false) -> void:
	var w := 600.0
	var x := at.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
	if outline:
		draw_string_outline(_font, Vector2(x, at.y), s, align, w, fs, 9, Color(1.0, 0.96, 0.86, 0.95))
	draw_string(_font, Vector2(x, at.y), s, align, w, fs, col)


func _button(text: String, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 34)
	b.add_theme_color_override("font_color", Color.WHITE)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col if st != "pressed" else col.darkened(0.2)
		sb.set_corner_radius_all(18)
		sb.shadow_color = Color(0, 0, 0, 0.2)
		sb.shadow_size = 6
		b.add_theme_stylebox_override(st, sb)
	return b


func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b
