extends Node

const GameScript = preload("res://scenes/game.gd")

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
	failed += await _smoke(false)
	failed += await _smoke(true)
	total += 2
	print("\n%d testów, %d nieudanych" % [total, failed])
	if failed == 0 and total > 0:
		print("ALL TESTS PASSED")
	get_tree().quit(0 if failed == 0 else 1)


## Smoke test: uruchamia menu (z demem) i grę, symuluje naciśnięcia. Błędy skryptów wyłapuje CI.
func _smoke(pixel: bool) -> int:
	GameScript.pixel_mode = pixel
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
	print("  %s  smoke_menu_and_game%s (idealne: %d)" % ["ok   " if ok else "FAIL ", "_pixel" if pixel else "", game.run.perfect_count])
	game.queue_free()
	await get_tree().process_frame
	return 0 if ok else 1
