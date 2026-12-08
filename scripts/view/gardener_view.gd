extends Node2D
## Ogrodnik. Punkt (0,0) = stopy. Animacje: idle, walk, run, hop, cut, happy, sad.

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const SKIN := Color("#F2C29B")
const SHIRT := Color("#F4F1E8")
const OVERALL := Color("#3C7D4F")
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
		"hop":
			leg = 0.0
		"climb":
			leg = sin(_t * 12.0) * 0.8
			arms_up = true
		"happy":
			bob = absf(sin(_t * 9.0)) * 8.0
			arms_up = true
		"sad":
			bob = 0.0
		_:
			bob = sin(_t * 2.5) * 1.0
	var cutting := _cut_t > 0.0
	if cutting:
		lean = 0.08

	var sq := 1.0 + _squash * 0.18
	if anim == "hop":
		sq = 0.9
	draw_set_transform(Vector2.ZERO, lean, Vector2(sq, 1.0 / sq))
	var o := Vector2(0, -bob)
	DrawUtil.ellipse(self, Vector2(0, -1), Vector2(16, 3.5), Color(0, 0, 0, 0.18))
	var hip := o + Vector2(0, -26)
	var f1 := Vector2(-5 + leg * 9.0, 0)
	var f2 := Vector2(5 - leg * 9.0, 0)
	if anim == "hop":
		f1 = hip + Vector2(-9, 18)
		f2 = hip + Vector2(7, 20)
	draw_line(hip + Vector2(-4, 0), f1 + Vector2(0, -4), OVERALL.darkened(0.25), 7.0)
	draw_line(hip + Vector2(4, 0), f2 + Vector2(0, -4), OVERALL.darkened(0.25), 7.0)
	DrawUtil.ellipse(self, f1 + Vector2(3, -3), Vector2(7, 4), BOOT)
	DrawUtil.ellipse(self, f2 + Vector2(3, -3), Vector2(7, 4), BOOT)

	draw_rect(Rect2(o + Vector2(-11, -57), Vector2(22, 33)), SHIRT)
	draw_rect(Rect2(o + Vector2(-11, -44), Vector2(22, 20)), OVERALL)
	draw_line(o + Vector2(-8, -44), o + Vector2(-6, -56), OVERALL, 3.0)
	draw_line(o + Vector2(8, -44), o + Vector2(6, -56), OVERALL, 3.0)
	draw_rect(Rect2(o + Vector2(-5, -40), Vector2(10, 7)), OVERALL.darkened(0.15))

	var head := o + Vector2(2 + sin(_t * 40.0) * 3.0 * _shake, -67)
	if anim == "sad":
		head += Vector2(2, 3)
	draw_circle(head, 11.0, SKIN)
	draw_circle(head + Vector2(10, 1), 3.0, SKIN.darkened(0.08))
	draw_circle(head + Vector2(5, -2), 1.7, Color.BLACK)
	if anim == "happy":
		draw_arc(head + Vector2(4, 3), 4.0, 0.2, PI - 0.2, 8, Color("#7A3B2E"), 1.5)
	elif anim == "sad":
		draw_arc(head + Vector2(4, 7), 3.5, PI + 0.3, TAU - 0.3, 8, Color("#7A3B2E"), 1.5)
		DrawUtil.ellipse(self, head + Vector2(-9, -2 + fmod(_t * 10.0, 6.0)), Vector2(2, 3), Color("#7CC6F2"), 8)
	DrawUtil.ellipse(self, head + Vector2(0, -8), Vector2(19, 4.5), HAT)
	draw_rect(Rect2(head + Vector2(-9, -19), Vector2(18, 11)), HAT)
	draw_rect(Rect2(head + Vector2(-9, -12), Vector2(18, 3)), HANDLE)

	var shoulder := o + Vector2(3, -51)
	var hand := shoulder + Vector2(17, 7)
	if arms_up:
		hand = shoulder + Vector2(8, -22)
		draw_line(o + Vector2(-6, -51), o + Vector2(-14, -72), SHIRT.darkened(0.1), 6.0)
		draw_circle(o + Vector2(-14, -72), 4.0, SKIN)
	elif cutting:
		hand = shoulder + Vector2(20, 3)
	draw_line(shoulder, hand, SHIRT.darkened(0.1), 6.0)
	draw_circle(hand, 4.0, SKIN)

	var open := 0.15
	if cutting:
		open = sin((1.0 - _cut_t / _cut_len) * PI) * 0.7
	var dir := Vector2(1, 0.1).normalized()
	if arms_up:
		dir = Vector2(0.3, -1).normalized()
	var b1 := dir.rotated(-open) * 17.0
	var b2 := dir.rotated(open) * 17.0
	draw_line(hand, hand + b1, BLADE, 3.0)
	draw_line(hand, hand + b2, BLADE, 3.0)
	draw_line(hand, hand - b2 * 0.5, HANDLE, 4.0)
	draw_line(hand, hand - b1 * 0.5, HANDLE, 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
