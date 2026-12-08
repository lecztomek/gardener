extends "res://scripts/view/street_view.gd"
## Ulica w 3D: te same dane kamienic co w 2D, ale każda kamienica to jedna złożona siatka 3D
## (fasada z głębią, wpuszczone okna, okiennice, wystające balkony, markizy, dachy, latarnie).
## Oś X = X świata 2D * 0.01, Y = -Y 2D * 0.01, fasada w płaszczyźnie z = 0, ulica w stronę +z.

const K = preload("res://scripts/view3d/mesh_kit.gd")
const S := 0.01
const DEPTH := 3.0
const BALCONY_D := 0.6


func _spawn_view(b: Dictionary) -> Node:
	var root := Node3D.new()
	var st := K.begin()
	_build(st, b)
	var mi := MeshInstance3D.new()
	mi.mesh = K.finish(st)
	mi.material_override = K.toon(Color.WHITE, 0.0, true)
	root.add_child(mi)
	# napisy: szyld lokalu i marmurowa tabliczka
	var x := float(b["x"]) * S
	var w := float(b["w"]) * S
	var sign: String = b["sign"]
	if sign != "":
		var l := Label3D.new()
		l.text = sign
		l.font_size = 40
		l.pixel_size = 0.004
		l.modulate = Color("#F7E7B4")
		l.outline_size = 0
		l.position = Vector3(x + 0.3 + (w - 0.6) * 0.3, 0.67, 0.09)
		root.add_child(l)
	var plaque: String = b["plaque"]
	if plaque != "":
		var p := Label3D.new()
		p.text = plaque
		p.font_size = 28
		p.pixel_size = 0.0035
		p.modulate = Color("#2B2B2B")
		p.outline_size = 0
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		p.position = Vector3(x + 0.34, 0.55, 0.05)
		root.add_child(p)
	return root


func _spawn_ladder(lx: float, top: float, bottom: float) -> Node:
	var st := K.begin()
	var x := lx * S
	var y0 := -bottom * S
	var y1 := -top * S + 0.3
	var wood := Color("#9A6A3A")
	for dx in [-0.11, 0.11]:
		K.box(st, Vector3(x + dx, (y0 + y1) * 0.5, 0.3), Vector3(0.04, y1 - y0, 0.04), wood)
	var y := y0 + 0.12
	while y < y1 - 0.05:
		K.box(st, Vector3(x, y, 0.3), Vector3(0.22, 0.025, 0.03), wood.lightened(0.1))
		y += 0.15
	var mi := MeshInstance3D.new()
	mi.mesh = K.finish(st)
	mi.material_override = K.toon(Color.WHITE, 0.0, true)
	return mi


func _build(st: SurfaceTool, b: Dictionary) -> void:
	var x := float(b["x"]) * S
	var w := float(b["w"]) * S
	var h := float(b["h"]) * S
	var cx := x + w * 0.5
	var facade: Color = b["facade"]
	var shutters: Color = b["shutters"]
	var trim: Color = _pal["trim"]
	var roof: Color = _pal["roof"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["seed"])

	# --- ulica przed kamienicą: chodnik, krawężnik, bruk
	var gl := float(b["ground_l"]) * S
	var gr := float(b["ground_r"]) * S
	gr = minf(gr, x + w + 1.15)
	var gw := gr - gl
	var gc := (gl + gr) * 0.5
	K.box(st, Vector3(gc, -0.06, 0.9), Vector3(gw, 0.12, 1.8), trim.darkened(0.12))
	K.box(st, Vector3(gc, -0.1, 1.85), Vector3(gw, 0.12, 0.1), trim.darkened(0.3))
	K.box(st, Vector3(gc, -0.2, 6.0), Vector3(gw, 0.12, 8.2), _pal["cobble"])
	var row := 0
	var z := 2.3
	while z < 9.0:
		var sx := gl + (0.09 if row % 2 == 1 else 0.0)
		while sx < gr:
			if rng.randf() < 0.35:
				K.box(st, Vector3(sx, -0.135, z), Vector3(0.15, 0.01, 0.15), (_pal["cobble"] as Color).lightened(0.08))
			sx += 0.18
		z += 0.18
		row += 1
	K.box(st, Vector3(gc, -0.7, -1.5), Vector3(gw, 1.2, 3.0), facade.darkened(0.3))

	# --- bryła, boniowanie, gzymsy pięter
	K.box(st, Vector3(cx, h * 0.5, -DEPTH * 0.5), Vector3(w, h, DEPTH), facade)
	var qy := 0.1
	var alt := false
	while qy < h - 0.1:
		var qw := 0.22 if alt else 0.14
		K.box(st, Vector3(x + qw * 0.5, qy, 0.015), Vector3(qw, 0.16, 0.03), facade.lightened(0.1))
		K.box(st, Vector3(x + w - qw * 0.5, qy, 0.015), Vector3(qw, 0.16, 0.03), facade.lightened(0.1))
		qy += 0.2
		alt = not alt
	var fy := 1.1
	while fy < h - 0.2:
		K.box(st, Vector3(cx, fy - 0.02, 0.02), Vector3(w, 0.05, 0.04), facade.darkened(0.1))
		fy += 1.1
	K.box(st, Vector3(cx, 0.2, 0.02), Vector3(w, 0.4, 0.04), facade.darkened(0.12))

	# --- gzyms i dach
	K.box(st, Vector3(cx, h + 0.07, -DEPTH * 0.5 + 0.05), Vector3(w + 0.16, 0.14, DEPTH + 0.2), trim)
	if b["tiles"]:
		K.roof_prism(st, Vector3(cx, h + 0.14, -DEPTH * 0.5), w + 0.24, DEPTH + 0.4, 0.9, roof)
		var tz := 0.15
		var ty := h + 0.14
		while tz > -DEPTH * 0.5:
			K.box(st, Vector3(cx, ty + 0.02, tz), Vector3(w + 0.24, 0.04, 0.05), roof.darkened(0.15))
			tz -= 0.18
			ty += 0.9 * 0.18 / (DEPTH * 0.5 + 0.2)
		K.box(st, Vector3(x + w * 0.75, h + 0.7, -1.0), Vector3(0.22, 0.6, 0.22), facade.darkened(0.15))
		K.box(st, Vector3(x + w * 0.75, h + 1.02, -1.0), Vector3(0.3, 0.06, 0.3), trim.darkened(0.1))
	else:
		var px := x + 0.05
		while px < x + w - 0.04:
			K.box(st, Vector3(px, h + 0.28, 0.0), Vector3(0.05, 0.26, 0.05), trim.darkened(0.05))
			px += 0.12
		K.box(st, Vector3(cx, h + 0.44, 0.0), Vector3(w, 0.06, 0.1), trim)

	# --- okna z głębią: rama, wpuszczona szyba, parapet, okiennice
	var cols := maxi(1, int((w - 0.4) / 0.9))
	var step := w / float(cols)
	var floor_y := 1.1
	while floor_y < h - 0.4:
		for i in cols:
			var wx := x + step * (i + 0.5)
			var wy := floor_y + 0.5
			var lit := rng.randf() < 0.2
			K.box(st, Vector3(wx, wy, 0.03), Vector3(0.56, 0.76, 0.06), trim)
			K.box(st, Vector3(wx, wy, 0.04), Vector3(0.44, 0.64, 0.05), Color("#FFE29A") if lit else Color("#2E4A63"))
			K.box(st, Vector3(wx, wy + 0.42, 0.06), Vector3(0.66, 0.08, 0.12), trim.darkened(0.05))
			K.box(st, Vector3(wx, wy - 0.4, 0.08), Vector3(0.62, 0.05, 0.16), trim.darkened(0.1))
			var open_l := rng.randf() < 0.3
			K.box(st, Vector3(wx - 0.36 - (0.06 if open_l else 0.0), wy, 0.08 + (0.06 if open_l else 0.0)), Vector3(0.14, 0.7, 0.03), shutters, -0.9 if open_l else 0.0)
			K.box(st, Vector3(wx + 0.36, wy, 0.08), Vector3(0.14, 0.7, 0.03), shutters)
		floor_y += 1.1

	# --- parter: lokal z markizą albo brama
	if String(b["sign"]) != "":
		var sx0 := x + 0.3
		var sw := w - 0.6
		K.box(st, Vector3(sx0 + sw * 0.5, 0.41, 0.03), Vector3(sw, 0.82, 0.06), Color("#4A3A2C"))
		K.box(st, Vector3(sx0 + 0.08 + sw * 0.3, 0.36, 0.05), Vector3(sw * 0.6, 0.52, 0.04), Color("#8FC0D6"))
		K.box(st, Vector3(sx0 + 0.08 + sw * 0.3, 0.67, 0.07), Vector3(sw * 0.6, 0.18, 0.03), (b["awning"] as Color).darkened(0.45))
		K.box(st, Vector3(sx0 + sw * 0.83, 0.37, 0.05), Vector3(sw * 0.28, 0.74, 0.04), Color("#6B4A2B"))
		var stripes := int(sw / 0.22)
		for s in stripes:
			var c := (b["awning"] as Color) if s % 2 == 0 else Color("#FFF6E5")
			var sxx := sx0 - 0.08 + (s + 0.5) * (sw + 0.16) / stripes
			K.box(st, Vector3(sxx, 0.98, 0.32), Vector3((sw + 0.16) / stripes + 0.002, 0.03, 0.66), c, 0.0, 0.45)
		# stolik i krzesła
		var tx := sx0 + sw * 0.35
		K.cylinder(st, Vector3(tx, 0, 1.0), 0.02, 0.02, 0.36, Color("#555555"), 6)
		K.cylinder(st, Vector3(tx, 0.36, 1.0), 0.18, 0.18, 0.02, Color("#EDE6DA"), 12)
		for dx in [-0.3, 0.3]:
			K.box(st, Vector3(tx + dx, 0.22, 1.0), Vector3(0.16, 0.02, 0.16), Color("#3A3433"))
			K.box(st, Vector3(tx + dx * 1.25, 0.34, 1.0), Vector3(0.02, 0.26, 0.16), Color("#3A3433"))
	else:
		K.box(st, Vector3(cx, 0.4, 0.03), Vector3(0.56, 0.8, 0.06), trim.darkened(0.05))
		K.box(st, Vector3(cx, 0.36, 0.045), Vector3(0.46, 0.72, 0.05), Color("#6B4A2B"))
	if String(b["plaque"]) != "":
		var pw := String(b["plaque"]).length() * 0.06 + 0.12
		K.box(st, Vector3(x + 0.3 + pw * 0.5, 0.56, 0.02), Vector3(pw, 0.14, 0.03), Color("#F4F1EA"))

	# --- bluszcz
	if b["ivy"]:
		var ix := x + rng.randf_range(0.1, w * 0.4)
		var vx := ix
		while vx < ix + rng.randf_range(0.6, 1.2):
			var vlen := rng.randf_range(0.6, 2.0)
			var vy := h - 0.05
			while vy > h - vlen:
				K.ellipsoid(st, Vector3(vx + sin(vy * 5.0) * 0.05, vy, 0.06), Vector3(0.07, 0.05, 0.04), Color("#4F7A3A").lightened(rng.randf_range(-0.05, 0.12)), 6, 4)
				vy -= 0.09
			vx += 0.12

	# --- balkony: płyta wystająca do przodu, wsporniki, balustrada
	for bal in b["balconies"]:
		var bl := float(bal["l"]) * S
		var br := float(bal["r"]) * S
		var by := -float(bal["y"]) * S
		var bw := br - bl + 0.16
		var bc := (bl + br) * 0.5
		K.box(st, Vector3(bc, by - 0.05, BALCONY_D * 0.5), Vector3(bw, 0.1, BALCONY_D), trim.darkened(0.08))
		for cxx in [bl + 0.1, bc, br - 0.1]:
			K.box(st, Vector3(cxx, by - 0.16, 0.18), Vector3(0.08, 0.14, 0.34), trim.darkened(0.15))
		var iron := Color("#3A3433")
		K.box(st, Vector3(bc, by + 0.36, BALCONY_D - 0.02), Vector3(bw, 0.035, 0.035), iron)
		K.box(st, Vector3(bl - 0.07, by + 0.36, BALCONY_D * 0.5), Vector3(0.035, 0.035, BALCONY_D), iron)
		K.box(st, Vector3(br + 0.07, by + 0.36, BALCONY_D * 0.5), Vector3(0.035, 0.035, BALCONY_D), iron)
		var px2 := bl - 0.06
		while px2 <= br + 0.07:
			K.box(st, Vector3(px2, by + 0.18, BALCONY_D - 0.02), Vector3(0.018, 0.36, 0.018), iron)
			px2 += 0.11
		for zz in [0.15, 0.35]:
			K.box(st, Vector3(bl - 0.07, by + 0.18, zz), Vector3(0.018, 0.36, 0.018), iron)
			K.box(st, Vector3(br + 0.07, by + 0.18, zz), Vector3(0.018, 0.36, 0.018), iron)

	# --- latarnia w przerwie między kamienicami
	if not is_nan(float(b["lamp_x"])):
		var lx := float(b["lamp_x"]) * S
		var pole := Color("#2F2B2C")
		K.cylinder(st, Vector3(lx, 0, 1.4), 0.05, 0.035, 1.8, pole, 8)
		K.box(st, Vector3(lx + 0.1, 1.8, 1.4), Vector3(0.22, 0.03, 0.03), pole)
		K.box(st, Vector3(lx + 0.2, 1.68, 1.4), Vector3(0.16, 0.2, 0.16), Color("#FFE7A0"))
		K.box(st, Vector3(lx + 0.2, 1.8, 1.4), Vector3(0.2, 0.04, 0.2), pole)
	if b["nasone"]:
		var nx := x - 0.3
		K.cylinder(st, Vector3(nx, 0, 0.6), 0.09, 0.09, 0.7, Color("#4A4E4D"), 10)
		K.ellipsoid(st, Vector3(nx, 0.7, 0.6), Vector3(0.09, 0.09, 0.09), Color("#4A4E4D"), 8, 5)
	if b["vespa"] != null:
		var vc: Color = b["vespa"]
		var vx2 := x + w - 0.75
		K.cylinder(st, Vector3(vx2 - 0.22, 0.1, 1.15), 0.1, 0.1, 0.06, Color("#222222"), 10)
		K.cylinder(st, Vector3(vx2 + 0.24, 0.1, 1.15), 0.1, 0.1, 0.06, Color("#222222"), 10)
		K.ellipsoid(st, Vector3(vx2 - 0.12, 0.24, 1.18), Vector3(0.22, 0.13, 0.13), vc)
		K.box(st, Vector3(vx2 + 0.22, 0.38, 1.18), Vector3(0.08, 0.36, 0.16), vc)
		K.ellipsoid(st, Vector3(vx2 - 0.1, 0.38, 1.18), Vector3(0.15, 0.05, 0.09), Color("#5A3B24"))
		K.box(st, Vector3(vx2 + 0.26, 0.58, 1.18), Vector3(0.04, 0.04, 0.34), Color("#333333"))
