extends Node2D
## Roślina w doniczce. Punkt (0,0) = dół doniczki.
## Wydajność: kołysanie/podskok/ściśnięcie to transformacje węzła liści (bez przerysowania);
## liście są przerysowywane tylko, gdy zmienia się ich wygląd (cięcie, rozkwit, uschnięcie).
## Wygląd NIE zdradza, ile cięć potrzeba – każdy egzemplarz gatunku startuje tak samo.

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const Baked = preload("res://scripts/view/baked.gd")
const POT := Color("#C8693E")
const POT_RIM := Color("#A9532F")
const DEAD := Color("#8A6B3F")
const OUTLINE := Color(0.2, 0.12, 0.08, 0.55)

var species: Dictionary = {}
var cuts := 0
var bloomed := false
var damaged := false
var confirmed := false
var confirmed_ok := false

var _t := 0.0
var _phase := 0.0
var _squash := 0.0
var _hop := 0.0
var _pop := 0.0
var _glow := 0.0
var _bloom_k := 0.0
var _drawn_bloom_k := -1.0
var _leaves: Array = []
var _sparkles: Array = []
var _foliage := Color.GREEN
var _flower := Color.RED

var _glow_node: Node2D
var _fol_node: Node2D
var _fol_bake
var _pot_node: Node2D
var _fx_node: Node2D


## Styl doniczki zależny od dzielnicy: terracotta, majolika, cynk, kamień, zielona glazura.
var pot_style := "terracotta"
## Skrzynka zawieszona na zewnątrz barierki (haki na poręczy). (0,0) = dno skrzynki.
var hanging := false


func setup(p_species: Dictionary, seed_value: int) -> void:
	species = p_species
	_foliage = DrawUtil.color_of(species.get("foliage"), Color("#4E9A45"))
	_flower = DrawUtil.color_of(species.get("flower"), Color("#E8423F"))
	_phase = float(seed_value % 97) * 0.37


func _ready() -> void:
	_glow_node = Node2D.new()
	_glow_node.show_behind_parent = true
	_glow_node.draw.connect(_draw_glow)
	_glow_node.modulate.a = 0.0
	add_child(_glow_node)
	_pot_node = Node2D.new()
	_pot_node.draw.connect(_draw_pot)
	var pot_bake = Baked.new()
	pot_bake.setup(_pot_node, Rect2(-26, -46, 52, 52), 1.3)
	add_child(pot_bake)
	# liście rysowane raz do tekstury (przerysowanie tylko przy zmianie wyglądu)
	_fol_node = Node2D.new()
	_fol_node.draw.connect(_draw_foliage)
	_fol_bake = Baked.new()
	_fol_bake.setup(_fol_node, Rect2(-64, -118, 128, 140), 1.3)
	_fol_bake.position = Vector2(0, -27)
	add_child(_fol_bake)
	_fx_node = Node2D.new()
	_fx_node.draw.connect(_draw_fx)
	add_child(_fx_node)


func on_cut() -> void:
	cuts += 1
	_squash = 1.0
	for i in 5:
		_leaves.append({
			"p": Vector2(randf_range(-16, 16), randf_range(-70, -40)),
			"v": Vector2(randf_range(-90, 90), randf_range(-160, -60)),
			"r": randf() * TAU, "w": randf_range(-8, 8), "life": 1.0, "petal": false,
		})
	_refol()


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
	_refol()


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
	if absf(_bloom_k - _drawn_bloom_k) > 0.001:
		_refol()
	if not bloomed:
		_glow = move_toward(_glow, 0.0, delta * 2.0)

	# transformacje liści zamiast przerysowania
	var trim := 1.0 - minf(float(cuts), 6.0) * 0.045
	var sway := sin(_t * 1.8 + _phase) * 0.05
	if damaged:
		sway = 0.12 + sin(_t * 1.2 + _phase) * 0.02
	var sq := 1.0 + _squash * 0.14
	var pop := 1.0 + sin(_pop * PI) * 0.22 * _pop
	_fol_bake.position = Vector2(0, -27 - sin(_hop * PI) * 8.0)
	_fol_bake.rotation = sway
	_fol_bake.scale = Vector2(trim * sq * pop, trim / sq * pop)
	_glow_node.modulate.a = (0.75 + 0.25 * sin(_t * 6.0)) if bloomed else _glow

	if not _leaves.is_empty() or not _sparkles.is_empty():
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
		_fx_node.queue_redraw()


func _draw_pot() -> void:
	# cień na balkonie + doniczka (zapieczone do tekstury)
	var ci := _pot_node
	if not hanging:
		DrawUtil.ellipse(ci, Vector2(2, 0), Vector2(20, 4), Color(0, 0, 0, 0.18))
	var body := POT
	var rim := POT_RIM
	match pot_style:
		"majolica":
			body = Color("#F3EFE4")
			rim = Color("#2E5FA8")
		"zinc":
			body = Color("#9AA6AD")
			rim = Color("#7D8990")
		"stone":
			body = Color("#E6DFD0")
			rim = Color("#CFC5B0")
		"glazed":
			body = Color("#3E8A6A")
			rim = Color("#2F6E54")
	if hanging:
		# skrzynka na hakach przewieszonych przez poręcz
		var box := POT if pot_style in ["stone", "zinc"] else body
		var hook := Color("#3A3433")
		for hx in [-12.0, 12.0]:
			ci.draw_line(Vector2(hx, -22), Vector2(hx, -38), hook, 2.5)
			ci.draw_arc(Vector2(hx - 4, -38), 4.0, PI, TAU, 8, hook, 2.5)
			ci.draw_line(Vector2(hx - 8, -38), Vector2(hx - 8, -33), hook, 2.5)
		ci.draw_rect(Rect2(-22, -27, 44, 27), OUTLINE)
		ci.draw_rect(Rect2(-20.5, -25.5, 41, 24), box)
		ci.draw_rect(Rect2(-22, -30, 44, 7), OUTLINE)
		ci.draw_rect(Rect2(-20.5, -29, 41, 5), rim)
		ci.draw_rect(Rect2(-18, -22, 5, 18), box.lightened(0.18))
		ci.draw_rect(Rect2(12, -22, 6, 20), box.darkened(0.12))
		if pot_style == "majolica":
			for k in 4:
				ci.draw_circle(Vector2(-11 + k * 7.3, -12), 3.0, rim)
		return
	if pot_style == "zinc":
		# ocynkowane wiadro z uchwytem
		ci.draw_rect(Rect2(-15, -27, 30, 28), OUTLINE)
		ci.draw_rect(Rect2(-13.5, -25.5, 27, 25), body)
		ci.draw_rect(Rect2(-13.5, -25.5, 27, 4), body.lightened(0.2))
		ci.draw_rect(Rect2(-13.5, -12, 27, 2), body.darkened(0.15))
		ci.draw_arc(Vector2(0, -24), 10.0, PI, TAU, 12, OUTLINE, 2.0)
		return
	if pot_style == "stone":
		# kamienna waza na nóżce
		ci.draw_rect(Rect2(-9, -6, 18, 7), OUTLINE)
		ci.draw_rect(Rect2(-8, -5, 16, 5), rim)
		DrawUtil.ellipse(ci, Vector2(0, -16), Vector2(18, 12), OUTLINE)
		DrawUtil.ellipse(ci, Vector2(0, -16), Vector2(16.5, 10.5), body)
		ci.draw_rect(Rect2(-20, -30, 40, 8), OUTLINE)
		ci.draw_rect(Rect2(-18.5, -29, 37, 6), rim)
		DrawUtil.ellipse(ci, Vector2(-6, -19), Vector2(5, 4), body.lightened(0.15))
		return
	var pot := PackedVector2Array([Vector2(-15, -24), Vector2(15, -24), Vector2(11, 0), Vector2(-11, 0)])
	var pot_o := PackedVector2Array([Vector2(-17, -25), Vector2(17, -25), Vector2(13, 1), Vector2(-13, 1)])
	ci.draw_colored_polygon(pot_o, OUTLINE)
	ci.draw_colored_polygon(pot, body)
	ci.draw_rect(Rect2(-19, -30, 38, 9), OUTLINE)
	ci.draw_rect(Rect2(-17, -29, 34, 7), rim)
	if pot_style == "majolica":
		# niebieski wzór majoliki
		for k in 3:
			var c := Vector2(-7 + k * 7, -12)
			ci.draw_circle(c, 3.2, rim)
			ci.draw_circle(c, 1.4, body)
		ci.draw_line(Vector2(-13, -20), Vector2(13, -20), rim, 1.5)
		ci.draw_line(Vector2(-11, -4), Vector2(11, -4), rim, 1.5)
		return
	ci.draw_rect(Rect2(-13, -22, 4, 18), body.lightened(0.18))
	ci.draw_rect(Rect2(6, -22, 5, 20), body.darkened(0.12))


func _refol() -> void:
	_fol_node.queue_redraw()
	_fol_bake.rebake()


func _draw_glow() -> void:
	DrawUtil.ellipse(_glow_node, Vector2(0, -46), Vector2(48, 52), Color(1.0, 0.95, 0.55, 0.32))
	DrawUtil.ellipse(_glow_node, Vector2(0, -46), Vector2(34, 38), Color(1.0, 0.97, 0.7, 0.25))


func _draw_foliage() -> void:
	_drawn_bloom_k = _bloom_k
	var fol := _foliage
	var flw := _flower
	if damaged:
		fol = fol.lerp(DEAD, 0.65)
		flw = flw.lerp(DEAD, 0.75)
	else:
		flw = flw.darkened(0.35 * (1.0 - _bloom_k))
	var shape := String(species.get("shape", "round"))
	# miękki obrys: ten sam kształt, powiększony i ciemny, pod spodem
	_fol_node.draw_set_transform(Vector2(0, 1.5), 0.0, Vector2(1.1, 1.08))
	_draw_shape(_fol_node, shape, OUTLINE, OUTLINE, _bloom_k, true)
	_fol_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_shape(_fol_node, shape, fol, flw, _bloom_k, false)


func _draw_fx() -> void:
	for l in _leaves:
		var c := _flower if l["petal"] else _foliage
		c.a = clampf(l["life"], 0.0, 1.0)
		_fx_node.draw_set_transform(l["p"], l["r"], Vector2.ONE)
		DrawUtil.ellipse(_fx_node, Vector2.ZERO, Vector2(5, 2.4), c, 10)
	_fx_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for s in _sparkles:
		var c: Color = s["c"]
		c.a = clampf(s["life"], 0.0, 1.0)
		_fx_node.draw_colored_polygon(DrawUtil.star_points(s["p"], 5.0, 2.0), c)


## Kształty gatunków (współrzędne względem wierzchu doniczki). `flat` = przebieg obrysu.
func _draw_shape(ci: CanvasItem, shape: String, fol: Color, flw: Color, k: float, flat: bool) -> void:
	var hi := fol if flat else fol.lightened(0.14)
	match shape:
		"spiky":
			DrawUtil.ellipse(ci, Vector2(0, -6), Vector2(17, 8), fol.darkened(0.1) if not flat else fol)
			for i in 7:
				var x := -15.0 + i * 5.0
				var top := Vector2(x * 1.3, -40.0 - float(i % 3) * 7.0)
				ci.draw_line(Vector2(x * 0.4, -2), top, fol, 2.5 if not flat else 4.0)
				DrawUtil.ellipse(ci, top + Vector2(0, -4), Vector2(2.2 + k * 1.4, 5.0 + k * 3.0), flw, 10)
		"rose":
			DrawUtil.ellipse(ci, Vector2(-11, -14), Vector2(13, 12), fol)
			DrawUtil.ellipse(ci, Vector2(11, -16), Vector2(13, 12), fol)
			DrawUtil.ellipse(ci, Vector2(0, -27), Vector2(14, 13), fol)
			DrawUtil.ellipse(ci, Vector2(-4, -31), Vector2(7, 4), hi)
			for c in [Vector2(-9, -30), Vector2(10, -32), Vector2(0, -42)]:
				if k > 0.05:
					ci.draw_circle(c, 3.5 + 4.0 * k, flw)
					if not flat:
						ci.draw_circle(c + Vector2(0.5, -0.5), 1.5 + 2.0 * k, flw.darkened(0.25))
				else:
					DrawUtil.ellipse(ci, c, Vector2(3, 5), flw, 10)
		"cactus":
			ci.draw_rect(Rect2(-9, -40, 18, 40), fol)
			DrawUtil.ellipse(ci, Vector2(0, -40), Vector2(9, 9), fol)
			ci.draw_rect(Rect2(9, -24, 9, 6), fol)
			ci.draw_rect(Rect2(14, -36, 6, 14), fol)
			ci.draw_rect(Rect2(-18, -20, 9, 6), fol)
			ci.draw_rect(Rect2(-20, -30, 6, 12), fol)
			if k > 0.05:
				ci.draw_circle(Vector2(0, -50), 3.0 + 3.0 * k, flw)
		"cluster":
			DrawUtil.ellipse(ci, Vector2(0, -18), Vector2(22, 15), fol)
			for c in [Vector2(-11, -30), Vector2(11, -30), Vector2(0, -42)]:
				ci.draw_circle(c, 7.0 + 5.0 * k, flw)
				if not flat:
					ci.draw_circle(c + Vector2(-2, -2), 3.0 + 2.0 * k, flw.lightened(0.25))
		"bonsai":
			ci.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(-5, -12), Vector2(4, -24), Vector2(-2, -34)]), fol if flat else Color("#6B4A2B"), 6.0)
			DrawUtil.ellipse(ci, Vector2(-15, -30), Vector2(13, 7), fol)
			DrawUtil.ellipse(ci, Vector2(14, -26), Vector2(12, 6), fol)
			DrawUtil.ellipse(ci, Vector2(0, -42), Vector2(15, 8), hi)
			if k > 0.05:
				for c in [Vector2(-18, -33), Vector2(-9, -31), Vector2(12, -29), Vector2(-4, -45), Vector2(6, -44)]:
					ci.draw_circle(c, 1.5 + 1.5 * k, flw)
		"lemon":
			ci.draw_line(Vector2(0, 0), Vector2(0, -22), fol if flat else Color("#7A5233"), 5.0 if not flat else 7.0)
			DrawUtil.ellipse(ci, Vector2(0, -38), Vector2(22, 19), fol)
			DrawUtil.ellipse(ci, Vector2(-12, -30), Vector2(10, 9), fol)
			DrawUtil.ellipse(ci, Vector2(12, -31), Vector2(10, 9), fol)
			if not flat:
				DrawUtil.ellipse(ci, Vector2(-6, -46), Vector2(9, 5), hi)
			for c in [Vector2(-11, -32), Vector2(9, -40), Vector2(2, -27), Vector2(-4, -48), Vector2(14, -28)]:
				DrawUtil.ellipse(ci, c, Vector2(2.6 + 2.0 * k, 2.0 + 1.5 * k), flw, 10)
				if not flat and k > 0.3:
					ci.draw_circle(c + Vector2(-1, -1), 1.0, flw.lightened(0.4))
		"sunflower":
			ci.draw_line(Vector2(0, 0), Vector2(1, -52), fol, 3.0 if not flat else 5.0)
			DrawUtil.ellipse(ci, Vector2(-8, -18), Vector2(9, 4.5), fol)
			DrawUtil.ellipse(ci, Vector2(8, -28), Vector2(9, 4.5), fol)
			var hc := Vector2(1, -58)
			var pr := 6.0 + 7.0 * k
			for j in 12:
				var a := TAU * float(j) / 12.0
				DrawUtil.ellipse(ci, hc + Vector2(cos(a), sin(a)) * pr, Vector2(3.5 + 1.5 * k, 3.5 + 1.5 * k), flw, 8)
			ci.draw_circle(hc, 3.0 + 4.0 * k, fol.darkened(0.55) if not flat else fol)
		"olive":
			ci.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(4, -10), Vector2(-3, -20), Vector2(2, -30)]), fol if flat else Color("#8A7560"), 5.0 if not flat else 7.0)
			for c in [Vector2(-14, -32), Vector2(12, -30), Vector2(0, -44), Vector2(-6, -36), Vector2(8, -40)]:
				DrawUtil.ellipse(ci, c, Vector2(12, 7), fol)
			if not flat:
				for c in [Vector2(-16, -34), Vector2(10, -32), Vector2(-2, -47)]:
					DrawUtil.ellipse(ci, c, Vector2(7, 2.2), hi.lightened(0.15), 10)
			for c in [Vector2(-10, -28), Vector2(14, -26), Vector2(4, -38), Vector2(-4, -42)]:
				DrawUtil.ellipse(ci, c, Vector2(1.6 + 1.2 * k, 2.2 + 1.4 * k), flw, 8)
		_:  # round – pelargonia
			DrawUtil.ellipse(ci, Vector2(-11, -14), Vector2(14, 12), fol)
			DrawUtil.ellipse(ci, Vector2(11, -14), Vector2(14, 12), fol)
			DrawUtil.ellipse(ci, Vector2(0, -25), Vector2(15, 13), hi)
			if not flat:
				DrawUtil.ellipse(ci, Vector2(-4, -29), Vector2(7, 4), fol.lightened(0.25))
			for c in [Vector2(-10, -32), Vector2(9, -36), Vector2(0, -45)]:
				var r := 2.5 + 2.5 * k
				for j in 5:
					var a := TAU * float(j) / 5.0
					ci.draw_circle(c + Vector2(cos(a), sin(a)) * r, r, flw)
				if not flat:
					ci.draw_circle(c, r * 0.6, flw.lightened(0.3))
