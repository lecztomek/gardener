extends RefCounted
## Scenki końca zlecenia: sąsiedzi klaszczący na balkonach, płatki kwiatów, wkurzony sąsiad.

const Baked = preload("res://scripts/view/baked.gd")
const DU = preload("res://scripts/view/draw_util.gd")

const SKINS := [Color("#F2C29B"), Color("#E0A57E"), Color("#C68863"), Color("#F5D0B0")]
const CLOTH := [Color("#E8573C"), Color("#3E7BB8"), Color("#F2B33D"), Color("#6AA35B"), Color("#B85C9E"), Color("#2F4858")]
const PETALS := [Color("#F5B8C8"), Color("#E8423F"), Color("#FFFFFF"), Color("#F2C14E"), Color("#9B7FD4"), Color("#E0457B")]


## Sąsiad na balkonie – dwie zapieczone klatki (ręce w górze / machanie), podmieniane w _process.
class Neighbor extends Node2D:
	var angry := false
	var _a: Node2D
	var _b: Node2D
	var _t := 0.0

	func setup(rng: RandomNumberGenerator, p_angry: bool) -> void:
		angry = p_angry
		var look := {
			"skin": SKINS[rng.randi() % SKINS.size()],
			"cloth": CLOTH[rng.randi() % CLOTH.size()],
			"nonna": rng.randf() < 0.5,
			"angry": angry,
		}
		for f in 2:
			var art := Art.new()
			art.look = look
			art.frame = f
			var bk := Baked.new()
			bk.setup(art, Rect2(-40, -112, 80, 116), 1.2)
			add_child(bk)
			if f == 0:
				_a = bk
			else:
				_b = bk
		_b.visible = false

	func _process(delta: float) -> void:
		_t += delta
		var rate := 7.0 if angry else 5.0
		var step := int(_t * rate) % 2
		_a.visible = step == 0
		_b.visible = step == 1


class Art extends Node2D:
	var look: Dictionary
	var frame := 0

	func _o(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c, r + 1.4, col.darkened(0.45))
		draw_circle(c, r, col)

	func _ln(a: Vector2, b: Vector2, w: float, col: Color) -> void:
		draw_line(a, b, col.darkened(0.45), w + 2.8)
		draw_circle(b, w * 0.5 + 1.4, col.darkened(0.45))
		draw_line(a, b, col, w)
		draw_circle(b, w * 0.5, col)

	func _draw() -> void:
		var skin: Color = look["skin"]
		var cloth: Color = look["cloth"]
		var nonna: bool = look["nonna"]
		var angry: bool = look["angry"]
		if angry:
			skin = skin.lerp(Color("#E8705A"), 0.35)
		var head := Vector2(0, -74)
		# ramiona
		var sh_l := Vector2(-9, -58)
		var sh_r := Vector2(9, -58)
		var hl: Vector2
		var hr: Vector2
		if angry:
			hl = sh_l + Vector2(-8, 14)
			hr = sh_r + (Vector2(14, -22) if frame == 0 else Vector2(18, -14))
		else:
			hl = sh_l + (Vector2(-14, -24) if frame == 0 else Vector2(-18, -12))
			hr = sh_r + (Vector2(14, -24) if frame == 0 else Vector2(18, -12))
		_ln(sh_l, hl, 5.0, cloth)
		_ln(sh_r, hr, 5.0, cloth)
		# tułów i nogi
		DU.ellipse(self, Vector2(0, -40), Vector2(15.5, 22.5), cloth.darkened(0.45), 16)
		DU.ellipse(self, Vector2(0, -40), Vector2(14, 21), cloth, 16)
		if nonna:
			DU.ellipse(self, Vector2(0, -32), Vector2(9, 12), Color("#F4F1E8"), 12)
		draw_line(Vector2(-5, -20), Vector2(-6, -2), Color("#3A3330"), 6.0)
		draw_line(Vector2(5, -20), Vector2(6, -2), Color("#3A3330"), 6.0)
		# dłonie
		_o(hl, 3.4, skin)
		_o(hr, 3.4, skin)
		# głowa
		_o(head, 11.0, skin)
		var ink := Color("#2A1A12")
		if nonna:
			_o(head + Vector2(0, -9), 7.0, Color("#D9D4CC"))
			DU.ellipse(self, head + Vector2(0, -5), Vector2(11, 5), Color("#D9D4CC"), 12)
		else:
			DU.ellipse(self, head + Vector2(0, -7), Vector2(11, 5), Color("#3A2A22"), 12)
			DU.ellipse(self, head + Vector2(0, 5), Vector2(6, 2), Color("#3A2A22"), 10)
		draw_circle(head + Vector2(-4, -1), 1.6, ink)
		draw_circle(head + Vector2(4, -1), 1.6, ink)
		if angry:
			draw_line(head + Vector2(-7, -6), head + Vector2(-2, -4), ink, 2.0)
			draw_line(head + Vector2(7, -6), head + Vector2(2, -4), ink, 2.0)
			DU.ellipse(self, head + Vector2(0, 6), Vector2(3.5, 2.5 + frame), ink, 10)
		else:
			draw_arc(head + Vector2(0, 3), 4.5, 0.2, PI - 0.2, 10, ink, 2.0)
			draw_circle(head + Vector2(-7, 3), 2.2, Color(0.95, 0.45, 0.45, 0.5))
			draw_circle(head + Vector2(7, 3), 2.2, Color(0.95, 0.45, 0.45, 0.5))


## Płatki kwiatów sypiące się z góry kadru (CPUParticles2D – jedno wywołanie rysowania).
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
