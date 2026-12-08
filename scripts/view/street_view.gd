extends Node2D
## Tymczasowa ulica: rząd kamienic z balkonami (w etapie 3 zastąpi ją generator modułów).

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const FACADES := ["#E8A15C", "#F2C46D", "#D9774B", "#EFD9A7", "#C96B4A", "#E7B98A"]
const SHUTTERS := ["#3E7B5E", "#4F8A6B", "#2F6B7A", "#7A4E2F"]
const TRIM := Color("#F4E6CC")
const IRON := Color("#3A3433")

## Każdy budynek: {x, w, h, facade, shutters, balcony_l, balcony_r, balcony_y, seed}
var buildings: Array = []


func add_building(b: Dictionary) -> void:
	buildings.append(b)
	queue_redraw()


func _draw() -> void:
	if buildings.is_empty():
		return
	var x0: float = buildings[0]["x"] - 1500.0
	var x1: float = buildings.back()["x"] + 2500.0
	draw_rect(Rect2(x0, 0, x1 - x0, 600), Color("#B89B7A"))
	draw_rect(Rect2(x0, 0, x1 - x0, 12), Color("#D8C3A5"))
	var stone := x0 - fmod(x0, 46.0)
	while stone < x1:
		draw_rect(Rect2(stone, 30, 40, 14), Color("#A88B6A"))
		draw_rect(Rect2(stone + 23, 52, 40, 14), Color("#A88B6A"))
		stone += 46.0
	for b in buildings:
		_draw_building(b)


func _draw_building(b: Dictionary) -> void:
	var x: float = b["x"]
	var w: float = b["w"]
	var h: float = b["h"]
	var facade: Color = b["facade"]
	var shutters: Color = b["shutters"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["seed"])

	draw_rect(Rect2(x, -h, w, h), facade)
	draw_rect(Rect2(x + w - 12, -h, 12, h), facade.darkened(0.12))
	draw_rect(Rect2(x - 8, -h - 14, w + 16, 16), TRIM)
	draw_rect(Rect2(x - 8, -h - 2, w + 16, 4), TRIM.darkened(0.2))
	draw_rect(Rect2(x, -36, w, 36), facade.darkened(0.08))

	var cols := maxi(1, int((w - 40.0) / 90.0))
	var step := w / float(cols)
	var floor_y := -110.0
	while -floor_y < h - 40.0:
		for i in cols:
			var cx := x + step * (i + 0.5)
			var lit := rng.randf() < 0.2
			draw_rect(Rect2(cx - 26, floor_y - 84, 52, 70), TRIM)
			draw_rect(Rect2(cx - 21, floor_y - 79, 42, 63), Color("#FFE9A8") if lit else Color("#3C5A73"))
			draw_line(Vector2(cx, floor_y - 79), Vector2(cx, floor_y - 16), TRIM, 2.0)
			draw_rect(Rect2(cx - 40, floor_y - 82, 13, 66), shutters)
			draw_rect(Rect2(cx + 27, floor_y - 82, 13, 66), shutters)
		floor_y -= 110.0

	var door_x := x + w * 0.5
	draw_rect(Rect2(door_x - 22, -64, 44, 64), Color("#6B4A2B"))
	draw_circle(Vector2(door_x, -64), 22.0, Color("#6B4A2B"))

	if rng.randf() < 0.45:
		var ly := -h + 60.0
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

	if rng.randf() < 0.35:
		var cx2 := x + rng.randf_range(30, w - 30)
		var cy := -h - 14.0
		var cat := Color("#2E2A2B")
		DrawUtil.ellipse(self, Vector2(cx2, cy - 9), Vector2(11, 8), cat)
		draw_circle(Vector2(cx2 + 9, cy - 19), 6.0, cat)
		draw_colored_polygon(PackedVector2Array([Vector2(cx2 + 5, cy - 23), Vector2(cx2 + 7, cy - 30), Vector2(cx2 + 10, cy - 24)]), cat)
		draw_colored_polygon(PackedVector2Array([Vector2(cx2 + 10, cy - 24), Vector2(cx2 + 13, cy - 30), Vector2(cx2 + 14, cy - 22)]), cat)
		draw_line(Vector2(cx2 - 10, cy - 6), Vector2(cx2 - 18, cy - 20), cat, 3.0)

	var bl: float = b["balcony_l"]
	var br: float = b["balcony_r"]
	var by: float = b["balcony_y"]
	draw_rect(Rect2(bl - 8, by, br - bl + 16, 10), TRIM.darkened(0.08))
	for cx3 in [bl + 10.0, (bl + br) * 0.5, br - 10.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(cx3 - 10, by + 10), Vector2(cx3 + 10, by + 10), Vector2(cx3, by + 26)]), TRIM.darkened(0.15))
	draw_line(Vector2(bl - 6, by - 36), Vector2(br + 6, by - 36), IRON, 3.0)
	var px := bl - 4.0
	while px <= br + 6.0:
		draw_line(Vector2(px, by), Vector2(px, by - 36), IRON, 2.0)
		px += 11.0
