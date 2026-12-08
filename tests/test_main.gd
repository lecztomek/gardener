extends Node

## Uruchamia wszystkie testy. W CI: godot --headless res://tests/test_main.tscn

const SUITES := [
	"res://tests/test_run_state.gd",
]


func _ready() -> void:
	var total := 0
	var failed := 0
	for path in SUITES:
		print("== ", path)
		var script: GDScript = load(path)
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var suite = script.new()
			total += 1
			suite.call(name)
			if suite.failures.is_empty():
				print("  ok    ", name)
			else:
				failed += 1
				print("  FAIL  ", name)
				for f in suite.failures:
					print("        - ", f)
	failed += await _smoke()
	total += 1
	print("\n%d testów, %d nieudanych" % [total, failed])
	if failed == 0 and total > 0:
		print("ALL TESTS PASSED")
	get_tree().quit(0 if failed == 0 else 1)


## Smoke test: uruchamia menu (z demem) i grę, symuluje naciśnięcia. Błędy skryptów wyłapuje CI.
func _smoke() -> int:
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	for i in 90:
		await get_tree().process_frame
	menu.queue_free()
	await get_tree().process_frame
	var game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._press("any")
	for round in 6:
		var p = game.plants[game.idx]
		for c in p.required_cuts():
			game._press("cut")
		game._press("next")
		for i in 60:
			await get_tree().process_frame
	var ok: bool = game.run.perfect_count >= 1
	print("  %s  smoke_menu_and_game (idealne: %d)" % ["ok   " if ok else "FAIL ", game.run.perfect_count])
	game.queue_free()
	await get_tree().process_frame
	# mapa + finał: każdy poziom się wczytuje, a wygrana/przegrana odgrywa scenkę bez błędów
	var map: Node = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	for i in 30:
		await get_tree().process_frame
	map.queue_free()
	await get_tree().process_frame
	for lv in 7:
		Progress.current = lv
		var g = load("res://scenes/game.tscn").instantiate()
		add_child(g)
		await get_tree().process_frame
		g._press("any")
		if lv < 2:
			# wymuszona wygrana / przegrana – sprawdza scenki końca
			g.run.finished = true
			g.run.success = lv == 0
			g.run.fail_reason = "time"
		for i in 40:
			await get_tree().process_frame
		var lv_ok: bool = g.plants.size() > 0 and String(g.level.get("name", "")) != ""
		if not lv_ok:
			ok = false
		print("  %s  level_%d %s" % ["ok   " if lv_ok else "FAIL ", lv + 1, g.level.get("name", "")])
		g.queue_free()
		await get_tree().process_frame
	Progress.stars = {}
	Progress.current = 0
	return 0 if ok else 1
