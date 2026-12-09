extends Node2D
## Ulica: kolejne kamienice jako osobne węzły (każda rysowana raz).
## Wygląd z danych miasta (data/cities/*.json).

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const BuildingView = preload("res://scripts/view/building_view.gd")
const Baked = preload("res://scripts/view/baked.gd")
const BAKE_SCALE := 1.1
const FLOOR_H := 110.0

var city: Dictionary = {}
var buildings: Array = []
var _nodes: Array = []
var _rail_nodes: Array = []
## Barierki balkonów – osobna warstwa nad roślinami i ogrodnikiem (gra dodaje ją do świata).
var rails := Node2D.new()
var _pal: Dictionary = {}


func setup(p_city: Dictionary) -> void:
	city = p_city
	var p: Dictionary = city.get("palette", {})
	_pal = {
		"trim": DrawUtil.color_of(p.get("trim"), Color("#F4E6CC")),
		"roof": DrawUtil.color_of(p.get("roof"), Color("#B5523B")),
		"ground": DrawUtil.color_of(p.get("ground"), Color("#B89B7A")),
		"cobble": DrawUtil.color_of(p.get("cobble"), Color("#A88B6A")),
	}


func _pick(list_key: String, rng: RandomNumberGenerator, fallback: String) -> String:
	var list: Array = city.get("palette", {}).get(list_key, [])
	if list.is_empty():
		return fallback
	return String(list[rng.randi() % list.size()])


func _pick_text(key: String, rng: RandomNumberGenerator) -> String:
	var list: Array = city.get(key, [])
	if list.is_empty():
		return ""
	return String(list[rng.randi() % list.size()])


## Tworzy i dodaje kamienicę zaczynającą się w x. Zwraca jej dane.
func make_building(x: float, rng: RandomNumberGenerator) -> Dictionary:
	var props: Dictionary = city.get("props", {})
	var w := rng.randf_range(300.0, 420.0)
	# niższe kamienice częściej – nad dachami widać panoramę miasta
	var roll := rng.randf()
	var h := 250.0 if roll < 0.45 else (360.0 if roll < 0.85 else 470.0)
	var tiles := rng.randf() < 0.45
	var sign := _pick_text("shops", rng) if rng.randf() < 0.55 else ""
	var b := {
		"x": x,
		"w": w,
		"h": h,
		"facade": Color.html(_pick("facades", rng, "#E8A15C")),
		"shutters": Color.html(_pick("shutters", rng, "#3E7B5E")),
		"awning": Color.html(_pick("awnings", rng, "#D1495B")),
		"sign": sign,
		"plaque": _pick_text("streets", rng) if sign == "" and rng.randf() < float(props.get("plaque", 0.0)) * 1.6 else "",
		"tiles": tiles,
		"ivy": rng.randf() < float(props.get("ivy", 0.0)),
		"vespa": Color.html(["#9ED3C6", "#E8423F", "#F2E8D5", "#7FB3E0"][rng.randi() % 4]) if rng.randf() < float(props.get("vespa", 0.0)) else null,
		"nasone": false,
		"balconies": [],
		"floors": {},
		"seed": rng.randi(),
		"decor": String(city.get("decor", "")),
		"balcony": String(city.get("balcony", "curls")),
		"lit": float(city.get("lit", 0.2)),
		"lamp_x": NAN,
		"ground_l": x - 700.0,
		"ground_r": x + w + 130.0,
	}
	# poziomy, po których chodzi ogrodnik: ulica, balkony, płaski dach
	var floors: Dictionary = b["floors"]
	floors["street"] = {"l": x - 20.0, "r": x + w + 20.0, "y": 0.0}
	var b1 := {"l": x + 28.0, "r": x + w - 28.0, "y": -FLOOR_H}
	b["balconies"].append(b1)
	floors["b1"] = b1
	if h >= 360.0 and rng.randf() < 0.75:
		var inset := rng.randf_range(30.0, 70.0)
		var b2 := {"l": x + inset, "r": x + w - inset, "y": -FLOOR_H * 2.0}
		b["balconies"].append(b2)
		floors["b2"] = b2
	if not tiles and h <= 360.0:
		floors["roof"] = {"l": x + 14.0, "r": x + w - 14.0, "y": -h - 14.0}
	if not buildings.is_empty():
		var prev: Dictionary = buildings.back()
		var prev_end: float = prev["x"] + prev["w"]
		b["ground_l"] = prev_end - 2.0
		if rng.randf() < float(props.get("nasone", 0.0)) and x - prev_end > 70.0:
			b["nasone"] = true
		else:
			b["lamp_x"] = (prev_end + x) * 0.5
	buildings.append(b)
	var v := _spawn_view(b)
	add_child(v)
	_nodes.append(v)
	var rv := _spawn_rails(b)
	rails.add_child(rv)
	_rail_nodes.append(rv)
	return b


## Widok kamienicy – nadpisywane w wersji 3D.
func _spawn_view(b: Dictionary) -> Node:
	var v := BuildingView.new()
	v.b = b
	v.pal = _pal
	var gl := float(b["ground_l"])
	var gr := float(b["ground_r"])
	var rect := Rect2(gl, -float(b["h"]) - 170.0, gr - gl, float(b["h"]) + 170.0 + 300.0)
	var baked := Baked.new()
	baked.setup(v, rect, BAKE_SCALE)
	# głębszy grunt pod spodem (poza zapieczonym obszarem) – jeden prostokąt
	var deep := ColorRect.new()
	deep.color = (_pal["trim"] as Color).darkened(0.18)
	deep.position = Vector2(gl, 298.0)
	deep.size = Vector2(gr - gl, 400.0)
	deep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baked.add_child(deep)
	return baked


func _spawn_rails(b: Dictionary) -> Node:
	if (b["balconies"] as Array).is_empty():
		return Node2D.new()
	var v := BuildingView.new()
	v.b = b
	v.pal = _pal
	v.rails_only = true
	var top := 0.0
	for bal in b["balconies"]:
		top = minf(top, float(bal["y"]))
	var gl := float(b["x"]) - 30.0
	var rect := Rect2(gl, top - 70.0, float(b["w"]) + 60.0, -top + 80.0)
	var baked := Baked.new()
	baked.setup(v, rect, BAKE_SCALE)
	return baked


func _spawn_ladder(lx: float, top: float, bottom: float) -> Node:
	var l := Ladder.new()
	l.x = lx
	l.top = top
	l.bottom = bottom
	return l


## Drabina przy ostatnio dodanej kamienicy (rysowana raz, usuwana razem z kamienicą).
func add_ladder(lx: float, top: float, bottom: float) -> void:
	_nodes.back().add_child(_spawn_ladder(lx, top, bottom))


class Ladder extends Node2D:
	var x := 0.0
	var top := 0.0
	var bottom := 0.0

	func _draw() -> void:
		var wood := Color("#9A6A3A")
		var dark := wood.darkened(0.3)
		draw_line(Vector2(x - 11, bottom), Vector2(x - 11, top - 26), dark, 6.0)
		draw_line(Vector2(x + 11, bottom), Vector2(x + 11, top - 26), dark, 6.0)
		draw_line(Vector2(x - 11, bottom), Vector2(x - 11, top - 26), wood, 4.0)
		draw_line(Vector2(x + 11, bottom), Vector2(x + 11, top - 26), wood, 4.0)
		var y := bottom - 12.0
		while y > top - 22.0:
			draw_line(Vector2(x - 11, y), Vector2(x + 11, y), wood.lightened(0.1), 3.0)
			y -= 15.0


## Usuwa najstarszą kamienicę (poza ekranem).
func drop_first() -> void:
	buildings.pop_front()
	var n: Node = _nodes.pop_front()
	n.queue_free()
	(_rail_nodes.pop_front() as Node).queue_free()
