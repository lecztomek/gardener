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


const INK := Color("#3A2418")
const MOUSTACHE := Color("#C9C3BB")
const HAIR := Color("#9A928A")
const TROUSERS := Color("#6B5A4A")
const SCARF := Color("#E3A82B")
const LINE := 1.6


## Kształty z cienkim konturem w ciemniejszym odcieniu własnego koloru.
func _c(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r + LINE, col.darkened(0.45))
	draw_circle(c, r, col)


func _e(c: Vector2, r: Vector2, col: Color) -> void:
	DrawUtil.ellipse(self, c, r + Vector2(LINE, LINE), col.darkened(0.45), 18)
	DrawUtil.ellipse(self, c, r, col, 18)


func _l(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := col.darkened(0.45)
	draw_line(a, b, d, w + LINE * 2.0)
	draw_circle(a, w * 0.5 + LINE, d)
	draw_circle(b, w * 0.5 + LINE, d)
	draw_line(a, b, col, w)
	draw_circle(a, w * 0.5, col)
	draw_circle(b, w * 0.5, col)


func _p(pts: PackedVector2Array, col: Color) -> void:
	var cl := pts.duplicate()
	cl.append(pts[0])
	draw_colored_polygon(pts, col)
	draw_polyline(cl, col.darkened(0.45), LINE, true)


## Ręka z łokciem zgiętym w dół: ramię -> łokieć -> dłoń.
func _arm(shoulder: Vector2, hand: Vector2, col: Color) -> void:
	var mid := (shoulder + hand) * 0.5
	var slack := clampf(1.0 - shoulder.distance_to(hand) / 26.0, 0.0, 1.0)
	var elbow := mid + Vector2(-2.0, 3.0 + slack * 6.0)
	_l(shoulder, elbow, 7.0, col)
	_l(elbow, hand, 6.0, col)
	_c(hand, 4.4, SKIN)


## Duży sekator trzymany w pięści: rączki zbiegają się w dłoni, ostrza do przodu.
func _shears(hand: Vector2, dir: Vector2, open: float) -> void:
	var n := dir.orthogonal()
	var pivot := hand + dir * 9.0
	_l(hand - n * 2.5, pivot, 5.0, HANDLE)
	_l(hand + n * 2.5, pivot, 5.0, HANDLE.darkened(0.12))
	_l(pivot, pivot + dir.rotated(open) * 24.0, 4.0, BLADE.darkened(0.12))
	_l(pivot, pivot + dir.rotated(-open) * 24.0, 4.0, BLADE)
	draw_line(pivot + dir.rotated(-open) * 6.0, pivot + dir.rotated(-open) * 21.0, Color(1, 1, 1, 0.8), 1.3)
	_c(pivot, 2.3, Color("#8A8F96"))


func _draw() -> void:
	var t := _t
	var bob := 0.0
	var leg := 0.0
	var lean := 0.0
	var head_dy := 0.0
	var sh_off := Vector2.ZERO  # przesunięcie nożyc
	var sh_angle := -0.3  # kąt ostrzy (0 = poziomo w prawo)
	var open := 0.12
	var pocket := false
	var arms_up := false
	match anim:
		"walk":
			var s := sin(t * 12.0)
			bob = absf(s) * 3.0
			leg = s
			sh_off = Vector2(0, -absf(s) * 2.5)
			sh_angle = -0.3
		"run":
			var s := sin(t * 18.0)
			bob = absf(s) * 4.5
			leg = s * 1.3
			lean = 0.14
			sh_off = Vector2(3, -2 - absf(s) * 3.0)
			sh_angle = -0.2
		"hop":
			sh_angle = -1.0
			open = 0.3
		"climb":
			leg = sin(t * 12.0) * 0.8
			arms_up = true
			pocket = true
		"happy":
			bob = absf(sin(t * 9.0)) * 9.0
			sh_angle = -1.3
			open = 0.15 + absf(sin(t * 14.0)) * 0.5
		"sad":
			head_dy = 3.0
			sh_off = Vector2(-6, 8)
			sh_angle = 1.1
			open = 0.0
		_:
			bob = sin(t * 2.5) * 1.2
			var clack := fmod(t, 3.2)
			if clack < 0.3:
				open = 0.12 + sin(clack / 0.3 * PI) * 0.45
	if _cut_t > 0.0:
		var k := 1.0 - _cut_t / _cut_len
		var snap := sin(k * PI)
		open = 0.55 * (1.0 - k)
		sh_off = Vector2(6.0 * snap, -4.0 * snap)
		sh_angle = -0.35 - 0.15 * snap
		lean = 0.1 * snap
		head_dy = -1.5 * snap

	var sq := 1.0 + _squash * 0.2
	if anim == "hop":
		sq = 0.9
	draw_set_transform(Vector2.ZERO, lean, Vector2(sq, 1.0 / sq) * 1.12)
	DrawUtil.ellipse(self, Vector2(2, -1), Vector2(22, 4.5), Color(0, 0, 0, 0.2))
	var o := Vector2(0, -bob)

	# nogi
	var hip := o + Vector2(0, -16)
	var f1 := Vector2(-5 + leg * 9.0, 0)
	var f2 := Vector2(5 - leg * 9.0, 0)
	if anim == "hop":
		f1 = hip + Vector2(-9, 17)
		f2 = hip + Vector2(7, 19)
	_l(hip + Vector2(-6, 0), f1 + Vector2(-2, -5), 9.0, TROUSERS.darkened(0.1))
	_e(f1 + Vector2(1, -3), Vector2(8.5, 4.5), BOOT)
	_l(hip + Vector2(6, 0), f2 + Vector2(2, -5), 9.0, TROUSERS)
	_e(f2 + Vector2(5, -3), Vector2(8.5, 4.5), BOOT)

	# dłonie
	var dir := Vector2.RIGHT.rotated(sh_angle)
	var back_sh := o + Vector2(-5, -42)
	var front_sh := o + Vector2(7, -41)
	var hand := o + Vector2(21, -29) + sh_off
	if anim == "happy" or anim == "hop":
		hand = o + Vector2(14, -62) + Vector2(0, sh_off.y * 0.1)
	var swing := 0.0
	if anim == "walk" or anim == "run":
		swing = -leg * 8.0
	if arms_up:
		var c := sin(t * 12.0)
		_arm(back_sh, o + Vector2(-2 + c * 3.0, -68 - c * 4.0), SHIRT.darkened(0.12))

	# tułów i fartuch
	_e(o + Vector2(3, -33), Vector2(11, 14), SHIRT)
	_p(PackedVector2Array([o + Vector2(-7, -40), o + Vector2(10, -40), o + Vector2(12, -28), o + Vector2(17, -12), o + Vector2(-13, -12), o + Vector2(-9, -28)]), OVERALL)
	_p(PackedVector2Array([o + Vector2(-2, -27), o + Vector2(9, -27), o + Vector2(9, -20), o + Vector2(-2, -20)]), OVERALL.darkened(0.12))
	if pocket:
		draw_line(o + Vector2(1, -25), o + Vector2(-1, -36), HANDLE, 3.0)
		draw_line(o + Vector2(5, -25), o + Vector2(7, -36), HANDLE, 3.0)
	_p(PackedVector2Array([o + Vector2(-8, -47), o + Vector2(9, -47), o + Vector2(1, -38)]), SCARF)

	# głowa
	var head := o + Vector2(2 + sin(t * 40.0) * 3.0 * _shake, -59 + head_dy)
	_c(head, 13.0, SKIN)
	_e(head + Vector2(-9, -3), Vector2(4.5, 6.5), HAIR)
	_c(head + Vector2(-10, 0), 3.4, SKIN.darkened(0.06))
	DrawUtil.ellipse(self, head + Vector2(2, 4), Vector2(3.5, 2.2), Color(0.95, 0.45, 0.4, 0.5))
	var m_dark := MOUSTACHE.darkened(0.25)
	DrawUtil.ellipse(self, head + Vector2(9, 7.8), Vector2(9.4, 3.4), m_dark, 18)
	draw_circle(head + Vector2(17.8, 5.6), 2.8, m_dark)
	draw_circle(head + Vector2(0.8, 6.1), 2.8, m_dark)
	DrawUtil.ellipse(self, head + Vector2(9, 7), Vector2(9, 3.0), MOUSTACHE, 18)
	draw_circle(head + Vector2(17.5, 5), 2.5, MOUSTACHE)
	draw_circle(head + Vector2(1, 5.5), 2.5, MOUSTACHE)
	_c(head + Vector2(13, 1), 4.8, Color("#EE9A86"))
	var eye := head + Vector2(6, -1)
	if anim == "happy":
		draw_arc(eye + Vector2(0, 1), 2.6, PI + 0.3, TAU - 0.3, 8, INK, 2.0)
	else:
		var blink := fmod(t + float(get_instance_id() % 7), 4.0) < 0.12
		if blink:
			draw_line(eye + Vector2(-2, 0), eye + Vector2(2, 0), INK, 1.6)
		else:
			draw_circle(eye, 2.8, INK)
			draw_circle(eye + Vector2(0.8, -0.8), 0.8, Color.WHITE)
	var brow := 2.0 if anim == "sad" else (-1.5 if _shake > 0.1 or _cut_t > 0.0 else 0.0)
	draw_line(eye + Vector2(-4, -5 + brow), eye + Vector2(3, -6 - brow), MOUSTACHE.darkened(0.2), 3.2)
	if anim == "sad":
		DrawUtil.ellipse(self, head + Vector2(-6, -1 + fmod(t * 10.0, 6.0)), Vector2(2, 3), Color("#7CC6F2"), 8)
	_e(head + Vector2(0, -12), Vector2(22, 4.5), HAT)
	_p(PackedVector2Array([head + Vector2(-10, -14), head + Vector2(10, -14), head + Vector2(8, -26), head + Vector2(-8, -26)]), HAT)
	_p(PackedVector2Array([head + Vector2(-10, -14), head + Vector2(10, -14), head + Vector2(9.4, -18), head + Vector2(-9.4, -18)]), Color("#3B6E4A"))

	# przednia ręka z sekatorem
	if arms_up:
		var c2 := sin(t * 12.0)
		_arm(front_sh, o + Vector2(10 - c2 * 3.0, -70 + c2 * 4.0), SHIRT)
	else:
		# lewa ręka przez tułów do rączek sekatora, prawa z przodu
		var hand2 := hand - dir * 7.0 + dir.orthogonal() * 2.0
		_arm(o + Vector2(-3, -42), hand2, SHIRT.darkened(0.08))
		_arm(front_sh, hand, SHIRT)
		_shears(hand, dir, open * 0.8)
		_c(hand2, 4.4, SKIN)
		_c(hand, 4.4, SKIN)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
