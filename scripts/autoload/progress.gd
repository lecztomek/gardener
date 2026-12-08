extends Node
## Postęp gracza: wybrany poziom, najlepsze gwiazdki na poziom (zapis w user://progress.cfg).

const FILE := "user://progress.cfg"

var current := 0
var stars := {}
## Wynik ostatniej rozgrywki – mapa pokazuje na jego podstawie animację odblokowania.
var last := {}


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		stars = cfg.get_value("progress", "stars", {})
		current = int(cfg.get_value("progress", "current", 0))


func best(id: String) -> int:
	return int(stars.get(id, 0))


func is_unlocked(levels: Array, i: int) -> bool:
	return i == 0 or (i < levels.size() and best(String(levels[i - 1].get("id", ""))) > 0)


func total_stars() -> int:
	var t := 0
	for k in stars:
		t += int(stars[k])
	return t


## Zapisuje wynik. Zwraca true, jeśli poziom został ukończony po raz pierwszy.
func record(id: String, n: int) -> bool:
	var first := best(id) == 0 and n > 0
	if n > best(id):
		stars[id] = n
	save()
	return first


func unlock_all(levels: Array) -> void:
	for l in levels:
		var id := String(l.get("id", ""))
		if best(id) == 0:
			stars[id] = 1
	save()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "stars", stars)
	cfg.set_value("progress", "current", current)
	cfg.save(FILE)
