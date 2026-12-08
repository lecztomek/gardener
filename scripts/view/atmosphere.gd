extends Node2D
## Klimat obrazu: ciepły filtr, promienie słońca, unoszący się pyłek, winieta (warstwa ekranu)
## oraz pierwszy plan (słupki i krzesła przy ulicy), który przesuwa się SZYBCIEJ niż kamera – efekt głębi.

var camera: Camera2D


func _ready() -> void:
	var tint := CanvasModulate.new()
	tint.color = Color(1.0, 0.975, 0.93)
	add_child(tint)

	var fg := Foreground.new()
	fg.camera = camera
	fg.z_index = 20
	add_child(fg)

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var rays := Rays.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rays)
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


## Pierwszy plan: ciemne sylwetki słupków i kawiarnianych krzeseł na samym dole kadru.
class Foreground extends Node2D:
	const TILE := 1400.0
	const K := -0.45  # ujemne = szybciej niż świat
	var camera: Camera2D
	var _tiles := Vector2i(1 << 30, -(1 << 30))

	func _process(_delta: float) -> void:
		if camera == null or not camera.is_inside_tree():
			return
		var cam := camera.get_screen_center_position()
		position = Vector2(cam.x * K, 0)
		var hw := get_viewport_rect().size.x * 0.5 / camera.zoom.x + 200.0
		var t := Vector2i(floori((cam.x - hw - position.x) / TILE), floori((cam.x + hw - position.x) / TILE))
		if t != _tiles:
			_tiles = t
			queue_redraw()

	func _draw() -> void:
		if _tiles.x > _tiles.y:
			return
		var col := Color(0.18, 0.12, 0.1, 0.92)
		for i in range(_tiles.x, _tiles.y + 1):
			var r := RandomNumberGenerator.new()
			r.seed = hash(Vector2i(77, i))
			var x := float(i) * TILE + r.randf_range(0, 300)
			while x < float(i + 1) * TILE:
				var y := 112.0
				draw_rect(Rect2(x - 9, y - 66, 18, 66), col)
				draw_circle(Vector2(x, y - 66), 11.0, col)
				draw_rect(Rect2(x - 12, y - 50, 24, 6), col.lightened(0.15))
				draw_circle(Vector2(x - 3, y - 70), 3.0, col.lightened(0.25))
				x += r.randf_range(260, 520)
