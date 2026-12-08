extends RefCounted
## Bazowa klasa testów. Metody zaczynające się od test_ są uruchamiane przez tests/test_main.gd.

var failures: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func check_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: oczekiwano %s, jest %s" % [msg, str(expected), str(actual)])


func check_near(actual: float, expected: float, msg: String = "", eps: float = 0.001) -> void:
	if absf(actual - expected) > eps:
		failures.append("%s: oczekiwano %.3f, jest %.3f" % [msg, expected, actual])
