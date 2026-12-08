extends Node2D
## Etap 1: grywalny prototyp rdzenia – jeden poziom balkonów, dwa przyciski, czas, combo, cel.

const JsonData = preload("res://scripts/core/json_data.gd")
const Plant = preload("res://scripts/core/plant_instance.gd")
const RunState = preload("res://scripts/core/run_state.gd")
const PlantView = preload("res://scripts/view/plant_view.gd")
const GardenerView = preload("res://scripts/view/gardener_view.gd")
const StreetView = preload("res://scripts/view/street_view.gd")
const DrawUtil = preload("res://scripts/view/draw_util.gd")

const PROTO_SPECIES := ["lavender", "geranium", "rose"]
const OBJECTIVE := {"type": "perfect_plants", "target": 20}
const LOOKAHEAD := 8
const MAX_QUEUE := 8
const STAND_OFFSET := Vector2(-36, 0)
const BALCONY_Y := -110.0
const CAM_OFFSET := Vector2(190, -80)
const CAM_ZOOM := 1.35

enum State { READY, AT_PLANT, CUTTING, MOVING, FINISHED }

var balance: Dictionary
var species: Dictionary
var run: RunState
var state := State.READY
var plants: Array = []
var views: Array = []
var stands: Array = []
var building_of: Array = []
var idx := 0
var action_queue: Array = []
var cut_time := 0.25
var rng := RandomNumberGenerator.new()

var street: StreetView
var plant_layer: Node2D
var gardener: GardenerView
var fx: Node2D
var camera: Camera2D

var _cut_timer := 0.0
var _tween: Tween
var _next_x := 0.0
var _can_restart := false
var _popup_stack := 0

var _time_bar: ProgressBar
var _time_label: Label
var _time_fill: StyleBoxFlat
var _goal_label: Label
var _coins_label: Label
var _combo_label: Label
var _cut_btn: Button
var _next_btn: Button
var _overlay: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _overlay_stars: Control
var _stars_shown := 0


func _ready() -> void:
	balance = JsonData.load_dict("res://data/balance.json")
	species = JsonData.load_species()
	cut_time = float(balance.get("cut_time", 0.25))
	rng.randomize()
	run = RunState.new(balance.get("time", {}), balance.get("coins", {}), OBJECTIVE)

	_build_backdrop()
	street = StreetView.new()
	add_child(street)
	plant_layer = Node2D.new()
	add_child(plant_layer)
	gardener = GardenerView.new()
	add_child(gardener)
	fx = Node2D.new()
	add_child(fx)
	camera = Camera2D.new()
	camera.zoom = Vector2(CAM_ZOOM, CAM_ZOOM)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	add_child(camera)
	camera.make_current()
	_build_hud()

	_ensure_lookahead()
	gardener.position = stands[0]
	camera.position = gardener.position + CAM_OFFSET
	camera.reset_smoothing()
	_update_hud()
	_show_overlay("Balcony Rush",
		"Idealnie przytnij %d roślin.\nKażdy gatunek wymaga innej liczby cięć – zapamiętaj je!\n\nPRZYTNIJ: Spacja / J     DALEJ: Enter / K\n\nNaciśnij dowolny przycisk, aby zacząć" % OBJECTIVE["target"], -1)


# ---------------------------------------------------------------- świat

func _ensure_lookahead() -> void:
	while plants.size() - idx < LOOKAHEAD:
		_add_building()


func _add_building() -> void:
	var w := rng.randf_range(300.0, 420.0)
	var heights := [250.0, 360.0, 470.0]
	var b := {
		"x": _next_x,
		"w": w,
		"h": heights[rng.randi() % heights.size()],
		"facade": Color.html(StreetView.FACADES[rng.randi() % StreetView.FACADES.size()]),
		"shutters": Color.html(StreetView.SHUTTERS[rng.randi() % StreetView.SHUTTERS.size()]),
		"balcony_l": _next_x + 28.0,
		"balcony_r": _next_x + w - 28.0,
		"balcony_y": BALCONY_Y,
		"seed": rng.randi(),
	}
	street.add_building(b)
	var building_index := street.buildings.size() - 1
	var n := rng.randi_range(1, 3)
	for i in n:
		var sp: Dictionary = species[PROTO_SPECIES[rng.randi() % PROTO_SPECIES.size()]]
		var p := Plant.new(sp)
		p.first_on_balcony = i == 0
		p.last_on_balcony = i == n - 1
		var t := float(i + 1) / float(n + 1)
		var pos := Vector2(lerpf(b["balcony_l"] + 40.0, b["balcony_r"], t), BALCONY_Y)
		plants.append(p)
		stands.append(pos + STAND_OFFSET)
		building_of.append(building_index)
		var v := PlantView.new()
		v.setup(sp, plants.size() * 7 + rng.randi() % 50)
		v.position = pos
		plant_layer.add_child(v)
		views.append(v)
	_next_x += w + rng.randf_range(50.0, 110.0)


# ---------------------------------------------------------------- wejście

func _input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	var hit := false
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
		hit = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != -1:
		# device -1 = mysz emulowana z dotyku (obsłużona już wyżej)
		pos = event.position
		hit = true
	if not hit:
		return
	if _cut_btn.get_global_rect().has_point(pos):
		_press("cut")
	elif _next_btn.get_global_rect().has_point(pos):
		_press("next")
	elif state == State.FINISHED or state == State.READY:
		_press("any")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_J:
				_press("cut")
			KEY_ENTER, KEY_KP_ENTER, KEY_K:
				_press("next")


func _press(action: String) -> void:
	if state == State.FINISHED:
		if _can_restart:
			get_tree().reload_current_scene()
		return
	if state == State.READY:
		_overlay.visible = false
		state = State.AT_PLANT
		return
	if action == "any":
		return
	_pulse(_cut_btn if action == "cut" else _next_btn)
	if action_queue.size() < MAX_QUEUE:
		action_queue.append(action)


# ---------------------------------------------------------------- pętla gry

func _process(delta: float) -> void:
	if state != State.READY and state != State.FINISHED:
		run.tick(delta)
		if run.finished:
			_finish()
		else:
			if state == State.CUTTING:
				_cut_timer -= delta
				if _cut_timer <= 0.0:
					state = State.AT_PLANT
			while state == State.AT_PLANT and not action_queue.is_empty():
				var a: String = action_queue.pop_front()
				if a == "cut":
					_do_cut()
				else:
					_do_next()
	camera.position = gardener.position + CAM_OFFSET
	_update_hud()


func _do_cut() -> void:
	var p: Plant = plants[idx]
	var v: PlantView = views[idx]
	p.cut()
	v.on_cut()
	gardener.play_cut(cut_time)
	if p.cuts == p.required_cuts():
		v.set_bloomed()
	elif p.cuts == p.required_cuts() + 1:
		v.set_damaged()
	state = State.CUTTING
	_cut_timer = cut_time


func _do_next() -> void:
	var p: Plant = plants[idx]
	var ev := run.confirm_plant(p)
	var ok := int(ev["result"]) == Plant.Result.PERFECT
	views[idx].on_confirmed(ok)
	_feedback(ev, plants[idx], views[idx].position)
	if run.finished:
		_finish()
		return
	idx += 1
	_ensure_lookahead()
	_move_to(idx)


func _move_to(i: int) -> void:
	state = State.MOVING
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var from := gardener.position
	var target: Vector2 = stands[i]
	if building_of[i] == building_of[i - 1]:
		gardener.set_anim("walk")
		_tween.tween_property(gardener, "position", target, maxf(from.distance_to(target) / 380.0, 0.12))
	else:
		var a: Dictionary = street.buildings[building_of[i - 1]]
		var b: Dictionary = street.buildings[building_of[i]]
		var edge_a := Vector2(a["balcony_r"] - 4.0, from.y)
		var edge_b := Vector2(b["balcony_l"] + 4.0, target.y)
		gardener.set_anim("run")
		_tween.tween_property(gardener, "position", edge_a, maxf(from.distance_to(edge_a) / 620.0, 0.05))
		_tween.tween_callback(gardener.set_anim.bind("hop"))
		_tween.tween_method(_hop_step.bind(edge_a, edge_b), 0.0, 1.0, 0.38)
		_tween.tween_callback(gardener.set_anim.bind("run"))
		_tween.tween_property(gardener, "position", target, maxf(edge_b.distance_to(target) / 620.0, 0.05))
	_tween.tween_callback(_arrived)


func _hop_step(t: float, a: Vector2, b: Vector2) -> void:
	var p := a.lerp(b, t)
	p.y -= 4.0 * 70.0 * t * (1.0 - t)
	gardener.position = p


func _arrived() -> void:
	if state != State.MOVING:
		return
	gardener.set_anim("idle")
	state = State.AT_PLANT


func _finish() -> void:
	if state == State.FINISHED:
		return
	state = State.FINISHED
	if _tween:
		_tween.kill()
	action_queue.clear()
	gardener.set_anim("happy" if run.success else "sad")
	var title := "Zlecenie wykonane!"
	if not run.success:
		title = "Za dużo błędów!" if run.fail_reason == "errors" else "Koniec czasu!"
	var stars := run.compute_stars(balance.get("stars", {}))
	var body := "Idealne rośliny: %d / %d\nBłędy: %d     Celność: %d%%\nNajlepsze combo: %d     Monety: %d\nCzas gry: %.1f s\n\nNaciśnij dowolny przycisk, aby zagrać ponownie" % [
		run.perfect_count, run.objective_target(), run.errors(), roundi(run.accuracy() * 100.0),
		run.best_combo, run.coins, run.elapsed]
	await get_tree().create_timer(0.8).timeout
	_show_overlay(title, body, stars)
	await get_tree().create_timer(0.7).timeout
	_can_restart = true


# ---------------------------------------------------------------- efekty

func _feedback(ev: Dictionary, p: Plant, pos: Vector2) -> void:
	_popup_stack = 0
	var dt := float(ev["time_delta"])
	var result := int(ev["result"])
	if result == Plant.Result.PERFECT:
		_popup(pos, "Idealnie!  +%.0f s" % dt, Color("#7CF29B"))
		if ev["combo_bonus"]:
			_popup(pos, "COMBO x%d!" % run.combo, Color("#FFC93C"))
	elif result == Plant.Result.UNDER:
		_popup(pos, "%s: za mało  -%.0f s" % [p.species.get("name", ""), absf(dt)], Color("#FF7A6B"))
	else:
		_popup(pos, "%s: za dużo  -%.0f s" % [p.species.get("name", ""), absf(dt)], Color("#FF7A6B"))
	if ev["balcony_perfect"]:
		_popup(pos, "Idealny balkon!", Color("#9FD8FF"))


func _popup(pos: Vector2, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.05, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.size = Vector2(320, 34)
	l.position = pos + Vector2(-160, -110 - 30 * _popup_stack)
	_popup_stack += 1
	fx.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 50.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


func _pulse(btn: Button) -> void:
	btn.scale = Vector2(0.9, 0.9)
	var tw := btn.create_tween()
	tw.tween_property(btn, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- tło

class Hills extends Node2D:
	var color := Color.GREEN
	var base_y := 600.0
	var amp := 80.0
	var width := 2400.0
	var seed_value := 1.0
	var domes := false

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(0, 1600)])
		for i in 97:
			var x := width * float(i) / 96.0
			var u := x / width * TAU
			pts.append(Vector2(x, base_y - amp * (0.55 + 0.3 * sin(u * 3.0 + seed_value) + 0.15 * sin(u * 7.0 + seed_value * 2.0))))
		pts.append(Vector2(width, 1600))
		draw_colored_polygon(pts, color)
		if domes:
			var r := RandomNumberGenerator.new()
			r.seed = 7
			var x := 40.0
			while x < width - 120.0:
				var bw := r.randf_range(50, 110)
				var bh := r.randf_range(60, 170)
				var top := base_y - amp * 0.4 - bh
				draw_rect(Rect2(x, top, bw, 1600), color.lightened(0.08))
				if r.randf() < 0.25:
					draw_circle(Vector2(x + bw * 0.5, top), bw * 0.42, color.lightened(0.08))
					draw_rect(Rect2(x + bw * 0.5 - 2, top - bw * 0.42 - 16, 4, 16), color.lightened(0.08))
				elif r.randf() < 0.3:
					draw_rect(Rect2(x + bw * 0.35, top - 70, bw * 0.3, 70), color.lightened(0.08))
				x += bw + r.randf_range(10, 60)


class Clouds extends Node2D:
	var width := 2400.0

	func _process(delta: float) -> void:
		position.x = fmod(position.x + delta * 12.0, width)

	func _draw() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 3
		for i in 7:
			var c := Vector2(r.randf_range(0, width), r.randf_range(60, 260))
			var s := r.randf_range(0.7, 1.4)
			for j in 5:
				draw_circle(c + Vector2((j - 2) * 26.0 * s, -absf(j - 2) * -8.0 * s - 10.0 * s), (30.0 - absf(j - 2) * 6.0) * s, Color(1, 1, 1, 0.92))


func _build_backdrop() -> void:
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -110
	add_child(sky_layer)
	var grad := Gradient.new()
	grad.set_color(0, Color("#6FC0F0"))
	grad.set_color(1, Color("#FDE7C3"))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 256
	var sky := TextureRect.new()
	sky.texture = tex
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky)
	var sun := Control.new()
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun.position = Vector2(1060, 120)
	sun.draw.connect(_draw_sun.bind(sun))
	sky_layer.add_child(sun)

	var pb := ParallaxBackground.new()
	add_child(pb)
	_parallax_layer(pb, Vector2(0.1, 0.05), _make_clouds())
	_parallax_layer(pb, Vector2(0.2, 0.1), _make_hills(Color("#B7CFA0"), 560.0, 120.0, 1.0, true))
	_parallax_layer(pb, Vector2(0.45, 0.25), _make_hills(Color("#8DB77A"), 650.0, 90.0, 4.0, false))


func _draw_sun(sun: Control) -> void:
	sun.draw_circle(Vector2.ZERO, 70.0, Color(1, 0.95, 0.7, 0.35))
	sun.draw_circle(Vector2.ZERO, 46.0, Color("#FFE27A"))


func _make_clouds() -> Node2D:
	return Clouds.new()


func _make_hills(color: Color, base_y: float, amp: float, seed_value: float, domes: bool) -> Node2D:
	var h := Hills.new()
	h.color = color
	h.base_y = base_y
	h.amp = amp
	h.seed_value = seed_value
	h.domes = domes
	return h


func _parallax_layer(pb: ParallaxBackground, scale: Vector2, content: Node2D) -> void:
	var layer := ParallaxLayer.new()
	layer.motion_scale = scale
	layer.motion_mirroring = Vector2(2400, 0)
	layer.add_child(content)
	pb.add_child(layer)


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	_time_bar = ProgressBar.new()
	_time_bar.show_percentage = false
	_time_bar.max_value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.08, 0.05, 0.45)
	bg.set_corner_radius_all(14)
	_time_fill = StyleBoxFlat.new()
	_time_fill.bg_color = Color("#5CC46A")
	_time_fill.set_corner_radius_all(14)
	_time_bar.add_theme_stylebox_override("background", bg)
	_time_bar.add_theme_stylebox_override("fill", _time_fill)
	_place(_time_bar, Control.PRESET_TOP_LEFT, 20, 16, 440, 64)
	root.add_child(_time_bar)
	_time_label = _label(28, Color.WHITE)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_time_label, Control.PRESET_FULL_RECT, 0, 0, 0, 0)
	_time_bar.add_child(_time_label)

	_goal_label = _label(28, Color.WHITE)
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_goal_label, Control.PRESET_CENTER_TOP, -220, 20, 220, 64)
	root.add_child(_goal_label)

	_coins_label = _label(28, Color("#FFE27A"))
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_coins_label, Control.PRESET_TOP_RIGHT, -340, 18, -24, 56)
	root.add_child(_coins_label)
	_combo_label = _label(30, Color("#FFB347"))
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_combo_label, Control.PRESET_TOP_RIGHT, -340, 58, -24, 100)
	root.add_child(_combo_label)

	_cut_btn = _big_button("PRZYTNIJ", Color("#E8573C"))
	_place(_cut_btn, Control.PRESET_BOTTOM_LEFT, 28, -178, 318, -28)
	root.add_child(_cut_btn)
	_next_btn = _big_button("DALEJ", Color("#3E9E5B"))
	_place(_next_btn, Control.PRESET_BOTTOM_RIGHT, -318, -178, -28, -28)
	root.add_child(_next_btn)

	_overlay = PanelContainer.new()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(1.0, 0.97, 0.9, 0.96)
	panel.set_corner_radius_all(26)
	panel.set_content_margin_all(28)
	panel.shadow_color = Color(0, 0, 0, 0.25)
	panel.shadow_size = 10
	_overlay.add_theme_stylebox_override("panel", panel)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_overlay, Control.PRESET_CENTER, -380, -230, 380, 190)
	root.add_child(_overlay)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_overlay.add_child(box)
	_overlay_title = Label.new()
	_overlay_title.add_theme_font_size_override("font_size", 46)
	_overlay_title.add_theme_color_override("font_color", Color("#C2452D"))
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)
	_overlay_stars = Control.new()
	_overlay_stars.custom_minimum_size = Vector2(0, 64)
	_overlay_stars.draw.connect(_draw_stars)
	box.add_child(_overlay_stars)
	_overlay_body = Label.new()
	_overlay_body.add_theme_font_size_override("font_size", 24)
	_overlay_body.add_theme_color_override("font_color", Color("#3B2A1A"))
	_overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_body)


func _show_overlay(title: String, body: String, stars: int) -> void:
	_overlay_title.text = title
	_overlay_body.text = body
	_stars_shown = stars
	_overlay_stars.visible = stars >= 0
	_overlay_stars.queue_redraw()
	_overlay.visible = true
	_overlay.pivot_offset = _overlay.size * 0.5
	_overlay.scale = Vector2(0.85, 0.85)
	var tw := _overlay.create_tween()
	tw.tween_property(_overlay, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw_stars() -> void:
	var w := _overlay_stars.size.x
	for i in 3:
		var c := Vector2(w * 0.5 + (i - 1) * 70.0, 32.0)
		var pts := DrawUtil.star_points(c, 28.0, 12.0)
		_overlay_stars.draw_colored_polygon(pts, Color("#FFC93C") if i < _stars_shown else Color(0, 0, 0, 0.15))
		pts.append(pts[0])
		_overlay_stars.draw_polyline(pts, Color("#8A5A00"), 2.0)


func _update_hud() -> void:
	var frac := run.time_left / maxf(run.time_max, 0.01)
	_time_bar.value = frac * 100.0
	_time_label.text = "%.1f s" % run.time_left
	if frac < 0.25:
		_time_fill.bg_color = Color("#E8573C")
	elif frac < 0.5:
		_time_fill.bg_color = Color("#F2B33D")
	else:
		_time_fill.bg_color = Color("#5CC46A")
	_goal_label.text = "Idealne: %d / %d" % [run.perfect_count, run.objective_target()]
	_coins_label.text = "Monety: %d" % run.coins
	_combo_label.visible = run.combo >= 2
	_combo_label.text = "Combo x%d" % run.combo


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.05, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _big_button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_font_size_override("font_size", 40)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", color.darkened(0.5))
	b.add_theme_constant_override("outline_size", 6)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(34)
	sb.border_width_bottom = 10
	sb.border_color = color.darkened(0.3)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.pivot_offset = Vector2(145, 75)
	return b


func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b
