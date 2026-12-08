extends Node2D
## Klimat obrazu: ciepły filtr, promienie słońca, unoszący się pyłek, winieta (warstwa ekranu)
##.

var camera: Camera2D
var tint_color := Color(1.0, 0.975, 0.93)
var tint: CanvasModulate
var weather := "clear"


func _ready() -> void:
	tint = CanvasModulate.new()
	tint.color = tint_color
	add_child(tint)

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	if weather == "clear":
		var rays := Rays.new()
		rays.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(rays)
	if weather == "rain":
		layer.add_child(_rain())
	var motes := Motes.new()
	motes.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(motes)

	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0.25, 0.12, 0.05, 0.38))
	grad.add_point(0.6, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 1.05)
	tex.width = 128
	tex.height = 128
	var vignette := TextureRect.new()
	vignette.texture = tex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vignette)


## Deszcz: smugi kropli w jednym CPUParticles2D (jedno wywołanie rysowania).
func _rain() -> CPUParticles2D:
	var img := Image.create(3, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 3:
			var a := (1.0 - absf(x - 1.0) * 0.6) * (float(y) / 22.0)
			img.set_pixel(x, y, Color(0.85, 0.9, 1.0, a * 0.75))
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(img)
	p.amount = 260
	p.lifetime = 0.9
	p.preprocess = 1.0
	p.position = Vector2(700, -40)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(820, 10)
	p.direction = Vector2(-0.18, 1)
	p.spread = 2.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 850.0
	p.initial_velocity_max = 1050.0
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.3
	return p


class Rays extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		modulate.a = 0.75 + 0.25 * sin(_t * 0.6)

	func _draw() -> void:
		var src := Vector2(size.x * 0.82, -40)
		for i in 5:
			var a := 1.95 + i * 0.13
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x)
			var wdt := 30.0 + i * 12.0
			draw_colored_polygon(PackedVector2Array([src, src + d * 1100.0 + n * wdt, src + d * 1100.0 - n * wdt]), Color(1, 0.95, 0.75, 0.07))


class Motes extends Control:
	var _m: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 26:
			_m.append({"p": Vector2(randf_range(0, 1280), randf_range(0, 720)), "v": Vector2(randf_range(4, 16), randf_range(-8, 4)), "r": randf_range(1.2, 3.0), "ph": randf() * TAU})

	func _process(delta: float) -> void:
		for m in _m:
			var p: Vector2 = m["p"] + m["v"] * delta
			p.y += sin(Time.get_ticks_msec() * 0.001 + float(m["ph"])) * 0.2
			if p.x > size.x + 10:
				p.x = -10
			if p.y < -10:
				p.y = size.y + 10
			m["p"] = p
		queue_redraw()

	var _dot: Texture2D

	## Jedna miękka tekstura kropki dla wszystkich pyłków – rysowane jako prostokąty z teksturą,
	## które silnik łączy w jedno wywołanie rysowania.
	func _ready() -> void:
		var g := Gradient.new()
		g.set_color(0, Color(1, 0.97, 0.82, 1.0))
		g.add_point(0.35, Color(1, 0.96, 0.78, 0.9))
		g.add_point(0.5, Color(1, 0.95, 0.7, 0.22))
		g.set_color(g.get_point_count() - 1, Color(1, 0.95, 0.7, 0.0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_dot = t

	func _draw() -> void:
		for m in _m:
			var a := 0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.002 + float(m["ph"]))
			var r := float(m["r"]) * 2.2
			draw_texture_rect(_dot, Rect2(m["p"] - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a))


