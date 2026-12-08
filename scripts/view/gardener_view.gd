extends Node2D
## Ogrodnik Nonno: siwy sumiasty wąs, słomkowy kapelusz, turkusowy fartuch, wielki sekator.
## Całość ma jeden gruby kontur (najpierw obrysy wszystkich części, potem wypełnienia),
## żeby postać zawsze odcinała się od tła.
## Ogrodnik. Punkt (0,0) = stopy. Animacje: idle, walk, run, hop, cut, happy, sad.

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const SKIN := Color("#F2C29B")
const SHIRT := Color("#CFE3F2")
const OVERALL := Color("#1F8C86")
const HAT := Color("#E9C46A")
const BOOT := Color("#5A3B24")
const BLADE := Color("#C9D1D9")
const HANDLE := Color("#D1495B")

var anim := "idle"
var _t := 0.0
var _cut_t := 0.0
var _cut_len := 0.25
var _squash := 0.0
var _shake := 0.0


## Lądowanie po skoku – krótkie „przysiadnięcie”.
func land() -> void:
	_squash = 1.0


## Potrząśnięcie głową przy błędzie.
func flinch() -> void:
	_shake = 1.0


func set_anim(a: String) -> void:
	if anim != a:
		anim = a
		_t = 0.0


func play_cut(duration: float) -> void:
	_cut_len = maxf(duration, 0.05)
	_cut_t = _cut_len


func _process(delta: float) -> void:
	_t += delta
	_cut_t = maxf(_cut_t - delta, 0.0)
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	_shake = move_toward(_shake, 0.0, delta * 2.5)
	queue_redraw()


const INK := Color("#2A1A12")
const MOUSTACHE := Color("#F4F0E8")
const HAIR := Color("#D9D4CC")
const TROUSERS := Color("#6B5A4A")
const SCARF := Color("#E3A82B")
const OUT := 2.5

var _parts: Array = []


func _c(c: Vector2, r: float, col: Color) -> void:
	_parts.append(["c", c, r, col])


func _l(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	_parts.append(["l", a, b, w, col])


func _e(c: Vector2, r: Vector2, col: Color) -> void:
	_parts.append(["e", c, r, col])


func _r(rect: Rect2, col: Color) -> void:
	_parts.append(["r", rect, col])


func _p(pts: PackedVector2Array, col: Color) -> void:
	_parts.append(["p", pts, col])


func _flush() -> void:
	for pass_i in 2:
		var o := OUT if pass_i == 0 else 0.0
		for q in _parts:
			var col: Color = INK if pass_i == 0 else q[-1]
			match q[0]:
				"c": draw_circle(q[1], q[2] + o, col)
				"l":
					draw_line(q[1], q[2], col, q[3] + o * 2.0)
					if pass_i == 0:
						draw_circle(q[1], q[3] * 0.5 + o, col)
						draw_circle(q[2], q[3] * 0.5 + o, col)
					else:
						draw_circle(q[1], q[3] * 0.5, col)
						draw_circle(q[2], q[3] * 0.5, col)
				"e": DrawUtil.ellipse(self, q[1], q[2] + Vector2(o, o), col, 18)
				"r": draw_rect((q[1] as Rect2).grow(o), col)
				"p":
					if pass_i == 0:
						var pts: PackedVector2Array = q[1]
						var cl := pts.duplicate()
						cl.append(pts[0])
						draw_polyline(cl, col, o * 2.0, true)
					draw_colored_polygon(q[1], col)
	_parts.clear()


func _draw() -> void:
	var bob := 0.0
	var leg := 0.0
	var arms_up := false
	var lean := 0.0
	match anim:
		"walk":
			bob = absf(sin(_t * 12.0)) * 3.0
			leg = sin(_t * 12.0)
		"run":
			bob = absf(sin(_t * 18.0)) * 4.0
			leg = sin(_t * 18.0) * 1.3
			lean = 0.12
		"climb":
			leg = sin(_t * 12.0) * 0.8
			arms_up = true
		"happy":
			bob = absf(sin(_t * 9.0)) * 8.0
			arms_up = true
		"sad", "hop":
			pass
		_:
			bob = sin(_t * 2.5) * 1.0
	var cutting := _cut_t > 0.0
	if cutting:
		lean = 0.08
	var sq := 1.0 + _squash * 0.18
	if anim == "hop":
		sq = 0.9
	draw_set_transform(Vector2.ZERO, lean, Vector2(sq, 1.0 / sq) * 1.12)
	DrawUtil.ellipse(self, Vector2(0, -1), Vector2(22, 4.5), Color(0, 0, 0, 0.22))
	var o := Vector2(0, -bob)

	# nogi i buty
	var hip := o + Vector2(0, -16)
	var f1 := Vector2(-5 + leg * 9.0, 0)
	var f2 := Vector2(5 - leg * 9.0, 0)
	if anim == "hop":
		f1 = hip + Vector2(-9, 17)
		f2 = hip + Vector2(7, 19)
	_l(hip + Vector2(-6, 0), f1 + Vector2(-2, -5), 9.0, TROUSERS)
	_l(hip + Vector2(6, 0), f2 + Vector2(2, -5), 9.0, TROUSERS)
	_e(f1 + Vector2(1, -3), Vector2(8.5, 4.5), BOOT)
	_e(f2 + Vector2(5, -3), Vector2(8.5, 4.5), BOOT)

	# tułów: koszula, ogrodniczki, brzuszek
	_e(o + Vector2(0, -32), Vector2(17, 16), SHIRT)
	_p(PackedVector2Array([o + Vector2(-7, -40), o + Vector2(10, -40), o + Vector2(12, -28), o + Vector2(17, -12), o + Vector2(-13, -12), o + Vector2(-9, -28)]), OVERALL)
	_r(Rect2(o + Vector2(-2, -27), Vector2(11, 7)), OVERALL.darkened(0.15))

	# tylna ręka (przy wspinaczce/radości w górze)
	if arms_up:
		_l(o + Vector2(-11, -41), o + Vector2(-18, -63), 7.0, SHIRT.darkened(0.06))
		_c(o + Vector2(-18, -64), 4.5, SKIN)

	# chustka
	_p(PackedVector2Array([o + Vector2(-8, -47), o + Vector2(9, -47), o + Vector2(1, -38)]), SCARF)

	# głowa: duża, z nosem, wąsem, brwią
	var head := o + Vector2(2 + sin(_t * 40.0) * 3.0 * _shake, -59)
	if anim == "sad":
		head += Vector2(2, 3)
	_c(head, 13.0, SKIN)
	_e(head + Vector2(-9, -3), Vector2(4.5, 6.5), HAIR)  # siwe włosy z tyłu
	_c(head + Vector2(-10, 0), 3.4, SKIN.darkened(0.06))  # ucho
	_c(head + Vector2(13, 1), 4.6, Color("#EE9A86"))  # nos
	# wąs „kierownica”
	_e(head + Vector2(9, 7.5), Vector2(10, 4.5), MOUSTACHE)
	_e(head + Vector2(16, 10), Vector2(3.5, 4), MOUSTACHE)
	_e(head + Vector2(1, 10), Vector2(3.5, 4), MOUSTACHE)
	# kapelusz
	_e(head + Vector2(0, -9), Vector2(22, 5), HAT)
	_r(Rect2(head + Vector2(-10, -22), Vector2(20, 13)), HAT)
	_r(Rect2(head + Vector2(-10, -14), Vector2(20, 4)), Color("#3B6E4A"))

	# przednia ręka z sekatorem
	var shoulder := o + Vector2(7, -41)
	var hand := shoulder + Vector2(16, 9)
	if arms_up:
		hand = shoulder + Vector2(9, -22)
	elif cutting:
		hand = shoulder + Vector2(20, 4)
	_l(shoulder, hand, 7.0, SHIRT.darkened(0.06))
	_c(hand, 4.5, SKIN)
	_flush()

	# detale bez konturu: oko, brew, policzek, sekator
	var eye := head + Vector2(6, -2)
	if anim == "happy":
		draw_arc(eye + Vector2(0, 1), 2.6, PI + 0.3, TAU - 0.3, 8, INK, 2.0)
	else:
		draw_circle(eye, 2.3, INK)
		draw_circle(eye + Vector2(0.8, -0.8), 0.8, Color.WHITE)
	var brow_tilt := 2.0 if anim == "sad" else (-1.0 if _shake > 0.1 else 0.0)
	draw_line(eye + Vector2(-4, -5 + brow_tilt), eye + Vector2(3, -6 - brow_tilt), INK, 4.5)
	draw_line(eye + Vector2(-4, -5 + brow_tilt), eye + Vector2(3, -6 - brow_tilt), HAIR, 3.0)
	DrawUtil.ellipse(self, head + Vector2(2, 4), Vector2(3.5, 2.2), Color(0.95, 0.45, 0.4, 0.55))
	if anim == "sad":
		DrawUtil.ellipse(self, head + Vector2(-6, -1 + fmod(_t * 10.0, 6.0)), Vector2(2, 3), Color("#7CC6F2"), 8)

	var open := 0.15
	if cutting:
		open = sin((1.0 - _cut_t / _cut_len) * PI) * 0.7
	var dir := Vector2(1, 0.1).normalized()
	if arms_up:
		dir = Vector2(0.3, -1).normalized()
	var b1 := dir.rotated(-open) * 26.0
	var b2 := dir.rotated(open) * 26.0
	var h1 := hand - b2 * 0.45
	var h2 := hand - b1 * 0.45
	for pass_i in 2:
		var ink := pass_i == 0
		var w := 3.0 if ink else 0.0
		draw_line(hand, hand + b1, INK if ink else BLADE, 5.0 + w)
		draw_line(hand, hand + b2, INK if ink else BLADE.darkened(0.1), 5.0 + w)
		draw_line(hand, h1, INK if ink else HANDLE, 6.0 + w)
		draw_line(hand, h2, INK if ink else HANDLE, 6.0 + w)
		draw_circle(h1, (3.5 + w * 0.5), INK if ink else HANDLE)
		draw_circle(h2, (3.5 + w * 0.5), INK if ink else HANDLE)
	draw_circle(hand, 2.2, Color("#8A8F96"))
	draw_line(hand + b1 * 0.3, hand + b1 * 0.95, Color.WHITE, 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
