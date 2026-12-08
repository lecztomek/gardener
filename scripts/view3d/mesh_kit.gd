extends RefCounted
## Narzędzia 3D: składanie wielu brył w JEDNĄ siatkę (kolory w wierzchołkach → 1 wywołanie rysowania)
## oraz materiały „kreskówkowe” (toon + poświata krawędzi + opcjonalny kontur).

const S := 0.01  # 1 piksel świata 2D = 1 cm w 3D

static var _mats := {}


## Materiał kreskówkowy. outline > 0 dodaje kontur metodą „odwróconej skorupy”.
static func toon(color: Color, outline: float = 0.0, vertex_colors: bool = false, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.3f|%s|%.2f" % [color.to_html(), outline, vertex_colors, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.9
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	if vertex_colors:
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if outline > 0.0:
		m.next_pass = outline_mat(outline)
	_mats[key] = m
	return m


static func outline_mat(width: float) -> StandardMaterial3D:
	var key := "outline|%.3f" % width
	if _mats.has(key):
		return _mats[key]
	var o := StandardMaterial3D.new()
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.albedo_color = Color(0.22, 0.12, 0.08)
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = width
	_mats[key] = o
	return o


## Pojedyncza bryła z materiałem kreskówkowym (do postaci i roślin).
static func part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, outline: float = 0.012) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = toon(color, outline)
	parent.add_child(mi)
	return mi


static func sphere_mesh(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


static func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 4
	return m


static func cyl_mesh(r_top: float, r_bottom: float, h: float, seg: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


# ------------------------------------------------------------------ składanie siatek

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool) -> ArrayMesh:
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(d)


## Prostopadłościan o środku c i wymiarach s, opcjonalnie obrócony wokół osi Y / X.
static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, rot_y: float = 0.0, rot_x: float = 0.0) -> void:
	var b := Basis(Vector3.UP, rot_y) * Basis(Vector3.RIGHT, rot_x)
	var h := s * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return c + b * Vector3(x * h.x, y * h.y, z * h.z)
	var faces := [
		[Vector3(0, 0, 1), [-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]],
		[Vector3(0, 0, -1), [1, -1, -1], [-1, -1, -1], [-1, 1, -1], [1, 1, -1]],
		[Vector3(1, 0, 0), [1, -1, 1], [1, -1, -1], [1, 1, -1], [1, 1, 1]],
		[Vector3(-1, 0, 0), [-1, -1, -1], [-1, -1, 1], [-1, 1, 1], [-1, 1, -1]],
		[Vector3(0, 1, 0), [-1, 1, 1], [1, 1, 1], [1, 1, -1], [-1, 1, -1]],
		[Vector3(0, -1, 0), [-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1]],
	]
	for f in faces:
		var n: Vector3 = b * (f[0] as Vector3)
		var v := []
		for k in range(1, 5):
			var q: Array = f[k]
			v.append(p.call(q[0], q[1], q[2]))
		_quad(st, v[0], v[1], v[2], v[3], n, col)


## Graniastosłup trójkątny wzdłuż X (dach dwuspadowy). c = środek podstawy.
static func roof_prism(st: SurfaceTool, c: Vector3, length: float, depth: float, height: float, col: Color) -> void:
	var x0 := c.x - length * 0.5
	var x1 := c.x + length * 0.5
	var zf := c.z + depth * 0.5
	var zb := c.z - depth * 0.5
	var yt := c.y + height
	var top_f := Vector3(0, depth * 0.5, height).normalized()
	var top_b := Vector3(0, depth * 0.5, -height).normalized()
	_quad(st, Vector3(x0, c.y, zf), Vector3(x1, c.y, zf), Vector3(x1, yt, c.z), Vector3(x0, yt, c.z), top_f, col)
	_quad(st, Vector3(x1, c.y, zb), Vector3(x0, c.y, zb), Vector3(x0, yt, c.z), Vector3(x1, yt, c.z), top_b, col.darkened(0.1))
	var side := col.darkened(0.15)
	for x in [x0, x1]:
		var n := Vector3(-1 if x == x0 else 1, 0, 0)
		st.set_color(side)
		st.set_normal(n)
		st.add_vertex(Vector3(x, c.y, zf))
		st.set_color(side)
		st.set_normal(n)
		st.add_vertex(Vector3(x, c.y, zb))
		st.set_color(side)
		st.set_normal(n)
		st.add_vertex(Vector3(x, yt, c.z))


## Walec / stożek ścięty: base = środek podstawy.
static func cylinder(st: SurfaceTool, base: Vector3, r_bottom: float, r_top: float, h: float, col: Color, seg: int = 12) -> void:
	for i in seg:
		var a0 := TAU * float(i) / seg
		var a1 := TAU * float(i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n := (d0 + d1).normalized()
		_quad(st, base + d0 * r_bottom, base + d1 * r_bottom, base + d1 * r_top + Vector3(0, h, 0), base + d0 * r_top + Vector3(0, h, 0), n, col)
		if r_top > 0.001:
			var tc := base + Vector3(0, h, 0)
			for v in [tc, tc + d1 * r_top, tc + d0 * r_top]:
				st.set_color(col)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)


## Elipsoida o promieniach r.
static func ellipsoid(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, seg: int = 12, rings: int = 7, upper_only: bool = false) -> void:
	var ring_end := rings if not upper_only else int(ceil(rings * 0.5))
	for j in ring_end:
		var t0 := PI * float(j) / rings
		var t1 := PI * float(j + 1) / rings
		for i in seg:
			var a0 := TAU * float(i) / seg
			var a1 := TAU * float(i + 1) / seg
			var u := func(t: float, a: float) -> Vector3: return Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
			var n00: Vector3 = u.call(t0, a0)
			var n01: Vector3 = u.call(t0, a1)
			var n11: Vector3 = u.call(t1, a1)
			var n10: Vector3 = u.call(t1, a0)
			var nn := (n00 + n01 + n11 + n10).normalized()
			_quad(st, c + n00 * r, c + n01 * r, c + n11 * r, c + n10 * r, nn, col)
