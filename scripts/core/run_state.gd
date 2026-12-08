extends RefCounted
## Stan jednej rozgrywki: czas, combo, statystyki, monety, cel zlecenia.
## Czysta logika bez grafiki – testowana w tests/.

const Plant = preload("res://scripts/core/plant_instance.gd")

var time_cfg: Dictionary
var coin_cfg: Dictionary
## {"type": "perfect_plants"|"perfect_balconies"|"combo"|"endless", "target": int, "max_errors": int (opcjonalnie)}
var objective: Dictionary

var time_left := 0.0
var time_max := 0.0
var elapsed := 0.0
var combo := 0
var best_combo := 0
var perfect_count := 0
var under_count := 0
var over_count := 0
var confirmed_count := 0
var perfect_balconies := 0
var coins := 0
var species_seen := {}

var finished := false
var success := false
var fail_reason := ""  # "time" | "errors"

var _balcony_clean := true


func _init(p_time: Dictionary, p_coins: Dictionary, p_objective: Dictionary) -> void:
	time_cfg = p_time
	coin_cfg = p_coins
	objective = p_objective
	var start := float(time_cfg.get("start", 15.0))
	time_max = maxf(float(time_cfg.get("max", 20.0)), start)
	time_left = start


func errors() -> int:
	return under_count + over_count


func accuracy() -> float:
	if confirmed_count == 0:
		return 0.0
	return float(perfect_count) / float(confirmed_count)


func objective_type() -> String:
	return String(objective.get("type", "endless"))


func objective_target() -> int:
	return int(objective.get("target", 0))


func max_errors() -> int:
	return int(objective.get("max_errors", -1))


func objective_value() -> int:
	match objective_type():
		"perfect_balconies":
			return perfect_balconies
		"combo":
			return best_combo
		_:
			return perfect_count


func is_objective_complete() -> bool:
	return objective_type() != "endless" and objective_value() >= objective_target()


func tick(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		_finish(false, "time")


## Zatwierdza roślinę (przycisk DALEJ). Zwraca zdarzenia do pokazania graczowi.
func confirm_plant(plant: Plant) -> Dictionary:
	var ev := {
		"result": Plant.Result.PERFECT,
		"time_delta": 0.0,
		"coins": 0,
		"combo_bonus": false,
		"balcony_perfect": false,
	}
	if finished:
		return ev
	if plant.first_on_balcony:
		_balcony_clean = true
	species_seen[String(plant.species.get("id", ""))] = true
	confirmed_count += 1

	var result := plant.evaluate()
	ev["result"] = result
	var dt := 0.0
	var earned := 0
	if result == Plant.Result.PERFECT:
		perfect_count += 1
		combo += 1
		best_combo = maxi(best_combo, combo)
		dt += float(time_cfg.get("perfect_bonus", 2.0))
		earned += int(coin_cfg.get("per_perfect_plant", 1))
		var every := int(time_cfg.get("combo_every", 5))
		if every > 0 and combo % every == 0:
			dt += float(time_cfg.get("combo_bonus", 3.0))
			ev["combo_bonus"] = true
		var coin_every := int(coin_cfg.get("combo_every", 10))
		if coin_every > 0 and combo % coin_every == 0:
			earned += int(coin_cfg.get("combo_bonus", 10))
	else:
		combo = 0
		_balcony_clean = false
		if result == Plant.Result.UNDER:
			under_count += 1
			dt -= float(time_cfg.get("under_penalty", 1.0))
		else:
			over_count += 1
			dt -= float(time_cfg.get("over_penalty", 2.0))

	if plant.last_on_balcony and _balcony_clean:
		perfect_balconies += 1
		ev["balcony_perfect"] = true
		earned += int(coin_cfg.get("perfect_balcony", 5))

	time_left = clampf(time_left + dt, 0.0, time_max)
	coins += earned
	ev["time_delta"] = dt
	ev["coins"] = earned
	_check_end()
	return ev


func _check_end() -> void:
	var me := max_errors()
	if me >= 0 and errors() > me:
		_finish(false, "errors")
	elif is_objective_complete():
		_finish(true, "")
	elif time_left <= 0.0:
		_finish(false, "time")


func _finish(p_success: bool, reason: String) -> void:
	if finished:
		return
	finished = true
	success = p_success
	fail_reason = reason
	if confirmed_count > 0:
		coins += int(coin_cfg.get("participation", 5))


## 0 gwiazdek przy porażce, 1 za ukończenie, +1 za każdy próg poprawności.
func compute_stars(star_cfg: Dictionary) -> int:
	if not success:
		return 0
	var thresholds: Array = star_cfg.get("accuracy", [0.8, 0.95])
	var stars := 1
	for t in thresholds:
		if accuracy() >= float(t):
			stars += 1
	return mini(stars, 3)
