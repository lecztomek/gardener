extends Node2D
## Jedna kamienica (wraz z kawałkiem ulicy przed nią). Rysowana RAZ – bez przerysowywania co klatkę.
## Wygląd zależy od danych miasta (paleta, szyldy, tabliczki, rekwizyty).

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const IRON := Color("#3A3433")

var b: Dictionary  # dane kamienicy (StreetView.make_building)
var pal: Dictionary  # kolory miasta (Color)
var rails_only := false  # tylko barierki (warstwa przed ogrodnikiem i doniczkami)


func _draw() -> void:
	if rails_only:
		var trim0: Color = pal["trim"]
		for bal in b["balconies"]:
			_draw_rail(float(bal["l"]), float(bal["r"]), float(bal["y"]), trim0)
		return
	_draw_ground()
	if not is_nan(float(b["lamp_x"])):
		_draw_lamp(float(b["lamp_x"]))
	_draw_building()
	match String(b.get("decor", "")):
		"lights":
			_draw_wisteria()
			_draw_festoon()
		"laundry":
			_draw_laundry()
		"market":
			_draw_market()
		"ruins":
			_draw_ruins()


func _font() -> Font:
	return ThemeDB.fallback_font


func _draw_ground() -> void:
	var gl: float = b["ground_l"]
	var gr: float = b["ground_r"]
	var ground: Color = pal["ground"]
	var cobble: Color = pal["cobble"]
	draw_rect(Rect2(gl, 0, gr - gl, 600), ground)
	draw_rect(Rect2(gl, 0, gr - gl, 12), pal["trim"].darkened(0.1))
	draw_rect(Rect2(gl, 12, gr - gl, 4), ground.darkened(0.3))
	# sampietrini – małe kwadratowe kostki układane w rzędy
	var row := 0
	var y := 24.0
	while y < 96.0:
		var x := gl - fmod(gl, 18.0) + (9.0 if row % 2 == 1 else 0.0)
		while x < gr:
			draw_rect(Rect2(x + 1, y, 15, 12), cobble if (int(x / 18.0) + row) % 3 != 0 else cobble.lightened(0.08))
			x += 18.0
		y += 15.0
		row += 1
	# krawężnik i chodnik po bliższej stronie (tu chodzą przechodnie z pierwszego planu)
	var walk: Color = pal["trim"].darkened(0.18)
	draw_rect(Rect2(gl, 97, gr - gl, 4), ground.darkened(0.35))
	draw_rect(Rect2(gl, 101, gr - gl, 8), pal["trim"].darkened(0.05))
	draw_rect(Rect2(gl, 109, gr - gl, 491), walk)
	var sx := gl - fmod(gl, 64.0)
	while sx < gr:
		draw_rect(Rect2(sx, 109, 2, 200), walk.darkened(0.12))
		sx += 64.0
	draw_rect(Rect2(gl, 150, gr - gl, 2), walk.darkened(0.12))


func _draw_lamp(x: float) -> void:
	var c := Color("#2F2B2C")
	draw_rect(Rect2(x - 3, -175, 6, 175), c)
	draw_rect(Rect2(x - 8, -12, 16, 12), c)
	draw_line(Vector2(x, -170), Vector2(x + 16, -182), c, 3.0)
	draw_circle(Vector2(x + 18, -170), 18.0, Color(1, 0.9, 0.5, 0.18))
	draw_rect(Rect2(x + 10, -180, 16, 20), Color("#FFE7A0"))
	draw_rect(Rect2(x + 8, -184, 20, 5), c)
	draw_rect(Rect2(x + 8, -161, 20, 4), c)


func _draw_building() -> void:
	var x: float = b["x"]
	var w: float = b["w"]
	var h: float = b["h"]
	var facade: Color = b["facade"]
	var shutters: Color = b["shutters"]
	var trim: Color = pal["trim"]
	var roof: Color = pal["roof"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["seed"])

	# bryła, cień, odpryski tynku, boniowanie
	draw_rect(Rect2(x, -h, w, h), facade)
	draw_rect(Rect2(x + w - 12, -h, 12, h), facade.darkened(0.12))
	for i in 5:
		var px := x + rng.randf_range(20, w - 60)
		var py := -rng.randf_range(60, h - 30)
		DrawUtil.ellipse(self, Vector2(px, py), Vector2(rng.randf_range(10, 26), rng.randf_range(5, 10)), facade.darkened(0.06), 10)
	var qy := 0.0
	var alt := false
	while qy > -h + 10.0:
		var qw := 22.0 if alt else 14.0
		draw_rect(Rect2(x, qy - 18, qw, 16), facade.lightened(0.12))
		draw_rect(Rect2(x + w - 12 - qw, qy - 18, qw, 16), facade.lightened(0.06))
		qy -= 20.0
		alt = not alt
	var fy := -110.0
	while -fy < h - 20.0:
		draw_rect(Rect2(x, fy - 2, w, 4), facade.darkened(0.08))
		fy -= 110.0

	# dach
	draw_rect(Rect2(x - 8, -h - 14, w + 16, 16), trim)
	draw_rect(Rect2(x - 8, -h - 2, w + 16, 4), trim.darkened(0.2))
	draw_rect(Rect2(x, -h + 2, w, 8), Color(0, 0, 0, 0.1))
	if b["tiles"]:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 14, -h - 14), Vector2(x + w + 14, -h - 14), Vector2(x + w - 6, -h - 40), Vector2(x + 6, -h - 40)]), roof)
		var tx := x - 10.0
		while tx < x + w + 10.0:
			draw_circle(Vector2(tx + 8, -h - 14), 8.0, roof.darkened(0.12))
			tx += 16.0
		draw_rect(Rect2(x + w * 0.7, -h - 64, 18, 34), facade.darkened(0.15))
		draw_rect(Rect2(x + w * 0.7 - 3, -h - 68, 24, 6), trim.darkened(0.1))
	else:
		# taras na dachu z balustradą
		var bx := x - 4.0
		while bx < x + w + 4.0:
			draw_rect(Rect2(bx, -h - 34, 6, 20), trim.darkened(0.05))
			bx += 12.0
		draw_rect(Rect2(x - 8, -h - 40, w + 16, 7), trim)

	# okna
	var cols := maxi(1, int((w - 40.0) / 90.0))
	var step := w / float(cols)
	var floor_y := -110.0
	while -floor_y < h - 40.0:
		for i in cols:
			var cx := x + step * (i + 0.5)
			var lit := rng.randf() < float(b.get("lit", 0.2))
			draw_rect(Rect2(cx - 26, floor_y - 86, 52, 72), trim)
			draw_rect(Rect2(cx - 30, floor_y - 92, 60, 8), trim.darkened(0.05))
			draw_rect(Rect2(cx - 21, floor_y - 81, 42, 65), Color("#FFE9A8") if lit else Color("#3C5A73"))
			draw_rect(Rect2(cx - 21, floor_y - 81, 42, 10), Color(1, 1, 1, 0.12))
			draw_line(Vector2(cx, floor_y - 81), Vector2(cx, floor_y - 16), trim, 2.0)
			if rng.randf() < 0.35:
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 21, floor_y - 81), Vector2(cx - 8, floor_y - 81), Vector2(cx - 21, floor_y - 40)]), Color("#F7F1E3"))
			var open_l := rng.randf() < 0.2
			draw_rect(Rect2(cx - (48 if open_l else 40), floor_y - 84, 13 if not open_l else 8, 68), shutters)
			draw_rect(Rect2(cx + 27, floor_y - 84, 13, 68), shutters)
			for sl in 6:
				draw_line(Vector2(cx + 28, floor_y - 78 + sl * 11), Vector2(cx + 39, floor_y - 78 + sl * 11), shutters.darkened(0.2), 1.0)
			draw_rect(Rect2(cx - 28, floor_y - 16, 56, 5), trim.darkened(0.1))
		floor_y -= 110.0

	# bluszcz spływający z dachu
	if b["ivy"]:
		var ix := x + rng.randf_range(10, w * 0.4)
		var iw := rng.randf_range(60, 120)
		var ivy := Color("#4F7A3A")
		var vx := ix
		while vx < ix + iw:
			var len := rng.randf_range(60, 200)
			var vy := -h + 4.0
			while vy < -h + len:
				DrawUtil.ellipse(self, Vector2(vx + sin(vy * 0.05) * 5.0, vy), Vector2(7, 5), ivy.lightened(rng.randf_range(-0.05, 0.12)), 8)
				vy += 8.0
			vx += 11.0

	# parter: sklep z markizą i szyldem albo brama
	draw_rect(Rect2(x, -40, w, 40), facade.darkened(0.08))
	var sign: String = b["sign"]
	if sign != "":
		var sx := x + 30.0
		var sw := w - 60.0
		draw_rect(Rect2(sx, -82, sw, 82), Color("#4A3A2C"))
		draw_rect(Rect2(sx + 8, -74, sw * 0.6, 58), Color("#88B7CF"))
		draw_rect(Rect2(sx + 8, -74, sw * 0.6, 14), Color(1, 1, 1, 0.2))
		draw_rect(Rect2(sx + sw * 0.6 + 20, -74, sw * 0.4 - 28, 74), Color("#6B4A2B"))
		# stolik z krzesłami przed lokalem
		var tx2 := sx + sw * 0.3
		draw_rect(Rect2(tx2 - 16, -26, 32, 4), Color("#EDE6DA"))
		draw_rect(Rect2(tx2 - 2, -26, 4, 26), Color("#555555"))
		draw_line(Vector2(tx2 - 26, 0), Vector2(tx2 - 26, -30), IRON, 2.0)
		draw_line(Vector2(tx2 + 26, 0), Vector2(tx2 + 26, -30), IRON, 2.0)
		draw_rect(Rect2(tx2 - 34, -16, 12, 3), IRON)
		draw_rect(Rect2(tx2 + 22, -16, 12, 3), IRON)
		# markiza w paski
		var aw: Color = b["awning"]
		var ay := -92.0
		var stripes := int(sw / 22.0)
		for s in stripes:
			var c := aw if s % 2 == 0 else Color("#FFF6E5")
			var sx0 := sx - 8 + s * (sw + 16) / stripes
			var sx1 := sx - 8 + (s + 1) * (sw + 16) / stripes
			draw_colored_polygon(PackedVector2Array([Vector2(sx0 + 6, ay - 20), Vector2(sx1 + 6, ay - 20), Vector2(sx1, ay + 6), Vector2(sx0, ay + 6)]), c)
			draw_circle(Vector2((sx0 + sx1) * 0.5, ay + 6), (sx1 - sx0) * 0.5, c)
		# szyld nad witryną (pod markizą)
		var font := _font()
		draw_rect(Rect2(sx + 8, -78, sw * 0.6, 22), aw.darkened(0.45))
		draw_string(font, Vector2(sx + 8, -61), sign, HORIZONTAL_ALIGNMENT_CENTER, sw * 0.6, 16, Color("#F7E7B4"))
	else:
		var door_x := x + w * 0.5
		draw_rect(Rect2(door_x - 26, -70, 52, 70), trim.darkened(0.05))
		draw_rect(Rect2(door_x - 22, -64, 44, 64), Color("#6B4A2B"))
		draw_circle(Vector2(door_x, -64), 22.0, Color("#6B4A2B"))
		draw_line(Vector2(door_x, -80), Vector2(door_x, 0), Color("#5A3B22"), 2.0)

	# marmurowa tabliczka z nazwą ulicy
	var plaque: String = b["plaque"]
	if plaque != "":
		var font2 := _font()
		var pw := float(font2.get_string_size(plaque, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 18.0
		var px2 := x + 26.0
		var py2 := -66.0
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("#F4F1EA")
		plate.set_corner_radius_all(4)
		plate.border_color = Color("#B8B0A3")
		plate.set_border_width_all(2)
		draw_style_box(plate, Rect2(px2, py2, pw, 22))
		draw_string(font2, Vector2(px2 + 9, py2 + 16), plaque, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#2B2B2B"))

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
	if rng.randf() < 0.3:
		var cx2 := x + rng.randf_range(30, w * 0.6)
		var cy := -h - 14.0 - (26.0 if not b["tiles"] else 0.0)
		var cat := Color("#2E2A2B")
		DrawUtil.ellipse(self, Vector2(cx2, cy - 9), Vector2(11, 8), cat)
		draw_circle(Vector2(cx2 + 9, cy - 19), 6.0, cat)
		draw_colored_polygon(PackedVector2Array([Vector2(cx2 + 5, cy - 23), Vector2(cx2 + 7, cy - 30), Vector2(cx2 + 10, cy - 24)]), cat)
		draw_colored_polygon(PackedVector2Array([Vector2(cx2 + 10, cy - 24), Vector2(cx2 + 13, cy - 30), Vector2(cx2 + 14, cy - 22)]), cat)
		draw_line(Vector2(cx2 - 10, cy - 6), Vector2(cx2 - 18, cy - 20), cat, 3.0)

	# rekwizyty uliczne
	var vespa: Variant = b["vespa"]
	if vespa != null:
		_draw_vespa(Vector2(x + w - 70.0, 0), vespa)
	if b["nasone"]:
		_draw_nasone(Vector2(x - 26.0, 0))

	for bal in b["balconies"]:
		_draw_balcony(float(bal["l"]), float(bal["r"]), float(bal["y"]), trim)


func _draw_balcony(bl: float, br: float, by: float, trim: Color) -> void:
	draw_rect(Rect2(bl - 8, by + 10, br - bl + 16, 18), Color(0, 0, 0, 0.12))
	draw_rect(Rect2(bl - 8, by, br - bl + 16, 10), trim.darkened(0.08))
	draw_rect(Rect2(bl - 8, by, br - bl + 16, 3), trim.lightened(0.2))
	for cx3 in [bl + 10.0, (bl + br) * 0.5, br - 10.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(cx3 - 10, by + 10), Vector2(cx3 + 10, by + 10), Vector2(cx3, by + 26)]), trim.darkened(0.15))


## Sama barierka – rysowana na osobnej warstwie, przed doniczkami i ogrodnikiem.
func _draw_rail(bl: float, br: float, by: float, trim: Color) -> void:
	match String(b.get("balcony", "curls")):
		"stone":
			_balustrade(bl, br, by, trim)
			return
		"bars":
			_bars(bl, br, by, IRON, false)
			return
		"painted":
			_bars(bl, br, by, Color("#2F6B4F"), true)
			return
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


## Kamienna balustrada z tralkami (Ghetto, Navona, Watykan).
func _balustrade(bl: float, br: float, by: float, trim: Color) -> void:
	var stone := trim.lightened(0.05)
	var shade := trim.darkened(0.22)
	draw_rect(Rect2(bl - 8, by - 40, br - bl + 16, 8), stone)
	draw_rect(Rect2(bl - 8, by - 33, br - bl + 16, 2), shade)
	draw_rect(Rect2(bl - 8, by - 6, br - bl + 16, 6), stone)
	var px := bl + 2.0
	while px <= br - 2.0:
		DrawUtil.ellipse(self, Vector2(px, by - 14), Vector2(5.5, 8), shade, 10)
		DrawUtil.ellipse(self, Vector2(px, by - 15), Vector2(4.5, 7), stone, 10)
		draw_rect(Rect2(px - 2.5, by - 32, 5, 12), stone)
		draw_rect(Rect2(px + 1, by - 32, 1.5, 12), shade)
		px += 14.0
	for cx in [bl - 4.0, br + 4.0]:
		draw_rect(Rect2(cx - 7, by - 44, 14, 44), stone)
		draw_rect(Rect2(cx + 3, by - 44, 4, 44), shade)


## Proste pręty (Monti) albo malowana na zielono krata z donicami-skrzynkami (Colosseo, Campo).
func _bars(bl: float, br: float, by: float, col: Color, boxes: bool) -> void:
	draw_line(Vector2(bl - 6, by - 38), Vector2(br + 6, by - 38), col, 4.0)
	draw_line(Vector2(bl - 6, by - 4), Vector2(br + 6, by - 4), col, 2.0)
	var px := bl - 4.0
	while px <= br + 6.0:
		draw_line(Vector2(px, by), Vector2(px, by - 38), col, 2.0)
		px += 8.0 if not boxes else 12.0
	if boxes:
		draw_line(Vector2(bl - 6, by - 20), Vector2(br + 6, by - 20), col, 2.0)
		var r := _decor_rng()
		var bx := bl + 4.0
		while bx < br - 60.0:
			if r.randf() < 0.5:
				draw_rect(Rect2(bx, by - 50, 50, 12), Color("#8A5A35"))
				for m in 7:
					draw_circle(Vector2(bx + 4 + m * 7, by - 52), 4.0, Color("#4E8A3C"))
					if m % 2 == 0:
						draw_circle(Vector2(bx + 4 + m * 7, by - 55), 2.6, [Color("#E8423F"), Color("#F5B8C8"), Color("#FFFFFF")][r.randi() % 3])
			bx += 90.0


func _draw_vespa(p: Vector2, c: Color) -> void:
	var tire := Color("#222222")
	draw_circle(p + Vector2(-22, -10), 10.0, tire)
	draw_circle(p + Vector2(24, -10), 10.0, tire)
	draw_circle(p + Vector2(-22, -10), 4.0, Color("#999999"))
	draw_circle(p + Vector2(24, -10), 4.0, Color("#999999"))
	DrawUtil.ellipse(self, p + Vector2(-14, -22), Vector2(20, 12), c)
	draw_rect(Rect2(p.x - 10, p.y - 22, 30, 8), c)
	draw_colored_polygon(PackedVector2Array([p + Vector2(18, -18), p + Vector2(30, -18), p + Vector2(26, -52), p + Vector2(20, -52)]), c)
	draw_line(p + Vector2(18, -52), p + Vector2(34, -56), Color("#333333"), 3.0)
	DrawUtil.ellipse(self, p + Vector2(-12, -36), Vector2(14, 5), Color("#5A3B24"))
	draw_circle(p + Vector2(30, -46), 3.5, Color("#FFF3C4"))


func _draw_nasone(p: Vector2) -> void:
	var iron := Color("#4A4E4D")
	draw_rect(Rect2(p.x - 9, p.y - 70, 18, 70), iron)
	draw_circle(Vector2(p.x, p.y - 70), 9.0, iron)
	draw_rect(Rect2(p.x - 12, p.y - 6, 24, 6), iron.darkened(0.2))
	draw_line(p + Vector2(8, -44), p + Vector2(16, -38), iron, 3.0)
	draw_line(p + Vector2(16, -37), p + Vector2(17, -4), Color(0.6, 0.8, 1.0, 0.8), 2.0)
	DrawUtil.ellipse(self, p + Vector2(18, -2), Vector2(8, 2), Color(0.6, 0.8, 1.0, 0.6))


# ------------------------------------------------------------------ znaki rozpoznawcze dzielnic

func _decor_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(b["seed"]) + 991
	return r


## Trastevere: girlandy żarówek przeciągnięte nad ulicą między kamienicami.
func _draw_festoon() -> void:
	var x: float = b["x"]
	var w: float = b["w"]
	var h: float = b["h"]
	var r := _decor_rng()
	var rows := [-205.0] if h < 360.0 else [-205.0, -315.0]
	for y0 in rows:
		var a := Vector2(x - 40.0, y0 - 18.0)
		var c := Vector2(x + w + 40.0, y0 - 18.0)
		var sag := r.randf_range(26.0, 40.0)
		var pts := PackedVector2Array()
		for i in 25:
			var t := float(i) / 24.0
			pts.append(a.lerp(c, t) + Vector2(0, sin(t * PI) * sag))
		draw_polyline(pts, Color("#2E2622"), 2.0)
		var n := int((c.x - a.x) / 30.0)
		for i in n:
			var t := (float(i) + 0.5) / float(n)
			var p := a.lerp(c, t) + Vector2(0, sin(t * PI) * sag + 6.0)
			draw_circle(p, 10.0, Color(1.0, 0.85, 0.45, 0.22))
			draw_circle(p, 4.5, Color("#FFE9A0"))
			draw_circle(p + Vector2(-1, -1), 1.8, Color.WHITE)


## Trastevere: fioletowa glicynia zwisająca spod balkonów i z narożników.
func _draw_wisteria() -> void:
	var x: float = b["x"]
	var w: float = b["w"]
	var r := _decor_rng()
	for bal in b["balconies"]:
		if r.randf() < 0.35:
			continue
		var y := float(bal["y"]) + 14.0
		var cx := r.randf_range(float(bal["l"]) + 30.0, float(bal["r"]) - 30.0)
		for k in 7:
			var px := cx + (k - 3) * 11.0 + r.randf_range(-3, 3)
			var len := r.randf_range(22.0, 48.0)
			draw_line(Vector2(px, y), Vector2(px + 2, y + len * 0.4), Color("#5F7F3A"), 2.0)
			var yy := y + 4.0
			while yy < y + len:
				var rad := lerpf(5.5, 2.5, (yy - y) / len)
				var col := Color("#9C6FCF").lerp(Color("#D8B8F0"), r.randf() * 0.6)
				draw_circle(Vector2(px + sin(yy * 0.2) * 2.0, yy), rad, col)
				yy += 4.5
		for k in 5:
			DrawUtil.ellipse(self, Vector2(cx + (k - 2) * 14.0, y - 2), Vector2(9, 5), Color("#5F8F3A"), 10)


## Monti: sznury z praniem rozwieszone przez fasadę.
func _draw_laundry() -> void:
	var x: float = b["x"]
	var w: float = b["w"]
	var h: float = b["h"]
	var r := _decor_rng()
	var rows := [-170.0]
	if h >= 360.0:
		rows.append(-280.0)
	var cloth := [Color("#F4F1E8"), Color("#E8573C"), Color("#3E7BB8"), Color("#F2B33D"), Color("#B85C9E"), Color("#9ED3C6"), Color("#FFFFFF")]
	for y0 in rows:
		var a := Vector2(x + 6.0, y0)
		var c := Vector2(x + w - 6.0, y0)
		var sag := 16.0
		var pts := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			pts.append(a.lerp(c, t) + Vector2(0, sin(t * PI) * sag))
		draw_polyline(pts, Color("#6B5E54"), 1.5)
		var px := a.x + 20.0
		while px < c.x - 30.0:
			var t := (px - a.x) / (c.x - a.x)
			var top := Vector2(px, y0 + sin(t * PI) * sag)
			var col: Color = cloth[r.randi() % cloth.size()]
			var kind := r.randi() % 3
			var line := col.darkened(0.35)
			match kind:
				0:  # koszulka
					var poly := PackedVector2Array([top + Vector2(-14, 0), top + Vector2(14, 0), top + Vector2(20, 10), top + Vector2(12, 12), top + Vector2(12, 36), top + Vector2(-12, 36), top + Vector2(-12, 12), top + Vector2(-20, 10)])
					draw_colored_polygon(poly, col)
					poly.append(poly[0])
					draw_polyline(poly, line, 1.5)
					px += 44.0
				1:  # prześcieradło
					var sw := r.randf_range(36, 56)
					draw_rect(Rect2(top + Vector2(-2, 0), Vector2(sw, 46)), col)
					draw_rect(Rect2(top + Vector2(-2, 0), Vector2(sw, 46)), line, false, 1.5)
					draw_line(top + Vector2(sw * 0.5, 4), top + Vector2(sw * 0.5, 44), col.darkened(0.08), 2.0)
					px += sw + 14.0
				_:  # skarpety
					for s in 2:
						var o := top + Vector2(s * 12.0, 0)
						draw_rect(Rect2(o, Vector2(7, 16)), col)
						draw_rect(Rect2(o + Vector2(0, 12), Vector2(12, 6)), col)
					px += 34.0
			draw_rect(Rect2(top + Vector2(-2, -3), Vector2(4, 6)), Color("#C9A877"))


## Campo de' Fiori: stragany z kwiatami, owocami i białymi parasolami.
func _draw_market() -> void:
	var x: float = b["x"]
	var w: float = b["w"]
	var r := _decor_rng()
	var n := 1 if w < 360.0 else 2
	for i in n:
		var sx := x + w * (0.12 + 0.48 * i) + r.randf_range(0, 30)
		var sw := 120.0
		var wood := Color("#8A5A35")
		# parasol
		var top := Vector2(sx + sw * 0.5, -150)
		var canvas := Color("#F7F3EA") if r.randf() < 0.6 else Color("#E8573C")
		draw_line(top, Vector2(top.x, 0), Color("#5B4636"), 3.0)
		var um := PackedVector2Array()
		for k in 13:
			var a := PI + PI * float(k) / 12.0
			um.append(top + Vector2(cos(a) * 82.0, sin(a) * 26.0 + 22.0))
		draw_colored_polygon(um, canvas.darkened(0.25))
		var um2 := PackedVector2Array()
		for k in 13:
			var a := PI + PI * float(k) / 12.0
			um2.append(top + Vector2(cos(a) * 79.0, sin(a) * 24.0 + 21.0))
		draw_colored_polygon(um2, canvas)
		for k in 6:
			var ex := top.x - 79.0 + k * 31.6
			draw_circle(Vector2(ex + 15.8, top.y + 22), 15.8, canvas)
		# stół i skrzynki
		draw_rect(Rect2(sx, -44, sw, 8), wood)
		draw_line(Vector2(sx + 8, -36), Vector2(sx + 8, 0), wood.darkened(0.2), 4.0)
		draw_line(Vector2(sx + sw - 8, -36), Vector2(sx + sw - 8, 0), wood.darkened(0.2), 4.0)
		var goods := [Color("#E8423F"), Color("#F2C14E"), Color("#9B7FD4"), Color("#F5B8C8"), Color("#6AA35B"), Color("#F28C38")]
		for k in 4:
			var cx := sx + 6 + k * 28.0
			draw_rect(Rect2(cx, -62, 26, 18), Color("#B88A5C"))
			draw_rect(Rect2(cx, -62, 26, 18), wood.darkened(0.3), false, 1.0)
			var g: Color = goods[r.randi() % goods.size()]
			for m in 5:
				draw_circle(Vector2(cx + 4 + m * 4.5, -64 - (m % 2) * 3.0), 4.0, g)
		# wiadra z kwiatami pod stołem
		for k in 2:
			var bx := sx + 20 + k * 60.0
			draw_rect(Rect2(bx, -20, 22, 20), Color("#8FA3AD"))
			var f: Color = goods[r.randi() % goods.size()]
			for m in 6:
				draw_line(Vector2(bx + 11, -20), Vector2(bx + 2 + m * 3.6, -38), Color("#4E8A3C"), 1.5)
				draw_circle(Vector2(bx + 2 + m * 3.6, -40), 3.2, f)


## Ghetto: fragmenty antycznych kolumn (Portyk Oktawii) między kamienicami.
func _draw_ruins() -> void:
	var x: float = b["x"]
	var gl: float = b["ground_l"]
	var r := _decor_rng()
	if r.randf() < 0.35:
		return
	var stone := Color("#E6DCC8")
	var shade := Color("#BFB29A")
	var bx := gl + 34.0
	var heights := [230.0, 250.0, r.randf_range(120.0, 190.0)]
	for i in 3:
		var cx := bx + i * 52.0
		var hh: float = heights[i]
		draw_rect(Rect2(cx - 15, -hh, 30, hh), stone)
		for f in 4:
			draw_line(Vector2(cx - 9 + f * 6, -hh + 6), Vector2(cx - 9 + f * 6, -6), shade, 2.0)
		draw_rect(Rect2(cx - 20, -12, 40, 12), shade)
		draw_rect(Rect2(cx - 19, -hh - 10, 38, 10), stone.darkened(0.05))
		draw_rect(Rect2(cx - 17, -hh - 16, 34, 6), shade)
		if i == 2:
			# złamany wierzchołek
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 15, -hh), Vector2(cx + 15, -hh), Vector2(cx + 15, -hh - 8), Vector2(cx + 2, -hh - 2), Vector2(cx - 8, -hh - 10)]), stone)
	# belkowanie nad pierwszymi dwiema kolumnami, odłamane z prawej
	draw_colored_polygon(PackedVector2Array([Vector2(bx - 26, -266), Vector2(bx + 74, -266), Vector2(bx + 82, -252), Vector2(bx + 70, -240), Vector2(bx - 26, -240)]), stone)
	draw_line(Vector2(bx - 26, -253), Vector2(bx + 76, -253), shade, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(bx - 30, -266), Vector2(bx + 20, -296), Vector2(bx + 66, -266)]), stone.darkened(0.03))
	DrawUtil.ellipse(self, Vector2(bx + 60, -6), Vector2(70, 8), Color(0, 0, 0, 0.12), 16)
