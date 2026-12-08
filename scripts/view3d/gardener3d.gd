extends "res://scripts/view/gardener_view.gd"
## Ogrodnik 3D: „zabawkowa” postać z prostych brył, animowana proceduralnie.
## Węzeł 2D (pozycja z logiki gry) steruje modelem 3D; depth = odległość od fasady.

const K = preload("res://scripts/view3d/mesh_kit.gd")
const S := 0.01
const FACE_Y := 0.85  # obrót w 3/4: patrzy w prawo, trochę do kamery

var world: Node3D
var depth := 0.3
var depth_target := 0.3

var _root: Node3D
var _model: Node3D
var _body: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _shears_a: Node3D
var _shears_b: Node3D


func _ready() -> void:
	_root = Node3D.new()
	(world if world else self).add_child(_root)
	_model = Node3D.new()
	_model.rotation.y = FACE_Y
	_root.add_child(_model)

	_leg_l = _limb(_model, Vector3(-0.07, 0.36, 0), OVERALL.darkened(0.1), 0.055, 0.3, BOOT)
	_leg_r = _limb(_model, Vector3(0.07, 0.36, 0), OVERALL.darkened(0.1), 0.055, 0.3, BOOT)
	_body = Node3D.new()
	_body.position = Vector3(0, 0.36, 0)
	_model.add_child(_body)
	var torso := K.part(_body, K.capsule_mesh(0.14, 0.36), Vector3(0, 0.17, 0), SHIRT)
	torso.scale = Vector3(1.0, 1.0, 0.8)
	var overall := K.part(_body, K.capsule_mesh(0.15, 0.28), Vector3(0, 0.1, 0), OVERALL)
	overall.scale = Vector3(1.0, 1.0, 0.82)
	K.part(_body, K.box_mesh(Vector3(0.14, 0.1, 0.03)), Vector3(0, 0.2, 0.12), OVERALL, 0.006)
	for sx in [-0.06, 0.06]:
		var btn := K.part(_body, K.cyl_mesh(0.012, 0.012, 0.01, 8), Vector3(sx, 0.24, 0.135), Color("#F2D16B"), 0.0)
		btn.rotation.x = PI * 0.5
	_arm_l = _limb(_body, Vector3(-0.17, 0.3, 0), SHIRT, 0.045, 0.24, SKIN)
	_arm_r = _limb(_body, Vector3(0.17, 0.3, 0), SHIRT, 0.045, 0.24, SKIN)
	# sekator w prawej dłoni
	_shears_a = Node3D.new()
	_shears_a.position = Vector3(0, -0.3, 0.02)
	_arm_r.add_child(_shears_a)
	K.part(_shears_a, K.box_mesh(Vector3(0.025, 0.12, 0.02)), Vector3(0, -0.04, 0.03), HANDLE, 0.005)
	K.part(_shears_a, K.box_mesh(Vector3(0.015, 0.1, 0.008)), Vector3(0, -0.14, 0.04), BLADE, 0.004)
	_shears_b = Node3D.new()
	_shears_b.position = Vector3(0, -0.3, 0.02)
	_arm_r.add_child(_shears_b)
	K.part(_shears_b, K.box_mesh(Vector3(0.015, 0.1, 0.008)), Vector3(0, -0.14, 0.03), BLADE.darkened(0.1), 0.004)

	_head = Node3D.new()
	_head.position = Vector3(0, 0.42, 0)
	_body.add_child(_head)
	K.part(_head, K.sphere_mesh(0.14), Vector3(0, 0.12, 0), SKIN)
	K.part(_head, K.sphere_mesh(0.035), Vector3(0, 0.1, 0.14), SKIN.darkened(0.08), 0.006)
	for ex in [-0.05, 0.05]:
		K.part(_head, K.sphere_mesh(0.02), Vector3(ex, 0.15, 0.125), Color("#2B1D14"), 0.0)
		K.part(_head, K.sphere_mesh(0.025), Vector3(ex * 1.6, 0.08, 0.11), Color("#F09A8A"), 0.0)
	K.part(_head, K.box_mesh(Vector3(0.08, 0.012, 0.01)), Vector3(0, 0.04, 0.135), Color("#7A3B2A"), 0.0)
	var hair := K.part(_head, K.sphere_mesh(0.14), Vector3(0, 0.15, -0.03), Color("#7A4A2A"), 0.0)
	hair.scale = Vector3(1.02, 0.8, 0.95)
	# słomkowy kapelusz z czerwoną wstążką
	K.part(_head, K.cyl_mesh(0.27, 0.27, 0.025, 20), Vector3(0, 0.23, 0), HAT)
	K.part(_head, K.cyl_mesh(0.12, 0.14, 0.12, 16), Vector3(0, 0.29, 0), HAT.lightened(0.08))
	K.part(_head, K.cyl_mesh(0.142, 0.142, 0.03, 16), Vector3(0, 0.255, 0), HANDLE, 0.0)
	_root.position = Vector3(position.x * S, -position.y * S, depth)


func _exit_tree() -> void:
	if is_instance_valid(_root) and _root.get_parent() != self:
		_root.queue_free()


## Kończyna: przegub w `at`, rękaw/nogawka i dłoń/but na końcu.
func _limb(parent: Node3D, at: Vector3, col: Color, r: float, length: float, end_col: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	K.part(pivot, K.capsule_mesh(r, length), Vector3(0, -length * 0.5 + r * 0.5, 0), col)
	if end_col == BOOT:
		var boot := K.part(pivot, K.sphere_mesh(r * 1.35), Vector3(0, -length + r * 0.3, r * 0.6), end_col)
		boot.scale = Vector3(1.0, 0.7, 1.5)
	else:
		K.part(pivot, K.sphere_mesh(r * 1.1), Vector3(0, -length + r * 0.2, 0), end_col)
	return pivot


func _process(delta: float) -> void:
	_t += delta
	_cut_t = maxf(_cut_t - delta, 0.0)
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	_shake = move_toward(_shake, 0.0, delta * 2.5)
	depth = move_toward(depth, depth_target, delta * 2.5)
	_root.position = Vector3(position.x * S, -position.y * S, depth)
	_animate()


func _animate() -> void:
	var t := _t
	var leg := 0.0
	var arm_l := 0.0
	var arm_r := 0.0
	var arm_side := 0.0
	var bob := 0.0
	var lean := 0.0
	var head_x := 0.0
	var face := FACE_Y
	match anim:
		"walk":
			var s := sin(t * 11.0)
			leg = s * 0.6
			arm_l = -s * 0.5
			arm_r = s * 0.5
			bob = absf(cos(t * 11.0)) * 0.03
			lean = 0.06
		"run":
			var s := sin(t * 16.0)
			leg = s * 0.95
			arm_l = -s * 0.9
			arm_r = s * 0.9
			bob = absf(cos(t * 16.0)) * 0.06
			lean = 0.2
		"hop":
			leg = 0.0
			arm_l = -2.4
			arm_r = -2.4
			arm_side = 0.3
			_leg_l.rotation.x = -0.9
			_leg_r.rotation.x = 0.3
		"climb":
			var s := sin(t * 12.0)
			arm_l = -2.6 + s * 0.4
			arm_r = -2.6 - s * 0.4
			leg = s * 0.5
			face = 0.0
			head_x = -0.25
		"happy":
			arm_l = -2.6 + sin(t * 10.0) * 0.3
			arm_r = -2.6 - sin(t * 10.0) * 0.3
			arm_side = 0.4
			bob = absf(sin(t * 7.0)) * 0.12
			face = 0.2
		"sad":
			arm_l = 0.1
			arm_r = 0.1
			head_x = 0.45
			lean = 0.12
			face = 0.3
		_:
			bob = sin(t * 2.4) * 0.008
			arm_l = sin(t * 2.4) * 0.05
			arm_r = -sin(t * 2.4) * 0.05
	if _cut_t > 0.0:
		var k := 1.0 - _cut_t / _cut_len
		var snap := sin(k * PI)
		arm_r = -1.3 * snap - 0.3
		lean += 0.08 * snap
		_shears_a.rotation.z = 0.35 * (1.0 - snap)
		_shears_b.rotation.z = -0.35 * (1.0 - snap)
	else:
		_shears_a.rotation.z = 0.25
		_shears_b.rotation.z = -0.25
	if anim != "hop":
		_leg_l.rotation.x = leg
		_leg_r.rotation.x = -leg
	_arm_l.rotation = Vector3(arm_l, 0, -arm_side)
	_arm_r.rotation = Vector3(arm_r, 0, arm_side)
	_model.rotation.y = lerp_angle(_model.rotation.y, face, 0.2)
	_model.position.y = bob
	_body.rotation.x = lean
	_head.rotation = Vector3(head_x, sin(_shake * 30.0) * 0.4 * _shake, 0)
	var sq := _squash * 0.25
	_model.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)


func _draw() -> void:
	pass
