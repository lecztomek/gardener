extends Node2D
## Tło świata: niebo, słońce, a w świecie warstwy z paralaksą
## (chmury, panorama Rzymu, wzgórza z piniami) i klucze ptaków.
## Warstwy rysowane kafelkami – każdy kafelek generowany deterministycznie z seeda.

const REF_Y := -190.0  # typowa wysokość kamery; przy niej warstwy są w „naturalnym” miejscu

var camera: Camera2D
var sky_top := Color("#5DB8F0")
var sky_bottom := Color("#FFE3B8")


func _ready() -> void:
	z_index = -10
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -110
	add_child(sky_layer)
	var grad := Gradient.new()
	grad.set_color(0, sky_top)
	grad.set_color(1, sky_bottom)
	grad.add_point(0.6, sky_top.lerp(sky_bottom, 0.45))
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
	var sun := Sun.new()
	sun.position = Vector2(1040, 130)
	sky_layer.add_child(sun)

	_add_layer("clouds", 0.93, 11)
	_add_layer("skyline", 0.82, 23)
	_add_layer("hills", 0.6, 37)
	var birds := Birds.new()
	birds.camera = camera
	add_child(birds)


func _add_layer(kind: String, k: float, seed_base: int) -> void:
	var l := Layer.new()
	l.kind = kind
	l.k = k
	l.seed_base = seed_base
	l.camera = camera
	add_child(l)


class Sun extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for i in 12:
			var a := _t * 0.15 + TAU * float(i) / 12.0
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([d * 60.0 + n * 9.0, d * 125.0, d * 60.0 - n * 9.0]), Color(1, 0.93, 0.6, 0.28))
		draw_circle(Vector2.ZERO, 74.0, Color(1, 0.95, 0.7, 0.3))
		draw_circle(Vector2.ZERO, 50.0, Color("#FFE27A"))
		draw_circle(Vector2(-12, -12), 22.0, Color(1, 1, 0.85, 0.5))


class Layer extends Node2D:
	const TILE := 1600.0
	const REF_Y := -190.0
	var k := 0.5
	var kind := "hills"
	var seed_base := 0
	var camera: Camera2D
	var _tiles := Vector2i(1 << 30, -(1 << 30))
	var _drift := 0.0

	func _process(delta: float) -> void:
		if camera == null:
			return
		if kind == "clouds":
			_drift += delta * 14.0
		var cam := camera.get_screen_center_position()
		position = Vector2(cam.x * k + _drift, (cam.y - REF_Y) * k)
		var hw := get_viewport_rect().size.x * 0.5 / camera.zoom.x + 250.0
		var t := Vector2i(floori((cam.x - hw - position.x) / TILE), floori((cam.x + hw - position.x) / TILE))
		if t != _tiles:
			_tiles = t
			queue_redraw()

	func _draw() -> void:
		if _tiles.x > _tiles.y:
			return
		if kind == "hills":
			_draw_hill_ground()
		for i in range(_tiles.x, _tiles.y + 1):
			var r := RandomNumberGenerator.new()
			r.seed = hash(Vector2i(seed_base, i))
			var x0 := float(i) * TILE
			match kind:
				"clouds":
					_tile_clouds(r, x0)
				"skyline":
					_tile_skyline(r, x0)
				"hills":
					_tile_trees(r, x0)

	func _hill_y(x: float) -> float:
		return -40.0 - 70.0 * (0.6 + 0.25 * sin(x * 0.0021) + 0.15 * sin(x * 0.0057 + 1.3))

	func _draw_hill_ground() -> void:
		var a := float(_tiles.x) * TILE
		var b := float(_tiles.y + 1) * TILE
		var pts := PackedVector2Array([Vector2(a, 400)])
		var x := a
		while x <= b:
			pts.append(Vector2(x, _hill_y(x)))
			x += 40.0
		pts.append(Vector2(b, 400))
		draw_colored_polygon(pts, Color("#9DBF8A"))

	func _tile_trees(r: RandomNumberGenerator, x0: float) -> void:
		var x := x0 + r.randf_range(0, 80)
		while x < x0 + TILE:
			var gy := _hill_y(x) + 6.0
			if r.randf() < 0.55:
				# pinia – parasol na cienkim pniu
				var h := r.randf_range(70, 110)
				var trunk := Color("#7A6A55")
				draw_line(Vector2(x, gy), Vector2(x + 6, gy - h), trunk, 4.0)
				var top := Vector2(x + 6, gy - h)
				var c := Color("#6E9A63")
				for j in 4:
					var off := Vector2((j - 1.5) * 18.0, -absf(j - 1.5) * -4.0)
					_ellipse(top + off, Vector2(26, 11), c.darkened(0.06 * j))
			else:
				# cyprys
				var h2 := r.randf_range(60, 120)
				_ellipse(Vector2(x, gy - h2 * 0.5), Vector2(9, h2 * 0.5), Color("#5B8656"))
			x += r.randf_range(60, 190)

	func _tile_skyline(r: RandomNumberGenerator, x0: float) -> void:
		var base := Color("#CDBFD8")
		var dark := base.darkened(0.08)
		var x := x0
		var colosseum_at := x0 + r.randf_range(200, 1200) if r.randf() < 0.45 else -1e9
		while x < x0 + TILE:
			if colosseum_at > -1e8 and x >= colosseum_at:
				_colosseum(Vector2(x, 0), dark)
				x += 300.0
				colosseum_at = -1e9
				continue
			var w := r.randf_range(50, 120)
			var h := r.randf_range(160, 300)
			draw_rect(Rect2(x, -h, w, h + 50), base)
			var roll := r.randf()
			if roll < 0.18:
				var cx := x + w * 0.5
				var rr := minf(w * 0.48, 48.0)
				draw_rect(Rect2(cx - rr * 0.8, -h - rr * 0.5, rr * 1.6, rr * 0.5), dark)
				draw_circle(Vector2(cx, -h - rr * 0.5), rr, dark)
				draw_rect(Rect2(cx - 3, -h - rr * 1.5 - 14, 6, 16), dark)
				draw_circle(Vector2(cx, -h - rr * 1.5 - 16), 4.0, dark)
			elif roll < 0.32:
				var tw := w * 0.35
				var tx := x + w * 0.5 - tw * 0.5
				draw_rect(Rect2(tx, -h - 90, tw, 90), dark)
				draw_colored_polygon(PackedVector2Array([Vector2(tx - 3, -h - 90), Vector2(tx + tw + 3, -h - 90), Vector2(tx + tw * 0.5, -h - 118)]), dark)
			elif roll < 0.45:
				_ellipse(Vector2(x + w * 0.5, -h - 34), Vector2(8, 36), Color("#B5B9C4"))
			x += w + r.randf_range(-10, 30)

	func _colosseum(p: Vector2, c: Color) -> void:
		var w := 280.0
		var h := 210.0
		draw_rect(Rect2(p.x, -h, w, h + 50), c)
		draw_colored_polygon(PackedVector2Array([Vector2(p.x + w * 0.62, -h), Vector2(p.x + w, -h), Vector2(p.x + w, -h * 0.55)]), Color("#5DB8F0").lerp(Color("#FFE3B8"), 0.55))
		var hole := c.lightened(0.12)
		for row in 3:
			var y := -h + 22.0 + row * 58.0
			var ax := p.x + 10.0
			while ax < p.x + w - 20.0:
				if not (row == 0 and ax > p.x + w * 0.6):
					draw_rect(Rect2(ax, y + 8, 14, 30), hole)
					draw_circle(Vector2(ax + 7, y + 8), 7.0, hole)
				ax += 24.0

	func _tile_clouds(r: RandomNumberGenerator, x0: float) -> void:
		for i in 3:
			var c := Vector2(x0 + r.randf_range(0, TILE), r.randf_range(-520, -340))
			var s := r.randf_range(0.8, 1.5)
			draw_circle(c + Vector2(0, 8) * s, 34.0 * s, Color(0.85, 0.9, 1.0, 0.5))
			for j in 5:
				var dx := (j - 2) * 28.0 * s
				var rad := (34.0 - absf(j - 2) * 7.0) * s
				draw_circle(c + Vector2(dx, -absf(j - 2) * -6.0 * s), rad, Color(1, 1, 1, 0.95))

	func _ellipse(c: Vector2, rad: Vector2, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			var a := TAU * float(i) / 18.0
			pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
		draw_colored_polygon(pts, col)


class Birds extends Node2D:
	var camera: Camera2D
	var _t := 0.0
	var _birds: Array = []

	func _ready() -> void:
		for i in 4:
			_birds.append({"o": Vector2(i * 34.0 + randf_range(-6, 6), absf(i - 1.5) * 14.0), "ph": randf() * TAU})

	func _process(delta: float) -> void:
		_t += delta
		if camera:
			var cam := camera.get_screen_center_position()
			var span := 1400.0
			position = Vector2(cam.x - 700.0 + fmod(_t * 70.0, span), cam.y - 240.0 + sin(_t * 0.5) * 20.0)
		queue_redraw()

	func _draw() -> void:
		for b in _birds:
			var p: Vector2 = b["o"]
			var f := sin(_t * 9.0 + float(b["ph"])) * 6.0
			draw_polyline(PackedVector2Array([p + Vector2(-9, -f), p, p + Vector2(9, -f)]), Color("#4A4458"), 2.0)
