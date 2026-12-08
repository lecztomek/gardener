extends Node2D
## Roślina w doniczce. Punkt (0,0) = dół doniczki.
## Animacje: kołysanie, „podskok” przy cięciu, spadające liście, rozkwit z poświatą, więdnięcie.
## Wygląd NIE zdradza, ile cięć potrzeba – każdy egzemplarz gatunku startuje tak samo.

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const POT := Color("#C8693E")
const POT_RIM := Color("#A9532F")
const DEAD := Color("#8A6B3F")

var species: Dictionary = {}
var cuts := 0
var bloomed := false
var damaged := false
var confirmed := false
var confirmed_ok := false

var _t := 0.0
var _phase := 0.0
var _squash := 0.0
var _glow := 0.0
var _bloom_k := 0.0  # 0..1 płynne otwieranie kwiatów
var _hop := 0.0
var _pop := 0.0
var _leaves: Array = []
var _sparkles: Array = []
var _foliage := Color.GREEN
var _flower := Color.RED


func setup(p_species: Dictionary, seed_value: int) -> void:
	species = p_species
	_foliage = DrawUtil.color_of(species.get("foliage"), Color("#4E9A45"))
	_flower = DrawUtil.color_of(species.get("flower"), Color("#E8423F"))
	_phase = float(seed_value % 97) * 0.37


func on_cut() -> void:
	cuts += 1
	_squash = 1.0
	for i in 5:
		_leaves.append({
			"p": Vector2(randf_range(-16, 16), randf_range(-70, -40)),
			"v": Vector2(randf_range(-90, 90), randf_range(-160, -60)),
			"r": randf() * TAU, "w": randf_range(-8, 8), "life": 1.0,
		})


func set_bloomed() -> void:
	bloomed = true
	_glow = 1.0
	_hop = 1.0
	_pop = 1.0
	_burst(10, Color(1.0, 0.95, 0.5))


func set_damaged() -> void:
	damaged = true
	bloomed = false
	_squash = 1.0
	for i in 7:
		_leaves.append({
			"p": Vector2(randf_range(-18, 18), randf_range(-75, -45)),
			"v": Vector2(randf_range(-70, 70), randf_range(-120, -30)),
			"r": randf() * TAU, "w": randf_range(-10, 10), "life": 1.3, "petal": true,
		})


func on_confirmed(ok: bool) -> void:
	confirmed = true
	confirmed_ok = ok
	if ok:
		_hop = 1.0
		_burst(6, _flower.lightened(0.3))


func _burst(n: int, c: Color) -> void:
	for i in n:
		var a := randf() * TAU
		_sparkles.append({"p": Vector2(0, -50), "v": Vector2(cos(a), sin(a)) * randf_range(80, 170), "life": 1.0, "c": c})


func _process(delta: float) -> void:
	_t += delta
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	_hop = move_toward(_hop, 0.0, delta * 3.0)
	_pop = move_toward(_pop, 0.0, delta * 2.5)
	_bloom_k = move_toward(_bloom_k, 1.0 if bloomed else 0.0, delta * 4.0)
	if not bloomed:
		_glow = move_toward(_glow, 0.0, delta * 2.0)
	for l in _leaves:
		l["v"] = l["v"] * (1.0 - 2.0 * delta) + Vector2(0, 420) * delta
		l["p"] = l["p"] + l["v"] * delta
		l["r"] = l["r"] + l["w"] * delta
		l["life"] = l["life"] - delta * 0.9
	_leaves = _leaves.filter(func(l): return l["life"] > 0.0)
	for s in _sparkles:
		s["v"] = s["v"] * (1.0 - 3.0 * delta)
		s["p"] = s["p"] + s["v"] * delta
		s["life"] = s["life"] - delta * 1.6
	_sparkles = _sparkles.filter(func(s): return s["life"] > 0.0)
	queue_redraw()


func _draw() -> void:
	var trim := 1.0 - minf(float(cuts), 6.0) * 0.045
	var sway := sin(_t * 1.8 + _phase) * 0.05
	if damaged:
		sway = 0.12 + sin(_t * 1.2 + _phase) * 0.02  # zwiędła, przechylona
	var hop_y := -sin(_hop * PI) * 8.0

	if bloomed or _glow > 0.01:
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		var a := (0.22 + 0.14 * pulse) if bloomed else 0.3 * _glow
		DrawUtil.ellipse(self, Vector2(0, -46 + hop_y), Vector2(46, 50), Color(1.0, 0.95, 0.55, a))

	var pot := PackedVector2Array([Vector2(-15, -24), Vector2(15, -24), Vector2(11, 0), Vector2(-11, 0)])
	draw_colored_polygon(pot, POT)
	draw_rect(Rect2(-17, -29, 34, 7), POT_RIM)
	draw_rect(Rect2(-14, -22, 4, 18), POT.lightened(0.15))

	var sq := 1.0 + _squash * 0.14
	var pop := 1.0 + sin(_pop * PI) * 0.22 * _pop
	draw_set_transform(Vector2(0, -27 + hop_y), sway, Vector2(trim * sq * pop, trim / sq * pop))
	var fol := _foliage
	var flw := _flower
	if damaged:
		fol = fol.lerp(DEAD, 0.65)
		flw = flw.lerp(DEAD, 0.75)
	else:
		flw = flw.darkened(0.35 * (1.0 - _bloom_k))
	_draw_shape(String(species.get("shape", "round")), fol, flw, _bloom_k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for l in _leaves:
		var c := _flower if l.get("petal", false) else _foliage
		c.a = clampf(l["life"], 0.0, 1.0)
		draw_set_transform(l["p"], l["r"], Vector2.ONE)
		DrawUtil.ellipse(self, Vector2.ZERO, Vector2(5, 2.4), c, 10)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for s in _sparkles:
		var c: Color = s["c"]
		c.a = clampf(s["life"], 0.0, 1.0)
		draw_colored_polygon(DrawUtil.star_points(s["p"], 5.0, 2.0), c)


func _draw_shape(shape: String, fol: Color, flw: Color, k: float) -> void:
	match shape:
		"spiky":
			DrawUtil.ellipse(self, Vector2(0, -6), Vector2(17, 8), fol.darkened(0.1))
			for i in 7:
				var x := -15.0 + i * 5.0
				var top := Vector2(x * 1.3, -40.0 - float(i % 3) * 7.0)
				draw_line(Vector2(x * 0.4, -2), top, fol, 2.5)
				DrawUtil.ellipse(self, top + Vector2(0, -4), Vector2(2.2 + k * 1.4, 5.0 + k * 3.0), flw, 10)
		"rose":
			DrawUtil.ellipse(self, Vector2(-11, -14), Vector2(13, 12), fol.darkened(0.05))
			DrawUtil.ellipse(self, Vector2(11, -16), Vector2(13, 12), fol.darkened(0.05))
			DrawUtil.ellipse(self, Vector2(0, -27), Vector2(14, 13), fol)
			for c in [Vector2(-9, -30), Vector2(10, -32), Vector2(0, -42)]:
				if k > 0.05:
					draw_circle(c, 3.5 + 4.0 * k, flw)
					draw_circle(c + Vector2(0.5, -0.5), 1.5 + 2.0 * k, flw.darkened(0.25))
				else:
					DrawUtil.ellipse(self, c, Vector2(3, 5), flw, 10)
		"cactus":
			draw_rect(Rect2(-9, -40, 18, 40), fol)
			DrawUtil.ellipse(self, Vector2(0, -40), Vector2(9, 9), fol)
			draw_rect(Rect2(9, -24, 9, 6), fol)
			draw_rect(Rect2(14, -36, 6, 14), fol)
			draw_rect(Rect2(-18, -20, 9, 6), fol)
			draw_rect(Rect2(-20, -30, 6, 12), fol)
			for y in [-34, -24, -14, -6]:
				draw_line(Vector2(-10, y), Vector2(-13, y - 2), fol.lightened(0.4), 1.0)
				draw_line(Vector2(10, y), Vector2(13, y - 2), fol.lightened(0.4), 1.0)
			if k > 0.05:
				draw_circle(Vector2(0, -50), 3.0 + 3.0 * k, flw)
		"cluster":
			DrawUtil.ellipse(self, Vector2(0, -18), Vector2(22, 15), fol)
			for c in [Vector2(-11, -30), Vector2(11, -30), Vector2(0, -42)]:
				draw_circle(c, 7.0 + 5.0 * k, flw)
				draw_circle(c + Vector2(-2, -2), 3.0 + 2.0 * k, flw.lightened(0.25))
		"bonsai":
			var trunk := Color("#6B4A2B")
			draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(-5, -12), Vector2(4, -24), Vector2(-2, -34)]), trunk, 6.0)
			DrawUtil.ellipse(self, Vector2(-15, -30), Vector2(13, 7), fol)
			DrawUtil.ellipse(self, Vector2(14, -26), Vector2(12, 6), fol)
			DrawUtil.ellipse(self, Vector2(0, -42), Vector2(15, 8), fol.lightened(0.05))
			if k > 0.05:
				for c in [Vector2(-18, -33), Vector2(-9, -31), Vector2(12, -29), Vector2(-4, -45), Vector2(6, -44)]:
					draw_circle(c, 1.5 + 1.5 * k, flw)
		_:  # round – pelargonia
			DrawUtil.ellipse(self, Vector2(-11, -14), Vector2(14, 12), fol)
			DrawUtil.ellipse(self, Vector2(11, -14), Vector2(14, 12), fol)
			DrawUtil.ellipse(self, Vector2(0, -25), Vector2(15, 13), fol.lightened(0.08))
			for c in [Vector2(-10, -32), Vector2(9, -36), Vector2(0, -45)]:
				var r := 2.5 + 2.5 * k
				for j in 5:
					var a := TAU * float(j) / 5.0
					draw_circle(c + Vector2(cos(a), sin(a)) * r, r, flw)
				draw_circle(c, r * 0.6, flw.lightened(0.3))
