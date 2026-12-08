extends Node3D
## Świat 3D: niebo, słońce z cieniami, mgła oddalenia, kamera podążająca za ogrodnikiem
## oraz tło miasta budowane kawałkami (dalsze kamienice, pinie, cyprysy, Koloseum, kopuła, wzgórza).

const K = preload("res://scripts/view3d/mesh_kit.gd")
const DrawUtil = preload("res://scripts/view/draw_util.gd")
const S := 0.01
const CHUNK := 24.0
const CAM_BACK := Vector3(-1.1, 1.05, 7.6)
const LOOK_AHEAD := Vector3(1.9, 0.75, 0.0)

var city: Dictionary = {}
var camera: Camera3D

var _chunks := {}
var _ground: MeshInstance3D
var _look := Vector3.ZERO
var _started := false
var _facades: Array = []


func _ready() -> void:
	var p: Dictionary = city.get("palette", {})
	for f in p.get("facades", ["#E8A15C"]):
		_facades.append(Color.html(String(f)))
	var sky_top := DrawUtil.color_of(city.get("sky", {}).get("top"), Color("#4FA8E8"))
	var sky_bot := DrawUtil.color_of(city.get("sky", {}).get("bottom"), Color("#FFD9A0"))

	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_bot
	sky_mat.ground_horizon_color = sky_bot
	sky_mat.ground_bottom_color = sky_bot.darkened(0.3)
	sky_mat.sun_angle_max = 20.0
	sky_mat.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = sky_bot.lerp(Color.WHITE, 0.25)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	env.glow_enabled = false
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_color = Color("#FFE3B8")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.7
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 26.0
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.2
	camera.far = 260.0
	add_child(camera)
	camera.make_current()

	var st := K.begin()
	K.box(st, Vector3(0, -0.3, -60.0), Vector3(400.0, 0.2, 130.0), DrawUtil.color_of(p.get("hills"), Color("#A9BF8E")).darkened(0.1))
	_ground = MeshInstance3D.new()
	_ground.mesh = K.finish(st)
	_ground.material_override = K.toon(Color.WHITE, 0.0, true)
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)


## Ustawia kamerę za punktem `focus` (pozycja ogrodnika w 3D).
func follow(focus: Vector3, delta: float, shake: float) -> void:
	var target := Vector3(focus.x, focus.y, 0.0) + LOOK_AHEAD
	if not _started:
		_look = target
		_started = true
	else:
		_look = _look.lerp(target, 1.0 - exp(-delta * 4.5))
	camera.position = _look + CAM_BACK
	camera.look_at(_look, Vector3.UP)
	camera.h_offset = randf_range(-1, 1) * 0.06 * shake
	camera.v_offset = randf_range(-1, 1) * 0.06 * shake
	_ground.position.x = _look.x
	_update_chunks(_look.x)


func _update_chunks(x: float) -> void:
	var c0 := int(floor((x - 40.0) / CHUNK))
	var c1 := int(floor((x + 70.0) / CHUNK))
	for c in range(c0, c1 + 1):
		if not _chunks.has(c):
			_chunks[c] = _build_chunk(c)
	for c in _chunks.keys():
		if c < c0 - 1:
			(_chunks[c] as Node).queue_free()
			_chunks.erase(c)


## Obłoczek kurzu przy lądowaniu / starcie biegu (pozycja w świecie 2D).
func puff(at: Vector2, count: int, depth: float = 0.3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = maxi(count * 2, 4)
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.mesh = K.sphere_mesh(0.05)
	p.material_override = K.toon(Color("#F3E6D0"), 0.0, false, 0.3)
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, 0.3, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.position = Vector3(at.x * S, -at.y * S + 0.05, depth)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


# ------------------------------------------------------------------ tło miasta

func _build_chunk(c: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(city.get("levels", [{}])[0].get("seed", 7)), c))
	var x0 := c * CHUNK
	var node := Node3D.new()
	var st := K.begin()
	var p: Dictionary = city.get("palette", {})
	var roof := DrawUtil.color_of(p.get("roof"), Color("#B5523B"))
	var trees := DrawUtil.color_of(p.get("trees"), Color("#5F7F4F"))
	var hills := DrawUtil.color_of(p.get("hills"), Color("#A9BF8E"))

	# 1. druga linia kamienic (za ulicą)
	var bx := x0
	while bx < x0 + CHUNK:
		var w := rng.randf_range(3.0, 5.0)
		var h := rng.randf_range(4.5, 8.5)
		var zc := rng.randf_range(-8.5, -7.0)
		var col: Color = _facades[rng.randi() % _facades.size()]
		col = col.lerp(Color("#F2D9C0"), 0.15)
		K.box(st, Vector3(bx + w * 0.5, h * 0.5 - 0.3, zc), Vector3(w, h + 0.6, 3.0), col)
		if rng.randf() < 0.6:
			K.roof_prism(st, Vector3(bx + w * 0.5, h, zc), w + 0.2, 3.3, 1.0, roof)
		else:
			K.box(st, Vector3(bx + w * 0.5, h + 0.05, zc + 1.45), Vector3(w, 0.15, 0.15), col.lightened(0.2))
		var wy := 1.4
		while wy < h - 0.6:
			var wx := bx + 0.7
			while wx < bx + w - 0.5:
				K.box(st, Vector3(wx, wy, zc + 1.52), Vector3(0.42, 0.62, 0.06), Color("#3E5A6E") if rng.randf() < 0.8 else Color("#FFE29A"))
				K.box(st, Vector3(wx - 0.3, wy, zc + 1.53), Vector3(0.13, 0.62, 0.05), col.darkened(0.35))
				K.box(st, Vector3(wx + 0.3, wy, zc + 1.53), Vector3(0.13, 0.62, 0.05), col.darkened(0.35))
				wx += 1.0
			wy += 1.3
		bx += w + rng.randf_range(0.0, 0.4)

	# 2. pinie i cyprysy
	for i in rng.randi_range(3, 5):
		var tx := x0 + rng.randf() * CHUNK
		var tz := rng.randf_range(-20.0, -13.0)
		if rng.randf() < 0.55:
			var th := rng.randf_range(6.0, 9.0)
			K.cylinder(st, Vector3(tx, 0, tz), 0.22, 0.14, th, Color("#7A5A45"), 6)
			K.ellipsoid(st, Vector3(tx, th + 0.3, tz), Vector3(rng.randf_range(2.5, 3.6), 1.0, 2.2), trees.lightened(rng.randf_range(0.0, 0.1)), 12, 6)
		else:
			var ch := rng.randf_range(5.0, 8.0)
			K.ellipsoid(st, Vector3(tx, ch * 0.5, tz), Vector3(0.6, ch * 0.5, 0.6), trees.darkened(0.25), 8, 6)

	# 3. odległe wzgórza i dachy
	for i in 2:
		var hx := x0 + rng.randf() * CHUNK
		K.ellipsoid(st, Vector3(hx, -2.0, rng.randf_range(-75.0, -60.0)), Vector3(rng.randf_range(18.0, 26.0), rng.randf_range(8.0, 13.0), 10.0), hills.lightened(rng.randf_range(0.0, 0.12)), 14, 7, true)
	var rx := x0
	while rx < x0 + CHUNK:
		var w2 := rng.randf_range(2.5, 4.0)
		var h2 := rng.randf_range(3.0, 7.0)
		var z2 := rng.randf_range(-34.0, -26.0)
		var c2: Color = (_facades[rng.randi() % _facades.size()] as Color).lerp(Color("#E8D6C8"), 0.4)
		K.box(st, Vector3(rx + w2 * 0.5, h2 * 0.5, z2), Vector3(w2, h2, 3.0), c2)
		K.roof_prism(st, Vector3(rx + w2 * 0.5, h2, z2), w2 + 0.2, 3.2, 0.8, roof.lerp(Color("#E8D6C8"), 0.3))
		rx += w2 + rng.randf_range(0.5, 2.5)

	# 4. zabytki: kolejno Koloseum, Bazylika, Panteon/obelisk – co kilka kawałków
	var k := posmod(c, 3)
	if k == 0:
		_colosseum(st, Vector3(x0 + CHUNK * 0.55, 0, -46.0))
	elif k == 1:
		_basilica(st, Vector3(x0 + CHUNK * 0.4, 0, -55.0))
	else:
		_obelisk(st, Vector3(x0 + CHUNK * 0.3, 0, -22.0))
		_aqueduct(st, Vector3(x0 + 2.0, 0, -40.0), CHUNK * 0.8)

	var mi := MeshInstance3D.new()
	mi.mesh = K.finish(st)
	mi.material_override = K.toon(Color.WHITE, 0.0, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)

	# chmury
	var cl := K.begin()
	for i in 2:
		var cc := Vector3(x0 + rng.randf() * CHUNK, rng.randf_range(16.0, 24.0), rng.randf_range(-90.0, -70.0))
		for j in 5:
			K.ellipsoid(cl, cc + Vector3(j * 2.2 - 4.4, rng.randf_range(0, 1.2) - absf(j - 2) * 0.5, rng.randf() * 1.5), Vector3(2.4, 1.6, 1.6), Color.WHITE, 10, 6)
	var cm := MeshInstance3D.new()
	cm.mesh = K.finish(cl)
	cm.material_override = K.toon(Color(1, 0.98, 0.95), 0.0, true, 0.35)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(cm)
	add_child(node)
	return node


func _colosseum(st: SurfaceTool, c: Vector3) -> void:
	var stone := Color("#DCC9A6")
	var r := 7.0
	var seg := 40
	for i in seg:
		var a := TAU * i / seg
		var tiers := 4
		# zrujnowana część: niższa
		if a > PI * 1.15 and a < PI * 1.75:
			tiers = 2 + (i % 2)
		var d := Vector3(cos(a), 0, sin(a))
		for t in tiers:
			var y := t * 2.1
			var p := c + d * r + Vector3(0, y + 1.05, 0)
			K.box(st, p, Vector3(0.35, 2.1, 0.6), stone.darkened(0.04 * t), PI * 0.5 - a)
			K.box(st, p + Vector3(0, 0.95, 0), Vector3(1.15, 0.25, 0.65), stone.lightened(0.05), PI * 0.5 - a)
	K.cylinder(st, c, r - 0.4, r - 0.4, 4.0, stone.darkened(0.35), 32)


func _basilica(st: SurfaceTool, c: Vector3) -> void:
	var marble := Color("#EEE5D3")
	K.box(st, c + Vector3(0, 3.5, 6.0), Vector3(16.0, 7.0, 4.0), marble)
	for i in 8:
		K.cylinder(st, c + Vector3(-6.3 + i * 1.8, 0, 8.2), 0.35, 0.35, 6.0, marble.lightened(0.05), 8)
	K.roof_prism(st, c + Vector3(0, 7.0, 6.0), 6.0, 4.2, 1.4, marble.darkened(0.08))
	K.cylinder(st, c + Vector3(0, 7.0, 0), 4.4, 4.4, 3.6, marble.darkened(0.05), 24)
	K.ellipsoid(st, c + Vector3(0, 10.5, 0), Vector3(4.6, 5.6, 4.6), Color("#9EB2B8"), 20, 10, true)
	K.cylinder(st, c + Vector3(0, 15.8, 0), 0.8, 0.7, 1.6, marble, 12)
	K.ellipsoid(st, c + Vector3(0, 17.4, 0), Vector3(0.7, 0.8, 0.7), Color("#9EB2B8"), 10, 6, true)
	K.box(st, c + Vector3(0, 18.6, 0), Vector3(0.12, 0.9, 0.12), Color("#C9A13A"))
	K.box(st, c + Vector3(0, 18.7, 0), Vector3(0.5, 0.12, 0.12), Color("#C9A13A"))


func _obelisk(st: SurfaceTool, c: Vector3) -> void:
	var stone := Color("#D8C29E")
	K.box(st, c + Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.6), stone.darkened(0.1))
	K.cylinder(st, c + Vector3(0, 1.2, 0), 0.55, 0.35, 9.0, stone, 4)
	K.cylinder(st, c + Vector3(0, 10.2, 0), 0.35, 0.0, 0.8, stone.lightened(0.1), 4)


func _aqueduct(st: SurfaceTool, c: Vector3, length: float) -> void:
	var stone := Color("#C9A98A")
	var x := 0.0
	while x < length:
		K.box(st, c + Vector3(x, 2.5, 0), Vector3(0.7, 5.0, 1.2), stone)
		x += 2.6
	K.box(st, c + Vector3(length * 0.5, 5.4, 0), Vector3(length + 0.7, 0.9, 1.25), stone.lightened(0.05))
