extends Node2D
## Życie na pierwszym planie: motyle krążące wokół balkonów i obłoczki kurzu.

var camera: Camera2D
var _t := 0.0
var _butterflies: Array = []
var _puffs: Array = []


func _ready() -> void:
	var colors := [Color("#FFD84D"), Color("#FFFFFF"), Color("#8EC9FF")]
	for i in 3:
		_butterflies.append({"anchor": Vector2.ZERO, "ph": randf() * TAU, "c": colors[i], "speed": randf_range(0.6, 1.0), "init": false, "dx": 120.0 + i * 160.0})


func puff(at: Vector2, count: int = 5) -> void:
	for i in count:
		_puffs.append({"p": at + Vector2(randf_range(-8, 8), randf_range(-4, 0)), "v": Vector2(randf_range(-50, 50), randf_range(-40, -10)), "life": 1.0, "r": randf_range(4, 8)})


func _process(delta: float) -> void:
	_t += delta
	if camera:
		var cam := camera.get_screen_center_position()
		for b in _butterflies:
			var target := Vector2(cam.x + float(b["dx"]) - 260.0, -190.0)
			if not b["init"]:
				b["anchor"] = target
				b["init"] = true
			b["anchor"] = (b["anchor"] as Vector2).lerp(target, delta * 0.3)
	for p in _puffs:
		p["p"] = p["p"] + p["v"] * delta
		p["v"] = p["v"] * (1.0 - 3.0 * delta)
		p["life"] = p["life"] - delta * 1.8
	_puffs = _puffs.filter(func(p): return p["life"] > 0.0)
	queue_redraw()


func _draw() -> void:
	for b in _butterflies:
		var tt := _t * float(b["speed"]) + float(b["ph"])
		var pos: Vector2 = b["anchor"] + Vector2(sin(tt * 0.9) * 90.0, sin(tt * 1.7) * 40.0 + cos(tt * 0.6) * 20.0)
		var flap := absf(sin(_t * 16.0 + float(b["ph"])))
		var c: Color = b["c"]
		var w := 7.0 * (0.25 + 0.75 * flap)
		_ellipse(pos + Vector2(-w * 0.6, -3), Vector2(w, 5.5), c)
		_ellipse(pos + Vector2(w * 0.6, -3), Vector2(w, 5.5), c)
		_ellipse(pos + Vector2(-w * 0.45, 3), Vector2(w * 0.7, 3.5), c.darkened(0.1))
		_ellipse(pos + Vector2(w * 0.45, 3), Vector2(w * 0.7, 3.5), c.darkened(0.1))
		draw_line(pos + Vector2(0, -5), pos + Vector2(0, 5), Color("#3A3433"), 2.0)
	for p in _puffs:
		draw_circle(p["p"], float(p["r"]) * (1.5 - float(p["life"]) * 0.5), Color(0.92, 0.86, 0.76, 0.7 * float(p["life"])))


func _ellipse(c: Vector2, rad: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * float(i) / 14.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	draw_colored_polygon(pts, col)
