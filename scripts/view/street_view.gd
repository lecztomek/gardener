extends Node2D
## Ulica: kolejne kamienice jako osobne węzły (każda rysowana raz).
## Wygląd z danych miasta (data/cities/*.json).

const DrawUtil = preload("res://scripts/view/draw_util.gd")
const BuildingView = preload("res://scripts/view/building_view.gd")
const BALCONY_Y := -110.0

var city: Dictionary = {}
var buildings: Array = []
var _nodes: Array = []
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
	var heights := [250.0, 360.0, 470.0]
	var b := {
		"x": x,
		"w": w,
		"h": heights[rng.randi() % heights.size()],
		"facade": Color.html(_pick("facades", rng, "#E8A15C")),
		"shutters": Color.html(_pick("shutters", rng, "#3E7B5E")),
		"awning": Color.html(_pick("awnings", rng, "#D1495B")),
		"sign": _pick_text("shops", rng) if rng.randf() < 0.55 else "",
		"plaque": _pick_text("streets", rng) if rng.randf() < float(props.get("plaque", 0.0)) else "",
		"tiles": rng.randf() < 0.55,
		"ivy": rng.randf() < float(props.get("ivy", 0.0)),
		"vespa": Color.html(["#9ED3C6", "#E8423F", "#F2E8D5", "#7FB3E0"][rng.randi() % 4]) if rng.randf() < float(props.get("vespa", 0.0)) else null,
		"nasone": false,
		"balcony_l": x + 28.0,
		"balcony_r": x + w - 28.0,
		"balcony_y": BALCONY_Y,
		"seed": rng.randi(),
		"lamp_x": NAN,
		"ground_l": x - 1500.0,
		"ground_r": x + w + 1500.0,
	}
	if not buildings.is_empty():
		var prev: Dictionary = buildings.back()
		var prev_end: float = prev["x"] + prev["w"]
		b["ground_l"] = prev_end - 2.0
		if rng.randf() < float(props.get("nasone", 0.0)) and x - prev_end > 70.0:
			b["nasone"] = true
		else:
			b["lamp_x"] = (prev_end + x) * 0.5
	buildings.append(b)
	var v := BuildingView.new()
	v.b = b
	v.pal = _pal
	add_child(v)
	_nodes.append(v)
	return b


## Usuwa najstarszą kamienicę (poza ekranem).
func drop_first() -> void:
	buildings.pop_front()
	var n: Node = _nodes.pop_front()
	n.queue_free()
