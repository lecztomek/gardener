extends "res://scripts/view/plant_view.gd"
## Roślina 3D. Węzeł 2D (pozycja w świecie gry) steruje bryłą 3D w świecie `world`.
## Ten sam interfejs co wersja 2D: on_cut(), set_bloomed(), set_damaged(), on_confirmed().

const K = preload("res://scripts/view3d/mesh_kit.gd")
const S := 0.01

var world: Node3D
var depth := 0.3

var _body: Node3D
var _fol: Node3D
var _flw: Node3D
var _fol_parts: Array = []
var _flw_parts: Array = []
var _leaf_fx: CPUParticles3D
var _spark_fx: CPUParticles3D


func _ready() -> void:
	_body = Node3D.new()
	(world if world else self).add_child(_body)
	_body.position = Vector3(position.x * S, -position.y * S, depth)
	_body.rotation.y = randf_range(-0.5, 0.5)
	var pot := Color("#C8693E")
	K.part(_body, K.cyl_mesh(0.13, 0.095, 0.22, 14), Vector3(0, 0.11, 0), pot)
	K.part(_body, K.cyl_mesh(0.15, 0.15, 0.05, 14), Vector3(0, 0.22, 0), pot.darkened(0.12))
	K.part(_body, K.cyl_mesh(0.125, 0.125, 0.02, 14), Vector3(0, 0.245, 0), Color("#5A3B24"), 0.0)
	_fol = Node3D.new()
	_fol.position = Vector3(0, 0.25, 0)
	_body.add_child(_fol)
	_flw = Node3D.new()
	_fol.add_child(_flw)
	_build_shape(String(species.get("shape", "round")))
	_flw.scale = Vector3.ONE * 0.45
	_leaf_fx = _particles(Color("#5E9E48"), 0.04, 14, 1.0)
	_spark_fx = _particles(Color(1.0, 0.92, 0.5), 0.03, 16, 0.7)
	_spark_fx.gravity = Vector3(0, 0.6, 0)


func _exit_tree() -> void:
	if is_instance_valid(_body) and _body.get_parent() != self:
		_body.queue_free()


func _leaf(p: Vector3, r: float, c: Color) -> void:
	_fol_parts.append(K.part(_fol, K.sphere_mesh(r), p, c, 0.01))


func _bloom(p: Vector3, r: float, c: Color) -> void:
	_flw_parts.append(K.part(_flw, K.sphere_mesh(r), p, c, 0.008))


func _build_shape(shape: String) -> void:
	var f := _foliage
	var c := _flower
	match shape:
		"spiky":  # lawenda: pęk smukłych łodyżek z fioletowymi kłosami
			for i in 9:
				var a := TAU * i / 9.0
				var tilt := 0.25 + 0.1 * (i % 3)
				var stem := K.part(_fol, K.capsule_mesh(0.018, 0.42), Vector3(cos(a) * 0.05, 0.2, sin(a) * 0.05), f, 0.006)
				stem.rotation = Vector3(sin(a) * tilt, 0, -cos(a) * tilt)
				_fol_parts.append(stem)
				var tip := K.part(_flw, K.capsule_mesh(0.035, 0.16), Vector3(cos(a) * 0.14, 0.42, sin(a) * 0.14), c, 0.008)
				tip.rotation = stem.rotation
				_flw_parts.append(tip)
		"round":  # pelargonia: kula liści i kuliste baldachy kwiatów
			for p in [Vector3(0, 0.1, 0), Vector3(-0.11, 0.08, 0.04), Vector3(0.11, 0.08, -0.03), Vector3(0, 0.16, 0.08), Vector3(0.02, 0.2, -0.06)]:
				_leaf(p, 0.11, f.lightened(randf_range(-0.05, 0.08)))
			for p in [Vector3(-0.08, 0.3, 0.04), Vector3(0.09, 0.28, 0.05), Vector3(0.0, 0.34, -0.04)]:
				_bloom(p, 0.075, c)
		"rose":  # róża: ciemny krzew i kilka kwiatów
			for p in [Vector3(0, 0.12, 0), Vector3(-0.1, 0.18, 0.03), Vector3(0.1, 0.2, -0.02), Vector3(0, 0.27, 0.02), Vector3(0.05, 0.08, 0.09)]:
				_leaf(p, 0.1, f.lightened(randf_range(-0.05, 0.08)))
			for p in [Vector3(-0.1, 0.3, 0.08), Vector3(0.1, 0.33, 0.06), Vector3(0.0, 0.4, 0.0)]:
				_bloom(p, 0.06, c)
				_bloom(p + Vector3(0, 0.03, 0), 0.035, c.lightened(0.25))
		"cluster":  # hortensja: duże niebieskie kule
			for p in [Vector3(0, 0.1, 0), Vector3(-0.12, 0.1, 0.03), Vector3(0.12, 0.1, 0.02)]:
				_leaf(p, 0.12, f.lightened(randf_range(-0.05, 0.08)))
			for p in [Vector3(-0.09, 0.26, 0.04), Vector3(0.1, 0.25, 0.04), Vector3(0, 0.32, -0.03)]:
				_bloom(p, 0.11, c.lightened(randf_range(-0.05, 0.12)))
		"bonsai":  # bonsai: wygięty pień i płaskie poduchy listowia
			var trunk := K.part(_fol, K.cyl_mesh(0.025, 0.045, 0.32, 8), Vector3(0.03, 0.14, 0), Color("#6B4A2B"), 0.006)
			trunk.rotation.z = -0.35
			_fol_parts.append(trunk)
			var br := K.part(_fol, K.cyl_mesh(0.015, 0.025, 0.2, 8), Vector3(-0.05, 0.28, 0), Color("#6B4A2B"), 0.006)
			br.rotation.z = 1.0
			_fol_parts.append(br)
			for p in [Vector3(0.1, 0.32, 0), Vector3(-0.14, 0.32, 0.02), Vector3(-0.02, 0.42, -0.02)]:
				var pad := K.part(_fol, K.sphere_mesh(0.1), p, f.lightened(randf_range(0.0, 0.1)), 0.008)
				pad.scale = Vector3(1.3, 0.55, 1.0)
				_fol_parts.append(pad)
			for p in [Vector3(0.12, 0.37, 0.06), Vector3(-0.12, 0.37, 0.07), Vector3(0.0, 0.47, 0.05)]:
				_bloom(p, 0.035, c)
		"cactus":  # kaktus: kolumna z ramionami i żółtym kwiatem
			_fol_parts.append(K.part(_fol, K.capsule_mesh(0.08, 0.42), Vector3(0, 0.2, 0), f, 0.01))
			var arm := K.part(_fol, K.capsule_mesh(0.045, 0.18), Vector3(0.11, 0.22, 0), f.lightened(0.05), 0.008)
			_fol_parts.append(arm)
			var arm2 := K.part(_fol, K.capsule_mesh(0.04, 0.14), Vector3(-0.1, 0.18, 0), f.lightened(0.05), 0.008)
			_fol_parts.append(arm2)
			_bloom(Vector3(0, 0.43, 0), 0.05, c)
		_:
			_leaf(Vector3(0, 0.15, 0), 0.15, f)
			_bloom(Vector3(0, 0.3, 0), 0.07, c)


func _particles(c: Color, size: float, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.mesh = K.box_mesh(Vector3(size, size * 0.4, size))
	p.material_override = K.toon(c, 0.0, false, 0.4)
	p.direction = Vector3(0, 1, 0.4)
	p.spread = 70.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, -3.5, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.position = Vector3(0, 0.5, 0.05)
	_body.add_child(p)
	return p


func _paint(parts: Array, c: Color) -> void:
	for mi in parts:
		(mi as MeshInstance3D).material_override = K.toon(c, 0.01)


func on_cut() -> void:
	cuts += 1
	_squash = 1.0
	_leaf_fx.restart()


func set_bloomed() -> void:
	bloomed = true
	_hop = 1.0
	_pop = 1.0
	for mi in _flw_parts:
		var col := ((mi as MeshInstance3D).material_override as StandardMaterial3D).albedo_color
		(mi as MeshInstance3D).material_override = K.toon(col, 0.008, false, 0.35)
	_spark_fx.restart()


func set_damaged() -> void:
	damaged = true
	bloomed = false
	_squash = 1.0
	_paint(_fol_parts, Color("#8A6B3F"))
	_paint(_flw_parts, Color("#6E5233"))
	_leaf_fx.material_override = K.toon(Color("#9C7A45"), 0.0, false, 0.2)
	_leaf_fx.restart()


func on_confirmed(ok: bool) -> void:
	confirmed = true
	confirmed_ok = ok
	if ok:
		_hop = 1.0
		_spark_fx.restart()


func _process(delta: float) -> void:
	_t += delta
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	_hop = move_toward(_hop, 0.0, delta * 3.0)
	_pop = move_toward(_pop, 0.0, delta * 2.5)
	_bloom_k = move_toward(_bloom_k, 1.0 if bloomed else 0.0, delta * 4.0)
	var trim := 1.0 - minf(float(cuts), 6.0) * 0.05
	var sq := 1.0 + _squash * 0.18
	var pop := 1.0 + sin(_pop * PI) * 0.25 * _pop
	_fol.position.y = 0.25 + sin(_hop * PI) * 0.09
	_fol.rotation.z = (0.35 if damaged else 0.0) + sin(_t * 1.8 + _phase) * 0.05
	_fol.rotation.x = sin(_t * 1.3 + _phase) * 0.03
	_fol.scale = Vector3(trim * sq * pop, trim / sq * pop * (0.8 if damaged else 1.0), trim * sq * pop)
	_flw.scale = Vector3.ONE * lerpf(0.45, 1.1, _bloom_k)


func _draw() -> void:
	pass
