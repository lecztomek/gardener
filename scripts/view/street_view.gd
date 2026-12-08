extends Node2D
## Ulica: rząd kamienic z balkonami, markizami, latarniami i bruk.
## (W etapie z generatorem modułów kamienice będą składane z danych.)

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const FACADES := ["#E8A15C", "#F2C46D", "#D9774B", "#EFD9A7", "#C96B4A", "#E7B98A", "#F0B27A"]
const SHUTTERS := ["#3E7B5E", "#4F8A6B", "#2F6B7A", "#7A4E2F"]
const AWNINGS := ["#D1495B", "#2F6B7A", "#3E7B5E", "#E9A23B"]
const TRIM := Color("#F4E6CC")
const IRON := Color("#3A3433")
const TILE_RED := Color("#B5523B")
const BALCONY_Y := -110.0

var buildings: Array = []


## Tworzy i dodaje kamienicę zaczynającą się w x. Zwraca jej słownik.
func make_building(x: float, rng: RandomNumberGenerator) -> Dictionary:
	var w := rng.randf_range(300.0, 420.0)
	var heights := [250.0, 360.0, 470.0]
	var b := {
		"x": x,
		"w": w,
		"h": heights[rng.randi() % heights.size()],
		"facade": Color.html(FACADES[rng.randi() % FACADES.size()]),
		"shutters": Color.html(SHUTTERS[rng.randi() % SHUTTERS.size()]),
		"awning": Color.html(AWNINGS[rng.randi() % AWNINGS.size()]),
		"shop": rng.randf() < 0.55,
		"tiles": rng.randf() < 0.5,
		"balcony_l": x + 28.0,
		"balcony_r": x + w - 28.0,
		"balcony_y": BALCONY_Y,
		"seed": rng.randi(),
		"lamp_x": NAN,
	}
	if not buildings.is_empty():
		var prev: Dictionary = buildings.back()
		b["lamp_x"] = (prev["x"] + prev["w"] + x) * 0.5
	buildings.append(b)
	queue_redraw()
	return b


func _draw() -> void:
	if buildings.is_empty():
		return
	var x0: float = buildings[0]["x"] - 1500.0
	var x1: float = buildings.back()["x"] + 2500.0
	draw_rect(Rect2(x0, 0, x1 - x0, 600), Color("#B89B7A"))
	draw_rect(Rect2(x0, 0, x1 - x0, 10), Color("#E2CFB2"))
	draw_rect(Rect2(x0, 10, x1 - x0, 5), Color("#9C8264"))
	var stone := x0 - fmod(x0, 46.0)
	while stone < x1:
		draw_rect(Rect2(stone, 30, 40, 14), Color("#A88B6A"))
		draw_rect(Rect2(stone + 23, 52, 40, 14), Color("#A88B6A"))
		draw_rect(Rect2(stone, 74, 40, 14), Color("#A88B6A"))
		stone += 46.0
	for b in buildings:
		_draw_building(b)
	for b in buildings:
		if not is_nan(float(b["lamp_x"])):
			_draw_lamp(float(b["lamp_x"]))


func _draw_lamp(x: float) -> void:
	var c := Color("#2F2B2C")
	draw_rect(Rect2(x - 3, -175, 6, 175), c)
	draw_rect(Rect2(x - 8, -12, 16, 12), c)
	draw_line(Vector2(x, -170), Vector2(x + 16, -182), c, 3.0)
	draw_circle(Vector2(x + 18, -170), 18.0, Color(1, 0.9, 0.5, 0.18))
	draw_rect(Rect2(x + 10, -180, 16, 20), Color("#FFE7A0"))
	draw_rect(Rect2(x + 8, -184, 20, 5), c)
	draw_rect(Rect2(x + 8, -161, 20, 4), c)


func _draw_building(b: Dictionary) -> void:
	var x: float = b["x"]
	var w: float = b["w"]
	var h: float = b["h"]
	var facade: Color = b["facade"]
	var shutters: Color = b["shutters"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["seed"])

	# bryła, cień boczny, boniowanie narożników
	draw_rect(Rect2(x, -h, w, h), facade)
	draw_rect(Rect2(x + w - 12, -h, 12, h), facade.darkened(0.12))
	var qy := 0.0
	var alt := false
	while qy > -h + 10.0:
		var qw := 22.0 if alt else 14.0
		draw_rect(Rect2(x, qy - 18, qw, 16), facade.lightened(0.12))
		draw_rect(Rect2(x + w - 12 - qw, qy - 18, qw, 16), facade.lightened(0.06))
		qy -= 20.0
		alt = not alt
	# gzymsy pięter
	var fy := -110.0
	while -fy < h - 20.0:
		draw_rect(Rect2(x, fy - 2, w, 4), facade.darkened(0.08))
		fy -= 110.0
	# dach
	draw_rect(Rect2(x - 8, -h - 14, w + 16, 16), TRIM)
	draw_rect(Rect2(x - 8, -h - 2, w + 16, 4), TRIM.darkened(0.2))
	draw_rect(Rect2(x, -h + 2, w, 8), Color(0, 0, 0, 0.1))
	if b["tiles"]:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 14, -h - 14), Vector2(x + w + 14, -h - 14), Vector2(x + w - 6, -h - 40), Vector2(x + 6, -h - 40)]), TILE_RED)
		var tx := x - 10.0
		while tx < x + w + 10.0:
			draw_circle(Vector2(tx + 8, -h - 14), 8.0, TILE_RED.darkened(0.12))
			tx += 16.0
		draw_rect(Rect2(x + w * 0.7, -h - 64, 18, 34), facade.darkened(0.15))
		draw_rect(Rect2(x + w * 0.7 - 3, -h - 68, 24, 6), TRIM.darkened(0.1))

	# okna
	var cols := maxi(1, int((w - 40.0) / 90.0))
	var step := w / float(cols)
	var floor_y := -110.0
	while -floor_y < h - 40.0:
		for i in cols:
			var cx := x + step * (i + 0.5)
			var lit := rng.randf() < 0.2
			draw_rect(Rect2(cx - 26, floor_y - 86, 52, 72), TRIM)
			draw_rect(Rect2(cx - 21, floor_y - 81, 42, 65), Color("#FFE9A8") if lit else Color("#3C5A73"))
			draw_rect(Rect2(cx - 21, floor_y - 81, 42, 10), Color(1, 1, 1, 0.12))
			draw_line(Vector2(cx, floor_y - 81), Vector2(cx, floor_y - 16), TRIM, 2.0)
			if rng.randf() < 0.35:
				var curtain := Color("#F7F1E3")
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 21, floor_y - 81), Vector2(cx - 8, floor_y - 81), Vector2(cx - 21, floor_y - 40)]), curtain)
			var open_l := rng.randf() < 0.2
			draw_rect(Rect2(cx - (48 if open_l else 40), floor_y - 84, 13 if not open_l else 8, 68), shutters)
			draw_rect(Rect2(cx + 27, floor_y - 84, 13, 68), shutters)
			for sl in 6:
				draw_line(Vector2(cx + 28, floor_y - 78 + sl * 11), Vector2(cx + 39, floor_y - 78 + sl * 11), shutters.darkened(0.2), 1.0)
			draw_rect(Rect2(cx - 28, floor_y - 16, 56, 5), TRIM.darkened(0.1))
		floor_y -= 110.0

	# parter: sklep z markizą albo brama
	draw_rect(Rect2(x, -40, w, 40), facade.darkened(0.08))
	if b["shop"]:
		var sx := x + 30.0
		var sw := w - 60.0
		draw_rect(Rect2(sx, -82, sw, 82), Color("#4A3A2C"))
		draw_rect(Rect2(sx + 8, -74, sw * 0.6, 58), Color("#88B7CF"))
		draw_rect(Rect2(sx + 8, -74, sw * 0.6, 14), Color(1, 1, 1, 0.2))
		draw_rect(Rect2(sx + sw * 0.6 + 20, -74, sw * 0.4 - 28, 74), Color("#6B4A2B"))
		var aw: Color = b["awning"]
		var ay := -92.0
		var stripes := int(sw / 22.0)
		for s in stripes:
			var c := aw if s % 2 == 0 else Color("#FFF6E5")
			var sx0 := sx - 8 + s * (sw + 16) / stripes
			var sx1 := sx - 8 + (s + 1) * (sw + 16) / stripes
			draw_colored_polygon(PackedVector2Array([Vector2(sx0 + 6, ay - 20), Vector2(sx1 + 6, ay - 20), Vector2(sx1, ay + 6), Vector2(sx0, ay + 6)]), c)
			draw_circle(Vector2((sx0 + sx1) * 0.5, ay + 6), (sx1 - sx0) * 0.5, c)
	else:
		var door_x := x + w * 0.5
		draw_rect(Rect2(door_x - 26, -70, 52, 70), TRIM.darkened(0.05))
		draw_rect(Rect2(door_x - 22, -64, 44, 64), Color("#6B4A2B"))
		draw_circle(Vector2(door_x, -64), 22.0, Color("#6B4A2B"))
		draw_line(Vector2(door_x, -80), Vector2(door_x, 0), Color("#5A3B22"), 2.0)

	# pranie
	if rng.randf() < 0.45 and h > 300.0:
		var ly := -h + 70.0
		var pts := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			pts.append(Vector2(x + 20 + (w - 40) * t, ly + sin(t * PI) * 14.0))
		draw_polyline(pts, Color("#555555"), 1.5)
		for i in 4:
			var t := 0.15 + 0.22 * i
			var p := Vector2(x + 20 + (w - 40) * t, ly + sin(t * PI) * 14.0)
			var cloth: Color = [Color("#FFFFFF"), Color("#E8423F"), Color("#6FA8E8"), Color("#F5D547")][rng.randi() % 4]
			draw_rect(Rect2(p.x - 8, p.y, 16, 20), cloth)
			draw_rect(Rect2(p.x - 8, p.y, 16, 3), cloth.darkened(0.15))

	# kot na dachu
	if rng.randf() < 0.35:
		var cx2 := x + rng.randf_range(30, w * 0.6)
		var cy := -h - 14.0
		var cat := Color("#2E2A2B")
		DrawUtil.ellipse(self, Vector2(cx2, cy - 9), Vector2(11, 8), cat)
		draw_circle(Vector2(cx2 + 9, cy - 19), 6.0, cat)
		draw_colored_polygon(PackedVector2Array([Vector2(cx2 + 5, cy - 23), Vector2(cx2 + 7, cy - 30), Vector2(cx2 + 10, cy - 24)]), cat)
		draw_colored_polygon(PackedVector2Array([Vector2(cx2 + 10, cy - 24), Vector2(cx2 + 13, cy - 30), Vector2(cx2 + 14, cy - 22)]), cat)
		draw_line(Vector2(cx2 - 10, cy - 6), Vector2(cx2 - 18, cy - 20), cat, 3.0)

	# balkon
	var bl: float = b["balcony_l"]
	var br: float = b["balcony_r"]
	var by: float = b["balcony_y"]
	draw_rect(Rect2(bl - 8, by + 10, br - bl + 16, 18), Color(0, 0, 0, 0.12))
	draw_rect(Rect2(bl - 8, by, br - bl + 16, 10), TRIM.darkened(0.08))
	draw_rect(Rect2(bl - 8, by, br - bl + 16, 3), TRIM.lightened(0.2))
	for cx3 in [bl + 10.0, (bl + br) * 0.5, br - 10.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(cx3 - 10, by + 10), Vector2(cx3 + 10, by + 10), Vector2(cx3, by + 26)]), TRIM.darkened(0.15))
	draw_line(Vector2(bl - 6, by - 36), Vector2(br + 6, by - 36), IRON, 3.0)
	draw_line(Vector2(bl - 6, by - 6), Vector2(br + 6, by - 6), IRON, 2.0)
	var px := bl - 4.0
	var n := 0
	while px <= br + 6.0:
		draw_line(Vector2(px, by), Vector2(px, by - 36), IRON, 2.0)
		if n % 2 == 0 and px + 11.0 <= br + 6.0:
			draw_arc(Vector2(px + 5.5, by - 28), 4.0, 0.0, TAU, 10, IRON, 1.5)
		px += 11.0
		n += 1
