extends RefCounted
## Scenki końca zlecenia: sąsiedzi klaszczący na balkonach, płatki kwiatów, wkurzony sąsiad.

const Baked = preload("res://scripts/view/baked.gd")
const DU = preload("res://scripts/view/draw_util.gd")

const SKINS := [Color("#F2C29B"), Color("#E0A57E"), Color("#C68863"), Color("#F5D0B0")]
const CLOTH := [Color("#E8573C"), Color("#3E7BB8"), Color("#F2B33D"), Color("#6AA35B"), Color("#B85C9E"), Color("#2F4858")]
const PETALS := [Color("#F5B8C8"), Color("#E8423F"), Color("#FFFFFF"), Color("#F2C14E"), Color("#9B7FD4"), Color("#E0457B")]


## Sąsiad na balkonie – dwie zapieczone klatki (ręce w górze / machanie), podmieniane w _process.
static func petals(center_top: Vector2, width: float) -> CPUParticles2D:
	var img := Image.create(12, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 12:
			var d := pow((x - 5.5) / 6.0, 2) + pow((y - 3.5) / 4.0, 2)
			img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * 3.0, 0.0, 1.0)))
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(img)
	p.amount = 110
	p.lifetime = 5.0
	p.preprocess = 0.0
	p.position = center_top
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * 0.5, 10)
	p.direction = Vector2(0.2, 1)
	p.spread = 25.0
	p.gravity = Vector2(10, 70)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.5
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.17, 0.34, 0.5, 0.67, 0.84])
	g.colors = PackedColorArray(PETALS)
	p.color_initial_ramp = g
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	return p


## Sąsiad w oknie: ciemne wnętrze, postać wyłania się zza parapetu (ściana pod oknem rysowana z przodu).
## Lokalny (0,0) = środek parapetu okna kamienicy.
class WindowPerson extends Node2D:
	var angry := false
	var facade := Color("#E3A857")
	var trim := Color("#F3E3C6")
	var railing := false
	var _holder: Node2D
	var _a: Node2D
	var _b: Node2D
	var _t := 0.0
	var _bubble: Node2D

	func setup(rng: RandomNumberGenerator, p_angry: bool) -> void:
		angry = p_angry
		var look := {
			"skin": SKINS[rng.randi() % SKINS.size()],
			"cloth": CLOTH[rng.randi() % CLOTH.size()],
			"nonna": (not angry) and rng.randf() < 0.55,
			"angry": angry,
		}
		var inside := Node2D.new()
		inside.draw.connect(func():
			inside.draw_rect(Rect2(-21, -65, 42, 65), Color("#2A2230"))
			inside.draw_rect(Rect2(-21, -65, 42, 22), Color("#3A3040"))
			# otwarte skrzydła okna
			inside.draw_rect(Rect2(-21, -65, 7, 65), Color("#8FB3C9"))
			inside.draw_rect(Rect2(14, -65, 7, 65), Color("#8FB3C9")))
		add_child(inside)
		_holder = Node2D.new()
		add_child(_holder)
		for f in 2:
			var art := Bust.new()
			art.look = look
			art.frame = f
			var bk := Baked.new()
			bk.setup(art, Rect2(-44, -84, 88, 96), 1.4)
			_holder.add_child(bk)
			if f == 0:
				_a = bk
			else:
				_b = bk
		_b.visible = false
		var front := Node2D.new()
		front.draw.connect(func():
			front.draw_rect(Rect2(-26, 2, 52, 40), facade)
			front.draw_rect(Rect2(-26, 16, 52, 4), facade.darkened(0.08))
			front.draw_rect(Rect2(-29, -3, 58, 7), trim.darkened(0.1))
			front.draw_rect(Rect2(-29, -3, 58, 2), trim.lightened(0.15))
			if railing:
				var iron := Color("#3A3433")
				front.draw_line(Vector2(-30, -22), Vector2(30, -22), iron, 3.0)
				var x := -28.0
				while x <= 28.0:
					front.draw_line(Vector2(x, -22), Vector2(x, 6), iron, 2.0)
					x += 8.0)
		add_child(front)
		_holder.position.y = 38.0
		_holder.modulate.a = 0.0

	## Wychylenie się z okna (+ dymek dla wkurzonego).
	func pop(delay: float, say: String) -> Tween:
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(_holder, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_holder, "modulate:a", 1.0, 0.12)
		if say != "":
			_bubble = Bubble.new()
			_bubble.text = say
			_bubble.position = Vector2(34, -96)
			_bubble.scale = Vector2.ZERO
			add_child(_bubble)
			tw.tween_property(_bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return tw

	func _process(delta: float) -> void:
		_t += delta
		var step := int(_t * (6.0 if angry else 4.0)) % 2
		_a.visible = step == 0
		_b.visible = step == 1
		if _bubble:
			_bubble.rotation = sin(_t * 9.0) * 0.04


## Dymek komiksowy z ogonkiem skierowanym w lewo-dół.
class Bubble extends Node2D:
	var text := ""

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var fs := 22
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0
		var r := Rect2(0, -40, w, 40)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.WHITE
		sb.set_corner_radius_all(18)
		sb.border_color = Color("#3B2A1A")
		sb.set_border_width_all(3)
		draw_colored_polygon(PackedVector2Array([Vector2(10, -6), Vector2(30, -6), Vector2(-8, 18)]), Color("#3B2A1A"))
		draw_style_box(sb, r)
		draw_colored_polygon(PackedVector2Array([Vector2(13, -5), Vector2(27, -5), Vector2(-3, 12)]), Color.WHITE)
		draw_string(font, Vector2(14, -13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#B8322D"))


## Popiersie w stylu ogrodnika: miękkie kształty z obrysem w odcieniu koloru, bez czarnych konturów.
class Bust extends Node2D:
	var look: Dictionary
	var frame := 0

	func _c(p: Vector2, r: float, col: Color) -> void:
		draw_circle(p, r + 1.6, col.darkened(0.4))
		draw_circle(p, r, col)

	func _e(p: Vector2, rad: Vector2, col: Color) -> void:
		DU.ellipse(self, p, rad + Vector2(1.6, 1.6), col.darkened(0.4), 20)
		DU.ellipse(self, p, rad, col, 20)

	func _arm(a: Vector2, b: Vector2, w: float, col: Color) -> void:
		var mid := (a + b) * 0.5 + Vector2(0, 4)
		for seg in [[a, mid], [mid, b]]:
			draw_line(seg[0], seg[1], col.darkened(0.4), w + 3.2)
		for p in [a, mid, b]:
			draw_circle(p, w * 0.5 + 1.6, col.darkened(0.4))
		for seg in [[a, mid], [mid, b]]:
			draw_line(seg[0], seg[1], col, w)
		for p in [a, mid, b]:
			draw_circle(p, w * 0.5, col)

	func _draw() -> void:
		var skin: Color = look["skin"]
		var angry: bool = look["angry"]
		var nonna: bool = look["nonna"]
		var cloth: Color = Color("#F4F1E8") if angry else look["cloth"]
		if angry:
			skin = skin.lerp(Color("#E46F5A"), 0.3)
		var ink := Color("#3A2418")
		var head := Vector2(0, -50)
		# ręce opierają się o parapet albo machają
		var sh_l := Vector2(-14, -30)
		var sh_r := Vector2(14, -30)
		var hl: Vector2
		var hr: Vector2
		if angry:
			hl = Vector2(-20, -4)  # dłoń na parapecie
			hr = Vector2(30, -66) if frame == 0 else Vector2(34, -58)  # pięść w górze
		elif nonna:
			hl = Vector2(-20, -4)
			hr = Vector2(30, -70) if frame == 0 else Vector2(38, -62)  # macha chusteczką
		else:
			hl = Vector2(-28, -60) if frame == 0 else Vector2(-34, -52)
			hr = Vector2(28, -60) if frame == 0 else Vector2(34, -52)
		# tułów
		_e(Vector2(0, -12), Vector2(20, 22), cloth)
		if angry:
			# podkoszulek na ramiączkach
			draw_colored_polygon(PackedVector2Array([Vector2(-9, -33), Vector2(9, -33), Vector2(5, -22), Vector2(-5, -22)]), skin)
			draw_line(Vector2(-11, -33), Vector2(-13, -20), cloth.darkened(0.2), 2.0)
			draw_line(Vector2(11, -33), Vector2(13, -20), cloth.darkened(0.2), 2.0)
		elif nonna:
			_e(Vector2(0, -16), Vector2(11, 13), Color("#F4F1E8"))
			for k in 4:
				draw_circle(Vector2(-6 + k * 4, -12 + (k % 2) * 4), 1.6, cloth.darkened(0.25))
		var sleeve := skin if angry else cloth
		_arm(sh_l, hl, 7.0, sleeve)
		_arm(sh_r, hr, 7.0, sleeve)
		_c(hl, 4.6, skin)
		_c(hr, 5.0 if angry else 4.4, skin)
		if nonna and not angry:
			draw_colored_polygon(PackedVector2Array([hr + Vector2(-2, -3), hr + Vector2(10, -14), hr + Vector2(14, -2), hr + Vector2(4, 2)]), Color.WHITE)
		# szyja i głowa
		draw_rect(Rect2(-4, -40, 8, 8), skin.darkened(0.05))
		_c(head, 13.0, skin)
		_c(head + Vector2(-12.5, 1), 3.2, skin)
		_c(head + Vector2(12.5, 1), 3.2, skin)
		if nonna:
			_e(head + Vector2(0, -9), Vector2(13, 7), Color("#D9D4CC"))
			_c(head + Vector2(0, -17), 6.5, Color("#D9D4CC"))
		elif angry:
			# łysina z siwymi bokami
			_e(head + Vector2(-11, -3), Vector2(4, 6), Color("#B9B3AA"))
			_e(head + Vector2(11, -3), Vector2(4, 6), Color("#B9B3AA"))
			draw_circle(head + Vector2(-4, -8), 3.0, skin.lightened(0.25))
		else:
			_e(head + Vector2(0, -9), Vector2(13, 6), Color("#3A2A22"))
		# oczy, brwi, nos, usta
		if angry:
			draw_line(head + Vector2(-9, -6), head + Vector2(-2, -3), ink, 3.0)
			draw_line(head + Vector2(9, -6), head + Vector2(2, -3), ink, 3.0)
		else:
			draw_arc(head + Vector2(-5, -4), 3.0, PI + 0.4, TAU - 0.4, 6, ink, 1.6)
			draw_arc(head + Vector2(5, -4), 3.0, PI + 0.4, TAU - 0.4, 6, ink, 1.6)
		draw_circle(head + Vector2(-5, -1), 2.0, ink)
		draw_circle(head + Vector2(5, -1), 2.0, ink)
		_c(head + Vector2(0, 4), 3.6, skin.darkened(0.12).lerp(Color("#E07A6B"), 0.4))
		if angry:
			_e(head + Vector2(0, 8), Vector2(10, 3.2), Color("#6B6058"))
			_e(head + Vector2(0, 11), Vector2(3.5, 2.5 + frame), Color("#5A1E1A"))
		elif nonna:
			draw_arc(head + Vector2(0, 7), 4.5, 0.3, PI - 0.3, 8, ink, 2.0)
		else:
			_e(head + Vector2(0, 8), Vector2(7, 2.4), Color("#3A2A22"))
			draw_arc(head + Vector2(0, 9), 4.0, 0.3, PI - 0.3, 8, ink, 2.0)
		if not angry:
			draw_circle(head + Vector2(-8, 4), 2.6, Color(0.95, 0.45, 0.45, 0.45))
			draw_circle(head + Vector2(8, 4), 2.6, Color(0.95, 0.45, 0.45, 0.45))
