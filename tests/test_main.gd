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
	print("\n%d testów, %d nieudanych" % [total, failed])
	if failed == 0 and total > 0:
		print("ALL TESTS PASSED")
	get_tree().quit(0 if failed == 0 else 1)
