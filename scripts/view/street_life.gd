extends Node2D
## Życie ulicy: przechodnie na chodniku i pojazdy na bruku.
## Każda postać/pojazd to zapieczone klatki (1 wywołanie rysowania), animacja = podmiana klatek + transformacje.

const Baked = preload("res://scripts/view/baked.gd")
const DrawUtil = preload("res://scripts/view/draw_util.gd")
const KINDS := ["tourist", "nonna", "girl", "priest", "gent", "tourist", "girl"]
const SKINS := [Color("#F2C29B"), Color("#E0A57E"), Color("#C68863"), Color("#8D5A3B"), Color("#F5D0B0")]
const CLOTH := [Color("#E8573C"), Color("#3E7BB8"), Color("#F2B33D"), Color("#6AA35B"), Color("#B85C9E"), Color("#F4F1E8"), Color("#2F4858")]
const HAIRS := [Color("#2B1B14"), Color("#6B4A33"), Color("#C9A04F"), Color("#9A928A"), Color("#1E1A18")]
const CARS := [Color("#9ED3C6"), Color("#F2E8D5"), Color("#E8423F"), Color("#F2C14E"), Color("#7FB3E0")]
const PEOPLE := 5
const NEAR := 1.15  # pierwszy plan: bliżej kamery = większe
const PAR := 1.25  # paralaksa pierwszego planu
const NEAR_Y := 168.0
const SHADE := Color(0.78, 0.76, 0.82)
const RANGE := 1150.0

var camera: Camera2D
var front: Node2D  # warstwa przed ogrodnikiem (pojazdy)
var crowd: Node2D  # pierwszy plan przed pojazdami (przechodnie)
var kinds: Array = []  # typy przechodniów dzielnicy (puste = domyślne)
var rain := false
var _people: Array = []
var _cars: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var cx := _cam_x()
	for i in PEOPLE:
		var p := _make_person(i)
		p.get_meta("d")["px"] = cx + _rng.randf_range(-RANGE * 0.8, RANGE * 0.8)
		p.position.y = NEAR_Y + _rng.randf_range(-6.0, 6.0)
		_people.append(p)
	for i in 3:
		var c := _make_vehicle(i)
		_cars.append(c)
		_respawn_vehicle(c, cx, true)


func _cam_x() -> float:
	return camera.get_screen_center_position().x if camera and camera.is_inside_tree() else 0.0


func _process(delta: float) -> void:
	var cx := _cam_x()
	for p in _people:
		var d: Dictionary = p.get_meta("d")
		d["t"] = float(d["t"]) + delta
		d["px"] = float(d["px"]) + float(d["v"]) * delta
		var px: float = d["px"]
		p.position.x = cx + (px - cx) * PAR
		var step := int(float(d["t"]) * float(d["rate"])) % 2
		(d["a"] as Node2D).visible = step == 0
		(d["b"] as Node2D).visible = step == 1
		(d["body"] as Node2D).position.y = -absf(sin(float(d["t"]) * float(d["rate"]) * PI)) * 2.0
		if absf(px - cx) > RANGE:
			# wraca z drugiej strony kadru, idzie w losową stronę
			var side := -signf(px - cx)
			d["px"] = cx + side * (RANGE - 20.0)
			var dir := -side if _rng.randf() < 0.7 else side
			_set_dir(p, dir)
	for c in _cars:
		var d: Dictionary = c.get_meta("d")
		d["t"] = float(d["t"]) + delta
		c.position.x += float(d["v"]) * delta
		(d["body"] as Node2D).position.y = sin(float(d["t"]) * 18.0) * 0.8
		if absf(c.position.x - cx) > RANGE + 400.0:
			_respawn_vehicle(c, cx, false)


func _set_dir(p: Node2D, dir: float) -> void:
	var d: Dictionary = p.get_meta("d")
	d["v"] = absf(float(d["v"])) * dir
	p.scale = Vector2(dir * NEAR, NEAR)


# ------------------------------------------------------------------ przechodnie

func _make_person(i: int) -> Node2D:
	var pool: Array = kinds if not kinds.is_empty() else KINDS
	var kind: String = pool[i % pool.size()]
	var look := {
		"kind": kind,
		"skin": SKINS[_rng.randi() % SKINS.size()],
		"cloth": CLOTH[_rng.randi() % CLOTH.size()],
		"cloth2": CLOTH[_rng.randi() % CLOTH.size()],
		"hair": HAIRS[_rng.randi() % HAIRS.size()],
	}
	if kind == "nonna":
		look["hair"] = Color("#D9D4CC")
	look["umbrella"] = rain and kind != "centurion"
	look["umb"] = CLOTH[_rng.randi() % CLOTH.size()]
	var root := Node2D.new()
	var body := Node2D.new()
	root.add_child(body)
	var frames := []
	for f in 2:
		var art := Person.new()
		art.look = look
		art.frame = f
		var bk := Baked.new()
		bk.setup(art, Rect2(-40, -126, 80, 132), 1.2)
		body.add_child(bk)
		frames.append(bk)
	var speed := _rng.randf_range(32.0, 55.0) * (0.75 if kind == "nonna" or kind == "priest" else 1.0)
	root.modulate = SHADE
	root.set_meta("d", {"px": 0.0, "t": _rng.randf() * 2.0, "v": speed, "rate": speed / 14.0, "a": frames[0], "b": frames[1], "body": body})
	_set_dir(root, 1.0 if _rng.randf() < 0.5 else -1.0)
	(crowd if crowd else self).add_child(root)
	return root


class Person extends Node2D:
	const DU = preload("res://scripts/view/draw_util.gd")
	var look: Dictionary
	var frame := 0

	func _o(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c, r + 1.4, col.darkened(0.45))
		draw_circle(c, r, col)

	func _ln(a: Vector2, b: Vector2, w: float, col: Color) -> void:
		draw_line(a, b, col.darkened(0.45), w + 2.8)
		draw_circle(a, w * 0.5 + 1.4, col.darkened(0.45))
		draw_circle(b, w * 0.5 + 1.4, col.darkened(0.45))
		draw_line(a, b, col, w)
		draw_circle(a, w * 0.5, col)
		draw_circle(b, w * 0.5, col)

	func _el(c: Vector2, r: Vector2, col: Color) -> void:
		DU.ellipse(self, c, r + Vector2(1.4, 1.4), col.darkened(0.45), 16)
		DU.ellipse(self, c, r, col, 16)

	func _draw() -> void:
		var kind: String = look["kind"]
		var skin: Color = look["skin"]
		var cloth: Color = look["cloth"]
		var cloth2: Color = look["cloth2"]
		var hair: Color = look["hair"]
		var stride := 7.0 if frame == 0 else 1.5
		DU.ellipse(self, Vector2(0, 0), Vector2(15, 3), Color(0, 0, 0, 0.18))
		var tall := 1.0
		if kind == "nun":
			_el(Vector2(0, -38), Vector2(14, 36), Color("#2B2A33"))
			_ln(Vector2(-3, -4), Vector2(-3 - stride, -2), 6.0, Color("#2B2A33"))
		if kind == "girl":
			tall = 0.92
		elif kind == "nonna":
			tall = 0.88
		var hip := Vector2(0, -34 * tall)
		var shoulder_y := -62.0 * tall
		var head := Vector2(3, -76 * tall)
		# nogi
		var pants := cloth2.darkened(0.3) if kind != "priest" else Color("#1E1C22")
		if kind == "nun":
			pass
		elif kind == "centurion":
			_ln(hip + Vector2(-3, 0), Vector2(-stride, -3), 6.0, skin)
			_ln(hip + Vector2(3, 0), Vector2(stride, -3), 6.0, skin)
			for k in 2:
				draw_line(Vector2((-stride if k == 0 else stride), -3), Vector2((-stride if k == 0 else stride), -16), Color("#6B4A2B"), 3.0)
		elif kind == "priest":
			_el(Vector2(0, -36), Vector2(13, 34), Color("#1E1C22"))
			_ln(Vector2(-3, -6), Vector2(-3 - stride, -3), 6.0, Color("#1E1C22"))
		elif kind == "nonna" or kind == "girl":
			_ln(hip + Vector2(-3, 8), Vector2(-stride, -3), 5.0, skin.darkened(0.05) if kind == "girl" else Color("#C9B9A6"))
			_ln(hip + Vector2(3, 8), Vector2(stride, -3), 5.0, skin.darkened(0.05) if kind == "girl" else Color("#C9B9A6"))
		else:
			_ln(hip + Vector2(-3, 0), Vector2(-stride, -3), 7.0, pants)
			_ln(hip + Vector2(3, 0), Vector2(stride, -3), 7.0, pants)
		DU.ellipse(self, Vector2(-stride + 2, -2), Vector2(6, 3), Color("#3A2A22"), 10)
		DU.ellipse(self, Vector2(stride + 2, -2), Vector2(6, 3), Color("#3A2A22"), 10)
		# tułów
		match kind:
			"nonna":
				_el(Vector2(0, -42), Vector2(15, 18), cloth)
				DU.ellipse(self, Vector2(0, -50), Vector2(10, 5), cloth2.lightened(0.3), 12)
			"girl":
				draw_colored_polygon(PackedVector2Array([Vector2(-6, -58), Vector2(7, -58), Vector2(15, -26), Vector2(-14, -26)]), cloth.darkened(0.45))
				draw_colored_polygon(PackedVector2Array([Vector2(-5, -57), Vector2(6, -57), Vector2(13.5, -27), Vector2(-12.5, -27)]), cloth)
			"priest":
				_el(Vector2(0, -50), Vector2(11, 14), Color("#1E1C22"))
				draw_rect(Rect2(-2, -64, 5, 3), Color.WHITE)
			"nun":
				_el(Vector2(0, -52), Vector2(11, 13), Color("#2B2A33"))
			"centurion":
				# czerwona tunika, zbroja z pasów, peleryna
				draw_colored_polygon(PackedVector2Array([Vector2(-14, -62), Vector2(-20, -30), Vector2(-6, -30)]), Color("#A8322D"))
				_el(Vector2(0, -36), Vector2(13, 8), Color("#B8322D"))
				_el(Vector2(0, -50), Vector2(12, 15), Color("#C9A04F"))
				for k in 3:
					draw_line(Vector2(-11, -56 + k * 7), Vector2(11, -56 + k * 7), Color("#8A6A2A"), 1.5)
			"student":
				_el(Vector2(0, -48), Vector2(11, 15), cloth)
				_el(Vector2(-11, -48), Vector2(7, 12), cloth2.darkened(0.2))
				draw_line(Vector2(-6, -60), Vector2(4, -40), cloth2.darkened(0.4), 2.0)
			"musician":
				_el(Vector2(0, -48), Vector2(11, 15), Color("#F4F1E8"))
				draw_line(Vector2(-9, -60), Vector2(9, -60), Color("#A8322D"), 3.0)
			"gent":
				_el(Vector2(0, -48), Vector2(11, 16), Color("#2F3A4A"))
				draw_colored_polygon(PackedVector2Array([Vector2(-1, -62), Vector2(3, -62), Vector2(1, -48)]), cloth)
			_:
				_el(Vector2(0, -48), Vector2(11, 15), cloth)
		# głowa
		_o(head, 10.0, skin)
		draw_circle(head + Vector2(5, -1), 1.6, Color("#2A1A12"))
		draw_circle(head + Vector2(9, 2), 2.4, skin.darkened(0.08))
		match kind:
			"nonna":
				_o(head + Vector2(-4, -7), 7.0, hair)
				_o(head + Vector2(-9, -2), 4.5, hair)
			"girl":
				_el(head + Vector2(-3, -6), Vector2(10, 6), hair)
				_el(head + Vector2(-8, 4), Vector2(4, 10), hair)
			"priest":
				_el(head + Vector2(0, -8), Vector2(15, 3.5), Color("#1E1C22"))
				_el(head + Vector2(0, -12), Vector2(8, 5), Color("#1E1C22"))
			"gent":
				_el(head + Vector2(-2, -7), Vector2(10, 5), hair)
				draw_line(head + Vector2(3, 5), head + Vector2(9, 5), hair, 2.5)
			"nun":
				_el(head + Vector2(-3, -2), Vector2(12, 12), Color("#2B2A33"))
				_el(head + Vector2(2, 0), Vector2(8, 9), Color.WHITE)
				_o(head + Vector2(3, 1), 7.0, skin)
				draw_circle(head + Vector2(6, 0), 1.6, Color("#2A1A12"))
			"centurion":
				# hełm z czerwonym grzebieniem
				_el(head + Vector2(0, -6), Vector2(11, 7), Color("#C9A04F"))
				_el(head + Vector2(-1, -15), Vector2(13, 4), Color("#C8322D"))
				draw_rect(Rect2(head.x - 10, head.y - 3, 4, 12), Color("#C9A04F"))
			"student":
				_el(head + Vector2(-2, -6), Vector2(11, 6), hair)
			"musician":
				_el(head + Vector2(0, -8), Vector2(13, 3), Color("#E8C36A"))
				_el(head + Vector2(0, -11), Vector2(8, 5), Color("#E8C36A"))
				draw_line(head + Vector2(3, 5), head + Vector2(9, 5), hair, 2.5)
			_:
				# turysta: kapelusz z daszkiem i okulary
				_el(head + Vector2(0, -7), Vector2(10, 6), cloth2)
				draw_line(head + Vector2(4, -6), head + Vector2(15, -5), cloth2.darkened(0.2), 3.0)
				draw_line(head + Vector2(2, -1), head + Vector2(9, -1), Color("#1E1A18"), 2.5)
		# ręka i rekwizyt
		var sh := Vector2(2, shoulder_y + 4)
		var hand := sh + Vector2(6 - stride * 0.6, 22)
		match kind:
			"tourist":
				hand = sh + Vector2(12, 10)
				_ln(sh, hand, 5.0, cloth)
				draw_rect(Rect2(hand + Vector2(-2, -6), Vector2(12, 8)), Color("#2B2B2B"))
				draw_circle(hand + Vector2(9, -2), 3.0, Color("#8FB8D8"))
			"nonna":
				_ln(sh, hand, 5.0, cloth)
				_el(hand + Vector2(1, 9), Vector2(8, 9), Color("#D9B26A"))
				draw_circle(hand + Vector2(-3, 1), 3.0, Color("#6AA35B"))
				draw_circle(hand + Vector2(4, 0), 2.5, Color("#E8423F"))
			"girl":
				hand = sh + Vector2(10, 8)
				_ln(sh, hand, 4.5, skin)
				draw_colored_polygon(PackedVector2Array([hand + Vector2(-3, -2), hand + Vector2(3, -2), hand + Vector2(0, 8)]), Color("#D9A35B"))
				_o(hand + Vector2(0, -5), 4.0, Color("#F5B8C8"))
			"gent":
				_ln(sh, hand, 5.0, Color("#2F3A4A"))
				draw_rect(Rect2(hand + Vector2(-3, -12), Vector2(5, 16)), Color("#EFE8D8"))
			"centurion":
				hand = sh + Vector2(12, 6)
				_ln(sh, hand, 5.0, skin)
				draw_line(hand + Vector2(0, 24), hand + Vector2(4, -44), Color("#6B4A2B"), 3.0)
				draw_colored_polygon(PackedVector2Array([hand + Vector2(2, -44), hand + Vector2(8, -44), hand + Vector2(5, -54)]), Color("#C9CED3"))
			"musician":
				# akordeon w obu dłoniach
				hand = sh + Vector2(12, 14)
				_ln(sh, hand, 5.0, Color("#F4F1E8"))
				draw_rect(Rect2(Vector2(-2, -56), Vector2(20, 22)), Color("#A8322D"))
				for k in 4:
					draw_line(Vector2(3 + k * 4, -56), Vector2(3 + k * 4, -34), Color("#5A1A16"), 1.5)
				draw_rect(Rect2(Vector2(14, -55), Vector2(5, 20)), Color("#F4F1E8"))
			"nun":
				hand = sh + Vector2(10, 12)
				_ln(sh, hand, 5.0, Color("#2B2A33"))
				draw_rect(Rect2(hand + Vector2(-2, -4), Vector2(8, 10)), Color("#5A3B24"))
			_:
				_ln(sh, hand, 5.0, Color("#1E1C22") if kind == "priest" else cloth)
		_o(hand, 3.2, skin)
		if look.get("umbrella", false):
			var umb: Color = look["umb"]
			var top := head + Vector2(2, -24)
			draw_line(top, top + Vector2(0, 30), Color("#3A3330"), 2.0)
			var pts := PackedVector2Array()
			for k in 13:
				var a := PI + PI * float(k) / 12.0
				pts.append(top + Vector2(cos(a) * 26.0, sin(a) * 14.0 + 4.0))
			draw_colored_polygon(pts, umb.darkened(0.35))
			var pts2 := PackedVector2Array()
			for k in 13:
				var a := PI + PI * float(k) / 12.0
				pts2.append(top + Vector2(cos(a) * 24.0, sin(a) * 12.5 + 3.5))
			draw_colored_polygon(pts2, umb)


# ------------------------------------------------------------------ pojazdy

func _make_vehicle(i: int) -> Node2D:
	var root := Node2D.new()
	var body := Node2D.new()
	root.add_child(body)
	var art := Vehicle.new()
	art.scooter = i % 2 == 1
	art.col = CARS[_rng.randi() % CARS.size()]
	art.skin = SKINS[_rng.randi() % SKINS.size()]
	var bk := Baked.new()
	bk.setup(art, Rect2(-90, -110, 180, 120), 1.1)
	body.add_child(bk)
	root.set_meta("d", {"t": 0.0, "v": 0.0, "body": body})
	(front if front else self).add_child(root)
	return root


func _respawn_vehicle(c: Node2D, cx: float, first: bool) -> void:
	var d: Dictionary = c.get_meta("d")
	var dir := 1.0 if _rng.randf() < 0.5 else -1.0
	var gap := _rng.randf_range(0.0, 900.0)
	c.position = Vector2(cx - dir * (RANGE + 300.0 + gap) + (_rng.randf_range(-600, 600) if first else 0.0), 88.0 if dir > 0 else 74.0)
	d["v"] = dir * _rng.randf_range(220.0, 340.0)
	c.scale.x = dir


class Vehicle extends Node2D:
	const DU = preload("res://scripts/view/draw_util.gd")
	var scooter := false
	var col := Color.RED
	var skin := Color.BISQUE

	func _wheel(p: Vector2, r: float) -> void:
		draw_circle(p, r + 1.5, Color("#14100E"))
		draw_circle(p, r, Color("#2A2422"))
		draw_circle(p, r * 0.45, Color("#C9CED3"))

	func _draw() -> void:
		var line := col.darkened(0.45)
		DU.ellipse(self, Vector2(0, 0), Vector2(60 if not scooter else 36, 4), Color(0, 0, 0, 0.2))
		if scooter:
			# vespa z kierowcą w kasku
			var shirt := Color("#2F6FA8")
			var jeans := Color("#3B4A63")
			var ink := Color("#2A1A12")
			# podest i tylna owalna obudowa
			draw_rect(Rect2(-6, -15, 22, 6), line)
			DU.ellipse(self, Vector2(-17, -18), Vector2(17, 12), line, 18)
			DU.ellipse(self, Vector2(-17, -18), Vector2(15.5, 10.5), col, 18)
			DU.ellipse(self, Vector2(-21, -22), Vector2(7, 3), col.lightened(0.35), 10)
			# przednia osłona i kierownica
			draw_colored_polygon(PackedVector2Array([Vector2(12, -9), Vector2(24, -9), Vector2(22, -40), Vector2(15, -40)]), line)
			draw_colored_polygon(PackedVector2Array([Vector2(13.5, -10), Vector2(22.5, -10), Vector2(20.8, -38.5), Vector2(16.2, -38.5)]), col)
			DU.ellipse(self, Vector2(21, -12), Vector2(9, 6), line, 12)
			DU.ellipse(self, Vector2(21, -12), Vector2(7.5, 4.8), col, 12)
			draw_line(Vector2(14, -42), Vector2(26, -44), Color("#3A3A3A"), 3.0)
			draw_circle(Vector2(25, -38), 3.0, Color("#FFF3C4"))
			# siodełko
			DU.ellipse(self, Vector2(-15, -30), Vector2(12, 3.5), Color("#5A3B24"), 12)
			# kierowca: noga, tułów, ręka, głowa w kasku
			draw_line(Vector2(-12, -33), Vector2(3, -30), jeans.darkened(0.4), 9.5)
			draw_line(Vector2(3, -30), Vector2(6, -14), jeans.darkened(0.4), 8.5)
			draw_line(Vector2(-12, -33), Vector2(3, -30), jeans, 7.0)
			draw_line(Vector2(3, -30), Vector2(6, -14), jeans, 6.0)
			DU.ellipse(self, Vector2(7, -12), Vector2(6, 3), ink, 10)
			DU.ellipse(self, Vector2(-11, -45), Vector2(10.5, 14.5), shirt.darkened(0.45), 14)
			DU.ellipse(self, Vector2(-11, -45), Vector2(9, 13), shirt, 14)
			draw_line(Vector2(-8, -51), Vector2(14, -43), shirt.darkened(0.45), 7.5)
			draw_line(Vector2(-8, -51), Vector2(14, -43), shirt, 5.0)
			draw_circle(Vector2(15, -43), 3.2, skin)
			var hd := Vector2(-6, -66)
			draw_circle(hd, 9.5, skin.darkened(0.45))
			draw_circle(hd, 8.3, skin)
			draw_circle(hd + Vector2(4, 0), 1.5, ink)
			draw_circle(hd + Vector2(8, 3), 2.2, skin.darkened(0.08))
			draw_line(hd + Vector2(2, 5), hd + Vector2(7, 5), ink, 1.6)
			# kask (połówka) z goglami
			var helm := PackedVector2Array()
			for i in 13:
				var a := PI + PI * float(i) / 12.0
				helm.append(hd + Vector2(cos(a) * 10.5, -1.5 + sin(a) * 10.0))
			draw_colored_polygon(helm, col.darkened(0.45))
			var helm2 := PackedVector2Array()
			for i in 13:
				var a := PI + PI * float(i) / 12.0
				helm2.append(hd + Vector2(cos(a) * 9.2, -2.2 + sin(a) * 8.8))
			draw_colored_polygon(helm2, Color("#F4F1E8"))
			draw_line(hd + Vector2(-9, -2), hd + Vector2(10, -2), col.darkened(0.2), 2.5)
			DU.ellipse(self, hd + Vector2(3, -6), Vector2(3.5, 2.5), Color("#8FB8D8"), 10)
			_wheel(Vector2(-22, -7), 7.0)
			_wheel(Vector2(21, -7), 7.0)
			return
		# małe, okrągłe włoskie autko
		var body := PackedVector2Array()
		for i in 25:
			var a := PI + PI * float(i) / 24.0
			body.append(Vector2(cos(a) * 56.0, -18.0 + sin(a) * 34.0))
		body.append(Vector2(58, -10))
		body.append(Vector2(-58, -10))
		var outline := PackedVector2Array()
		for p in body:
			outline.append(p * 1.035 + Vector2(0, 0.5))
		draw_colored_polygon(outline, line)
		draw_colored_polygon(body, col)
		# szyby i kierowca
		draw_colored_polygon(PackedVector2Array([Vector2(-30, -26), Vector2(-24, -44), Vector2(-4, -48), Vector2(-4, -26)]), Color("#BFE0F0"))
		draw_colored_polygon(PackedVector2Array([Vector2(2, -26), Vector2(2, -48), Vector2(20, -44), Vector2(32, -26)]), Color("#BFE0F0"))
		draw_circle(Vector2(12, -36), 7.0, skin)
		draw_rect(Rect2(6, -46, 12, 5), Color("#2B1B14"))
		draw_line(Vector2(-58, -12), Vector2(58, -12), Color("#C9CED3"), 4.0)
		draw_circle(Vector2(52, -20), 4.0, Color("#FFF3C4"))
		draw_rect(Rect2(-56, -22, 5, 5), Color("#E8423F"))
		draw_line(Vector2(0, -26), Vector2(0, -12), line, 1.5)
		_wheel(Vector2(-34, -8), 10.0)
		_wheel(Vector2(34, -8), 10.0)
