extends Node2D
## Tło świata z głębią:
##   niebo + słońce (ekran) → chmury → panorama z zabytkami → wzgórza z piniami/akweduktem → bliskie dachy.
## Każda warstwa przesuwa się wolniej niż kamera i jest „zamglona” tym mocniej, im dalej leży.
## Zabytki i kolory pochodzą z danych miasta (data/cities/*.json).

const DrawUtil = preload("res://scripts/view/draw_util.gd")

var camera: Camera2D
var city: Dictionary = {}


func _ready() -> void:
	z_index = -10
	var sky := city.get("sky", {}) as Dictionary
	var top := DrawUtil.color_of(sky.get("top"), Color("#5DB8F0"))
	var bottom := DrawUtil.color_of(sky.get("bottom"), Color("#FFE3B8"))
	var pal: Dictionary = city.get("palette", {})

	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -110
	add_child(sky_layer)
	var grad := Gradient.new()
	grad.set_color(0, top)
	grad.set_color(1, bottom)
	grad.add_point(0.55, top.lerp(bottom, 0.5))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 256
	var sky_rect := TextureRect.new()
	sky_rect.texture = tex
	sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
	sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky_rect)
	var weather := String(city.get("weather", "clear"))
	if weather == "stars":
		var stars := Stars.new()
		stars.set_anchors_preset(Control.PRESET_FULL_RECT)
		sky_layer.add_child(stars)
	var sun := Sun.new()
	var sp: Array = sky.get("sun", [1030, 120])
	sun.position = Vector2(float(sp[0]), float(sp[1]))
	if sky.has("sun_col"):
		sun.modulate = Color(String(sky["sun_col"]))
	sun.visible = not (weather in ["clouds", "rain"])
	sky_layer.add_child(sun)

	var haze := bottom
	var skyline := DrawUtil.color_of(pal.get("skyline"), Color("#D8C3C8"))
	var hills := DrawUtil.color_of(pal.get("hills"), Color("#A9BF8E"))
	var trees := DrawUtil.color_of(pal.get("trees"), Color("#5F7F4F"))
	var facades: Array = pal.get("facades", ["#E3A857"])
	var roof := DrawUtil.color_of(pal.get("roof"), Color("#B5523B"))

	_add(_layer("clouds", 0.93, 11, {"haze": haze}))
	_add(_layer("skyline", 0.86, 23, {"base": skyline.lerp(haze, 0.35), "haze": haze}))
	# wielkie, rozpoznawalne zabytki – wystają ponad dachy, zawsze któryś jest w kadrze
	var stone := DrawUtil.color_of(pal.get("monument"), Color("#E8D5B5"))
	_add(_layer("monuments", 0.8, 61, {"base": stone.lerp(haze, 0.18), "haze": haze, "bronze": Color("#5F7566").lerp(haze, 0.2)}))
	if String(city.get("hero", "")) != "":
		var hl := HeroLayer.new()
		hl.camera = camera
		hl.city = city
		hl.c = {"base": stone.lerp(haze, 0.1).darkened(0.04), "haze": haze, "bronze": Color("#5F7566").lerp(haze, 0.15)}
		add_child(hl)
	_add(_layer("hills", 0.68, 37, {"hill": hills.lerp(haze, 0.3), "tree": trees.lerp(haze, 0.3), "haze": haze, "brick": Color("#C99A7A").lerp(haze, 0.4)}))
	_add(_layer("roofs", 0.5, 51, {"facades": facades, "roof": roof, "haze": haze}))
	var birds := Birds.new()
	birds.camera = camera
	add_child(birds)


func _add(l: Node2D) -> void:
	add_child(l)


func _layer(kind: String, k: float, seed_base: int, colors: Dictionary) -> Node2D:
	var l := Layer.new()
	l.kind = kind
	l.k = k
	l.seed_base = seed_base
	l.c = colors
	l.camera = camera
	l.city = city
	return l


# ------------------------------------------------------------------ słońce

## Gwiazdy o zmierzchu – migoczą przez zmianę przezroczystości całego węzła (bez przerysowania).
## Wielki zabytek dzielnicy: jeden zapieczony obraz, który prawie nie przesuwa się z kamerą,
## więc przez cały poziom góruje nad dachami.
class HeroLayer extends Node2D:
	const K := 0.93
	const BK = preload("res://scripts/view/baked.gd")
	var camera: Camera2D
	var city: Dictionary
	var c: Dictionary
	var _x0 := NAN
	var _w := 400.0
	var _base := 0.0

	func _ready() -> void:
		var sc := float(city.get("hero_scale", 1.8))
		var id := String(city.get("hero", ""))
		_w = float({"colosseum": 440.0, "st_peters": 340.0, "navona": 600.0, "vittoriano": 300.0, "pantheon": 270.0}.get(id, 400.0)) * sc
		# wierzchołek zabytku ok. y = -370 przy ogrodniku na ulicy – reszta chowa się za kamienicami
		var hgt := float({"colosseum": 232.0, "st_peters": 392.0, "navona": 400.0, "vittoriano": 232.0, "pantheon": 196.0}.get(id, 260.0)) * sc
		var top := float({"colosseum": -370.0, "st_peters": -540.0, "navona": -520.0, "vittoriano": -480.0}.get(id, -450.0))
		_base = top + hgt
		var art = Layer.new()
		art.static_tile = true
		art.kind = "hero"
		art.c = c
		art.city = city
		art._tiles = Vector2i(0, 0)
		var bk := BK.new()
		bk.setup(art, Rect2(-60, -420 * sc - 40, _w + 120, 420 * sc + 120), 0.6)
		add_child(bk)

	func _process(_delta: float) -> void:
		if camera == null or not camera.is_inside_tree():
			return
		var cam := camera.get_screen_center_position()
		if is_nan(_x0):
			_x0 = cam.x * (1.0 - K) + 140.0 - _w * 0.5
		position = Vector2(cam.x * K + _x0, _base - 56.0 + (cam.y + 190.0) * 0.8)


class Stars extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		modulate.a = 0.75 + 0.25 * sin(_t * 1.7)

	var _dot: Texture2D

	func _ready() -> void:
		# jedna tekstura kropki – prostokąty z teksturą silnik łączy w jedno wywołanie rysowania
		var g := Gradient.new()
		g.set_color(0, Color(1, 0.98, 0.9, 1))
		g.add_point(0.3, Color(1, 0.98, 0.9, 0.85))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 16
		t.height = 16
		_dot = t

	func _draw() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in 70:
			var p := Vector2(r.randf() * size.x, r.randf() * size.y * 0.45)
			var s := r.randf_range(2.0, 5.5)
			draw_texture_rect(_dot, Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), false)


class Sun extends Control:
	var _rays: Node2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rays = Node2D.new()
		_rays.draw.connect(_draw_rays)
		add_child(_rays)
		_rays.show_behind_parent = true

	func _process(delta: float) -> void:
		_rays.rotation += delta * 0.12  # obrót węzła – bez przerysowania

	func _draw_rays() -> void:
		for i in 12:
			var a := TAU * float(i) / 12.0
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x)
			_rays.draw_colored_polygon(PackedVector2Array([d * 60.0 + n * 10.0, d * 135.0, d * 60.0 - n * 10.0]), Color(1, 0.93, 0.6, 0.3))

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 92.0, Color(1, 0.95, 0.7, 0.18))
		draw_circle(Vector2.ZERO, 72.0, Color(1, 0.95, 0.7, 0.3))
		draw_circle(Vector2.ZERO, 50.0, Color("#FFE27A"))
		draw_circle(Vector2(-12, -12), 22.0, Color(1, 1, 0.85, 0.5))


# ------------------------------------------------------------------ warstwa paralaksy

class Layer extends Node2D:
	const TILE := 1600.0
	const REF_Y := -190.0
	const DU = preload("res://scripts/view/draw_util.gd")
	const BK = preload("res://scripts/view/baked.gd")
	const BAKE := 0.6
	const BOUNDS := {"clouds": Vector2(-660, -180), "skyline": Vector2(-450, 90), "hills": Vector2(-330, 400), "roofs": Vector2(-450, 90), "monuments": Vector2(-760, -40)}
	var static_tile := false  # true = ta instancja rysuje jeden kafel do zapieczenia
	var _baked := {}
	var k := 0.5
	var kind := "hills"
	var seed_base := 0
	var c: Dictionary = {}
	var camera: Camera2D
	var city: Dictionary = {}
	var _tiles := Vector2i(1 << 30, -(1 << 30))
	var _drift := 0.0

	func _process(delta: float) -> void:
		if static_tile or camera == null or not camera.is_inside_tree():
			return
		if kind == "clouds":
			_drift += delta * 12.0
		var cam := camera.get_screen_center_position()
		position = Vector2(cam.x * k + _drift, (cam.y - REF_Y) * k)
		var hw := get_viewport_rect().size.x * 0.5 / camera.zoom.x + 300.0
		var t := Vector2i(floori((cam.x - hw - position.x) / TILE), floori((cam.x + hw - position.x) / TILE))
		if t != _tiles:
			_tiles = t
			_sync_tiles()

	## Każdy kafel tła rysowany raz do tekstury (1 wywołanie rysowania na kafel).
	func _sync_tiles() -> void:
		for i in _baked.keys():
			if i < _tiles.x or i > _tiles.y:
				(_baked[i] as Node).queue_free()
				_baked.erase(i)
		for i in range(_tiles.x, _tiles.y + 1):
			if _baked.has(i):
				continue
			var tl = get_script().new()
			tl.static_tile = true
			tl.k = k
			tl.kind = kind
			tl.seed_base = seed_base
			tl.c = c
			tl.city = city
			tl._tiles = Vector2i(i, i)
			var b: Vector2 = BOUNDS.get(kind, Vector2(-450, 400))
			var bk = BK.new()
			bk.setup(tl, Rect2(i * TILE - 200.0, b.x, TILE + 400.0, b.y - b.x), BAKE)
			add_child(bk)
			_baked[i] = bk

	func _draw() -> void:
		if not static_tile or _tiles.x > _tiles.y:
			return
		if kind == "hills":
			_hill_ground()
		for i in range(_tiles.x, _tiles.y + 1):
			var r := RandomNumberGenerator.new()
			r.seed = hash(Vector2i(seed_base, i))
			var x0 := float(i) * TILE
			match kind:
				"clouds":
					_tile_clouds(r, x0)
				"monuments":
					_tile_monuments(i, x0)
				"hero":
					var sc := float(city.get("hero_scale", 1.8))
					draw_set_transform(Vector2(0, 0), 0.0, Vector2(sc, sc))
					_landmark(String(city.get("hero", "")), 0.0, c["base"])
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				"skyline":
					_tile_skyline(r, x0, i)
				"hills":
					_tile_hills(r, x0)
				"roofs":
					_tile_roofs(r, x0)

	func _e(center: Vector2, rad: Vector2, col: Color) -> void:
		DU.ellipse(self, center, rad, col, 18)

	# ---------- chmury: puszyste, ciemniejszy spód, jasna czapa
	func _tile_clouds(r: RandomNumberGenerator, x0: float) -> void:
		var overcast := String(city.get("weather", "")) in ["clouds", "rain"]
		for i in (8 if overcast else 3):
			var p := Vector2(x0 + r.randf_range(0, TILE), r.randf_range(-560, -340))
			var s := r.randf_range(0.8, 1.6) * (1.4 if overcast else 1.0)
			var shade := Color(0.86, 0.88, 0.97, 0.95) if not overcast else Color(0.62, 0.65, 0.72, 0.95)
			_e(p + Vector2(0, 12) * s, Vector2(90, 26) * s, shade)
			for j in 5:
				var dx := (j - 2) * 30.0 * s
				var rad := (36.0 - absf(j - 2) * 8.0) * s
				draw_circle(p + Vector2(dx, -absf(j - 2) * -7.0 * s), rad, Color(1, 1, 1, 0.97) if not overcast else Color(0.8, 0.82, 0.87, 0.97))
			_e(p + Vector2(-20, -18) * s, Vector2(30, 14) * s, Color(1, 1, 1, 0.6))

	# ---------- panorama z zabytkami
	func _tile_skyline(r: RandomNumberGenerator, x0: float, tile: int) -> void:
		var base: Color = c["base"]
		var marks: Array = city.get("landmarks", [])
		var first: Array = city.get("landmarks_first", [])
		var special := ""
		var special_x := 0.0
		if tile >= 0 and tile < first.size():
			special = String(first[tile])
			special_x = x0 + 260.0
		elif not marks.is_empty() and r.randf() < 0.7:
			special = String(marks[r.randi() % marks.size()])
			special_x = x0 + r.randf_range(150, TILE - 500)
		var x := x0
		while x < x0 + TILE:
			if special != "" and x >= special_x:
				x += _landmark(special, x, base) + 20.0
				special = ""
				continue
			var w := r.randf_range(50, 110)
			var h := r.randf_range(110, 220)
			draw_rect(Rect2(x, -h, w, h + 60), base.darkened(r.randf_range(0.0, 0.06)))
			if r.randf() < 0.5:
				draw_colored_polygon(PackedVector2Array([Vector2(x - 4, -h), Vector2(x + w + 4, -h), Vector2(x + w * 0.5, -h - 16)]), base.darkened(0.08))
			if r.randf() < 0.18:
				_e(Vector2(x + w * 0.5, -h - 36), Vector2(9, 38), (c["haze"] as Color).lerp(Color("#5F7F4F"), 0.45))
			x += w + r.randf_range(-12, 24)

	## Dwa duże zabytki na kafel, w stałej kolejności z danych miasta.
	func _tile_monuments(tile: int, x0: float) -> void:
		var list: Array = city.get("monuments", ["colosseum", "st_peters"])
		if list.is_empty():
			return
		var base: Color = c["base"]
		var hero := String(city.get("hero", ""))
		for j in 2:
			var id := String(list[posmod(tile * 2 + j, list.size())])
			var px := x0 + 120.0 + j * 800.0
			var sc := 1.15
			if hero != "":
				# wielki zabytek ma osobną warstwę – tu tylko jeden mniejszy, inny zabytek na kafel
				if j == 1 or id == hero:
					continue
			# łagodne wzgórze pod zabytkiem
			_e(Vector2(px + 220.0, -170.0), Vector2(360.0, 120.0), (c["haze"] as Color).lerp(Color("#9DB27F"), 0.35))
			var base_y := -250.0
			draw_set_transform(Vector2(px, base_y), 0.0, Vector2(sc, sc))
			_landmark(id, 0.0, base)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _landmark(kind_id: String, x: float, col: Color) -> float:
		var dark := col.darkened(0.1)
		var light := col.lightened(0.12)
		match kind_id:
			"colosseum":
				var w := 440.0
				var h := 230.0
				draw_rect(Rect2(x + 40, -h, w - 80, h + 60), light)
				_e(Vector2(x + 40, -h * 0.5 + 20), Vector2(40, h * 0.5 + 40), light)
				_e(Vector2(x + w - 40, -h * 0.5 + 20), Vector2(40, h * 0.5 + 40), light)
				# zrujnowana część muru – schodkowe wycięcie
				var hole: Color = (c["haze"] as Color).lerp(Color("#9FD0F0"), 0.35)
				draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.58, -h - 2), Vector2(x + w + 2, -h - 2), Vector2(x + w + 2, -h * 0.42), Vector2(x + w * 0.92, -h * 0.5), Vector2(x + w * 0.84, -h * 0.66), Vector2(x + w * 0.72, -h * 0.75), Vector2(x + w * 0.64, -h * 0.92)]), hole)
				var arch := dark.darkened(0.08)
				for row in 4:
					var y := -h + 16.0 + row * 54.0
					var ax := x + 22.0
					while ax < x + w - 30.0:
						var ruined := row == 0 and ax > x + w * 0.56
						if not ruined:
							if row == 0:
								draw_rect(Rect2(ax + 2, y + 6, 12, 22), arch)
							else:
								draw_rect(Rect2(ax, y + 12, 18, 34), arch)
								draw_circle(Vector2(ax + 9, y + 12), 9.0, arch)
						ax += 28.0
					draw_rect(Rect2(x + 10, y + 48, w - 20, 4), light.lightened(0.1))
				return w
			"st_peters":
				var cx := x + 170.0
				draw_rect(Rect2(x, -120, 340, 180), light)
				draw_colored_polygon(PackedVector2Array([Vector2(x + 110, -120), Vector2(x + 230, -120), Vector2(cx, -150)]), light)
				for i in 8:
					draw_rect(Rect2(x + 20 + i * 40, -112, 8, 100), dark)
				draw_rect(Rect2(cx - 70, -230, 140, 110), col)
				for i in 8:
					draw_rect(Rect2(cx - 64 + i * 17, -222, 5, 90), dark)
				_e(Vector2(cx, -230), Vector2(86, 96), col)
				draw_rect(Rect2(cx - 90, -232, 180, 6), dark)
				for i in 5:
					var t := -0.75 + i * 0.375
					draw_line(Vector2(cx + t * 80.0, -232), Vector2(cx + t * 18.0, -318), dark, 2.0)
				draw_rect(Rect2(cx - 12, -350, 24, 30), col)
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 14, -350), Vector2(cx + 14, -350), Vector2(cx, -372)]), col)
				draw_rect(Rect2(cx - 2, -392, 4, 22), dark)
				draw_rect(Rect2(cx - 8, -386, 16, 4), dark)
				_e(Vector2(x + 40, -150), Vector2(24, 30), col)
				_e(Vector2(x + 300, -150), Vector2(24, 30), col)
				return 340.0
			"pantheon":
				draw_rect(Rect2(x + 90, -150, 170, 210), col)
				_e(Vector2(x + 175, -150), Vector2(90, 46), col)
				draw_rect(Rect2(x, -112, 120, 172), light)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6, -112), Vector2(x + 126, -112), Vector2(x + 60, -146)]), light)
				for i in 6:
					draw_rect(Rect2(x + 8 + i * 19, -104, 7, 100), dark)
				return 270.0
			"vittoriano":
				var w := 300.0
				var bronze: Color = c.get("bronze", col.darkened(0.5))
				draw_rect(Rect2(x, -40, w, 100), light)
				for i in 4:
					draw_rect(Rect2(x - 6 + i * 4, -40 + i * 10, w + 12 - i * 8, 3), dark)
				draw_rect(Rect2(x + 25, -120, w - 50, 80), col)
				draw_rect(Rect2(x + 20, -132, w - 40, 14), light)
				for i in 15:
					draw_rect(Rect2(x + 34 + i * 16.5, -116, 5, 74), dark)
				draw_rect(Rect2(x + 20, -46, w - 40, 8), light)
				for side in [x + 6, x + w - 66]:
					draw_rect(Rect2(side, -170, 60, 130), col)
					draw_rect(Rect2(side - 4, -176, 68, 10), light)
					for i in 3:
						draw_rect(Rect2(side + 10 + i * 17, -160, 5, 110), dark)
					# kwadryga z brązu na szczycie
					_e(Vector2(side + 30, -186), Vector2(22, 9), bronze)
					draw_colored_polygon(PackedVector2Array([Vector2(side + 22, -192), Vector2(side + 30, -222), Vector2(side + 38, -192)]), bronze)
					draw_colored_polygon(PackedVector2Array([Vector2(side + 28, -214), Vector2(side + 10, -232), Vector2(side + 30, -220), Vector2(side + 50, -232), Vector2(side + 32, -214)]), bronze)
				# pomnik konny na środku
				draw_rect(Rect2(x + w * 0.5 - 26, -40, 52, 26), light)
				_e(Vector2(x + w * 0.5, -54), Vector2(20, 10), bronze)
				_e(Vector2(x + w * 0.5 + 2, -70), Vector2(6, 10), bronze)
				return w
			"navona":
				# Sant'Agnese in Agone: fasada z kopułą i dwiema dzwonnicami + obelisk z fontanną
				var cx := x + 180.0
				draw_rect(Rect2(x, -150, 360, 210), light)
				draw_rect(Rect2(cx - 80, -190, 160, 40), col)
				for i in 6:
					draw_rect(Rect2(cx - 70 + i * 27, -146, 8, 120), dark)
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 70, -190), Vector2(cx + 70, -190), Vector2(cx, -222)]), light)
				draw_rect(Rect2(cx - 54, -290, 108, 70), col)
				for i in 6:
					draw_rect(Rect2(cx - 48 + i * 19, -284, 5, 56), dark)
				_e(Vector2(cx, -290), Vector2(66, 70), col)
				draw_rect(Rect2(cx - 70, -292, 140, 6), dark)
				for i in 5:
					var t := -0.75 + i * 0.375
					draw_line(Vector2(cx + t * 60.0, -292), Vector2(cx + t * 14.0, -352), dark, 2.0)
				draw_rect(Rect2(cx - 9, -380, 18, 24), col)
				draw_rect(Rect2(cx - 2, -398, 4, 18), dark)
				for side in [x + 10.0, x + 290.0]:
					draw_rect(Rect2(side, -260, 60, 120), col)
					draw_rect(Rect2(side - 4, -266, 68, 8), light)
					draw_rect(Rect2(side + 14, -240, 12, 30), dark)
					draw_rect(Rect2(side + 34, -240, 12, 30), dark)
					draw_rect(Rect2(side + 10, -300, 40, 34), col)
					_e(Vector2(side + 30, -300), Vector2(20, 18), col)
					draw_rect(Rect2(side + 28, -330, 4, 14), dark)
				# fontanna Czterech Rzek z obeliskiem przed kościołem
				var ox := x + 470.0
				_e(Vector2(ox, 40), Vector2(110, 22), light)
				_e(Vector2(ox, 34), Vector2(96, 14), (c["haze"] as Color).lerp(Color("#7FC3DE"), 0.55))
				draw_colored_polygon(PackedVector2Array([Vector2(ox - 56, 30), Vector2(ox - 20, -40), Vector2(ox + 24, -44), Vector2(ox + 60, 30)]), dark)
				draw_colored_polygon(PackedVector2Array([Vector2(ox - 16, -40), Vector2(ox + 16, -40), Vector2(ox + 10, -290), Vector2(ox, -310), Vector2(ox - 10, -290)]), light)
				draw_line(Vector2(ox, -300), Vector2(ox, -40), dark, 1.5)
				return 600.0
			"obelisk":
				draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 26, 0), Vector2(x + 20, -230), Vector2(x + 13, -248), Vector2(x + 6, -230)]), light)
				draw_rect(Rect2(x - 10, -30, 46, 30), dark)
				return 50.0
			"bell_tower":
				draw_rect(Rect2(x, -300, 50, 360), col)
				for i in 5:
					var y := -280.0 + i * 46.0
					draw_rect(Rect2(x, y + 36, 50, 4), light)
					draw_rect(Rect2(x + 10, y + 8, 10, 22), dark)
					draw_rect(Rect2(x + 30, y + 8, 10, 22), dark)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 4, -300), Vector2(x + 54, -300), Vector2(x + 25, -340)]), dark)
				return 60.0
			_:
				draw_rect(Rect2(x, -150, 130, 210), col)
				draw_rect(Rect2(x + 30, -200, 70, 50), col)
				_e(Vector2(x + 65, -200), Vector2(42, 48), col)
				draw_rect(Rect2(x + 60, -264, 10, 18), dark)
				return 140.0

	# ---------- wzgórza z piniami, cyprysami i akweduktem
	func _hill_y(x: float) -> float:
		return -30.0 - 80.0 * (0.6 + 0.25 * sin(x * 0.0021) + 0.15 * sin(x * 0.0057 + 1.3))

	func _hill_ground() -> void:
		var a := float(_tiles.x) * TILE
		var b := float(_tiles.y + 1) * TILE
		var pts := PackedVector2Array([Vector2(a, 400)])
		var x := a
		while x <= b:
			pts.append(Vector2(x, _hill_y(x)))
			x += 40.0
		pts.append(Vector2(b, 400))
		draw_colored_polygon(pts, c["hill"])

	func _tile_hills(r: RandomNumberGenerator, x0: float) -> void:
		var mids: Array = city.get("mid", ["umbrella_pine", "cypress"])
		if mids.has("aqueduct") and r.randf() < 0.5:
			var ax := x0 + r.randf_range(100, 700)
			var brick: Color = c["brick"]
			var ay := _hill_y(ax) - 10.0
			draw_rect(Rect2(ax, ay - 120, 560, 22), brick)
			var px := ax
			while px < ax + 560.0:
				draw_rect(Rect2(px, ay - 100, 16, 130), brick)
				px += 56.0
			draw_rect(Rect2(ax, ay - 130, 560, 10), brick.darkened(0.08))
		var x := x0 + r.randf_range(0, 80)
		while x < x0 + TILE:
			var gy := _hill_y(x) + 6.0
			var tree: Color = c["tree"]
			if mids.has("umbrella_pine") and r.randf() < 0.55:
				var h := r.randf_range(80, 130)
				var lean := r.randf_range(-12, 12)
				draw_line(Vector2(x, gy), Vector2(x + lean, gy - h), tree.darkened(0.35).lerp(Color("#7A6A55"), 0.5), 5.0)
				var top := Vector2(x + lean, gy - h)
				_e(top + Vector2(0, 4), Vector2(58, 16), tree.darkened(0.12))
				for j in 5:
					_e(top + Vector2((j - 2) * 20.0, -absf(j - 2) * -3.0 - 6.0), Vector2(24, 12), tree)
				_e(top + Vector2(-10, -14), Vector2(26, 8), tree.lightened(0.12))
			else:
				var h2 := r.randf_range(70, 130)
				_e(Vector2(x, gy - h2 * 0.5), Vector2(10, h2 * 0.5), tree.darkened(0.08))
				_e(Vector2(x - 3, gy - h2 * 0.55), Vector2(4, h2 * 0.4), tree.lightened(0.08))
			x += r.randf_range(70, 200)

	# ---------- bliskie dachy i kościoły (najbliższa warstwa tła)
	func _tile_roofs(r: RandomNumberGenerator, x0: float) -> void:
		var facades: Array = c["facades"]
		var haze: Color = c["haze"]
		var roof: Color = (c["roof"] as Color).lerp(haze, 0.35)
		var x := x0
		while x < x0 + TILE:
			if r.randf() < 0.3:
				x += r.randf_range(120, 260)  # przerwa – widać dalsze plany
				continue
			var w := r.randf_range(90, 170)
			var h := r.randf_range(170, 300)
			var f := Color.html(String(facades[r.randi() % facades.size()])).lerp(haze, 0.5)
			draw_rect(Rect2(x, -h, w, h + 60), f)
			draw_rect(Rect2(x + w - 8, -h, 8, h + 60), f.darkened(0.1))
			# okna – rzadkie, część zapalonych
			var wy := -h + 30.0
			while wy < -60.0:
				var wx := x + 14.0
				while wx < x + w - 24.0:
					var lit := r.randf() < 0.15
					draw_rect(Rect2(wx, wy, 12, 20), Color(1, 0.88, 0.55, 0.9) if lit else f.darkened(0.25))
					wx += 30.0
				wy += 48.0
			var roll := r.randf()
			if roll < 0.55:
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6, -h), Vector2(x + w + 6, -h), Vector2(x + w - 10, -h - 22), Vector2(x + 10, -h - 22)]), roof)
			elif roll < 0.68:
				var cx := x + w * 0.5
				_e(Vector2(cx, -h), Vector2(w * 0.32, w * 0.36), f.lightened(0.05))
				draw_rect(Rect2(cx - 4, -h - w * 0.36 - 16, 8, 16), f.darkened(0.1))
			elif roll < 0.8:
				draw_rect(Rect2(x + w * 0.3, -h - 70, w * 0.4, 70), f)
				draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.28, -h - 70), Vector2(x + w * 0.72, -h - 70), Vector2(x + w * 0.5, -h - 96)]), roof)
			if r.randf() < 0.4:
				draw_rect(Rect2(x + w * 0.2, -h - 30, 12, 26), f.darkened(0.12))
			x += w + r.randf_range(0, 40)


# ------------------------------------------------------------------ ptaki

class Birds extends Node2D:
	var camera: Camera2D
	var _t := 0.0
	var _birds: Array = []

	func _ready() -> void:
		for i in 4:
			_birds.append({"o": Vector2(i * 34.0 + randf_range(-6, 6), absf(i - 1.5) * 14.0), "ph": randf() * TAU})

	func _process(delta: float) -> void:
		_t += delta
		if camera and camera.is_inside_tree():
			var cam := camera.get_screen_center_position()
			position = Vector2(cam.x - 700.0 + fmod(_t * 70.0, 1400.0), cam.y - 240.0 + sin(_t * 0.5) * 20.0)
		queue_redraw()

	func _draw() -> void:
		for b in _birds:
			var p: Vector2 = b["o"]
			var f := sin(_t * 9.0 + float(b["ph"])) * 6.0
			draw_polyline(PackedVector2Array([p + Vector2(-9, -f), p, p + Vector2(9, -f)]), Color("#4A4458"), 2.0)
