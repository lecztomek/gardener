extends "res://tests/test_case.gd"

const Plant = preload("res://scripts/core/plant_instance.gd")
const RunState = preload("res://scripts/core/run_state.gd")


func _time(max_time: float = 20.0) -> Dictionary:
	return {"start": 15.0, "max": max_time, "perfect_bonus": 2.0, "combo_every": 5,
		"combo_bonus": 3.0, "under_penalty": 1.0, "over_penalty": 2.0}


func _coins() -> Dictionary:
	return {"participation": 5, "per_perfect_plant": 1, "perfect_balcony": 5,
		"combo_every": 10, "combo_bonus": 10}


func _run(objective: Dictionary = {"type": "perfect_plants", "target": 100}, max_time: float = 20.0) -> RunState:
	return RunState.new(_time(max_time), _coins(), objective)


func _plant(required: int, done: int, first: bool = true, last: bool = true) -> Plant:
	var p := Plant.new({"id": "sp%d" % required, "cuts": required})
	for i in done:
		p.cut()
	p.first_on_balcony = first
	p.last_on_balcony = last
	return p


func test_plant_evaluation() -> void:
	check_eq(_plant(2, 2).evaluate(), Plant.Result.PERFECT, "dokładnie")
	check_eq(_plant(3, 1).evaluate(), Plant.Result.UNDER, "za mało")
	check_eq(_plant(1, 2).evaluate(), Plant.Result.OVER, "za dużo")
	check_eq(_plant(0, 0).evaluate(), Plant.Result.PERFECT, "kaktus nietknięty")
	check_eq(_plant(0, 1).evaluate(), Plant.Result.OVER, "kaktus przycięty")


func test_perfect_adds_time_and_clamps_to_max() -> void:
	var r := _run()
	r.confirm_plant(_plant(1, 1))
	check_near(r.time_left, 17.0, "po 1")
	r.confirm_plant(_plant(1, 1))
	check_near(r.time_left, 19.0, "po 2")
	r.confirm_plant(_plant(1, 1))
	check_near(r.time_left, 20.0, "limit")


func test_penalties() -> void:
	var r := _run()
	r.confirm_plant(_plant(3, 1))
	check_near(r.time_left, 14.0, "za mało -1")
	r.confirm_plant(_plant(1, 3))
	check_near(r.time_left, 12.0, "za dużo -2")
	check_eq(r.errors(), 2, "błędy")


func test_combo_bonus_every_five() -> void:
	var r := _run({"type": "perfect_plants", "target": 100}, 100.0)
	for i in 5:
		r.confirm_plant(_plant(2, 2))
	check_near(r.time_left, 15.0 + 10.0 + 3.0, "czas z combo")
	check_eq(r.combo, 5, "combo")


func test_error_resets_combo() -> void:
	var r := _run()
	r.confirm_plant(_plant(1, 1))
	r.confirm_plant(_plant(1, 1))
	r.confirm_plant(_plant(1, 0))
	check_eq(r.combo, 0, "reset")
	check_eq(r.best_combo, 2, "najlepsze")


func test_perfect_balcony_bonus() -> void:
	var r := _run()
	r.confirm_plant(_plant(1, 1, true, false))
	r.confirm_plant(_plant(2, 2, false, false))
	r.confirm_plant(_plant(3, 3, false, true))
	check_eq(r.perfect_balconies, 1, "idealny balkon")
	check_eq(r.coins, 3 + 5, "monety")
	r.confirm_plant(_plant(1, 1, true, false))
	r.confirm_plant(_plant(1, 2, false, true))
	check_eq(r.perfect_balconies, 1, "balkon z błędem się nie liczy")


func test_objective_completion() -> void:
	var r := _run({"type": "perfect_plants", "target": 3})
	r.confirm_plant(_plant(1, 1))
	r.confirm_plant(_plant(1, 1))
	check(not r.finished, "jeszcze trwa")
	r.confirm_plant(_plant(1, 1))
	check(r.finished and r.success, "ukończone")


func test_max_errors_fails() -> void:
	var r := _run({"type": "perfect_plants", "target": 10, "max_errors": 1})
	r.confirm_plant(_plant(2, 1))
	check(not r.finished, "1 błąd dozwolony")
	r.confirm_plant(_plant(2, 3))
	check(r.finished and not r.success, "przegrana")
	check_eq(r.fail_reason, "errors", "powód")


func test_time_runs_out() -> void:
	var r := _run()
	r.tick(16.0)
	check(r.finished and not r.success, "koniec czasu")
	check_eq(r.fail_reason, "time", "powód")
	check_eq(r.coins, 0, "brak monet bez udziału")


func test_participation_coins() -> void:
	var r := _run()
	r.confirm_plant(_plant(2, 0))
	r.tick(100.0)
	check_eq(r.coins, 5, "nagroda za udział")


func test_combo_objective() -> void:
	var r := _run({"type": "combo", "target": 3})
	r.confirm_plant(_plant(1, 1))
	r.confirm_plant(_plant(1, 0))
	r.confirm_plant(_plant(1, 1))
	r.confirm_plant(_plant(1, 1))
	check(not r.finished, "combo przerwane")
	r.confirm_plant(_plant(1, 1))
	check(r.success, "combo 3")


func test_stars() -> void:
	var cfg := {"accuracy": [0.8, 0.95]}
	var r3 := _run({"type": "perfect_plants", "target": 4})
	for i in 4:
		r3.confirm_plant(_plant(1, 1))
	check_eq(r3.compute_stars(cfg), 3, "3 gwiazdki")
	var r2 := _run({"type": "perfect_plants", "target": 5})
	r2.confirm_plant(_plant(1, 0))
	for i in 5:
		r2.confirm_plant(_plant(1, 1))
	check_eq(r2.compute_stars(cfg), 2, "2 gwiazdki")
	var r1 := _run({"type": "perfect_plants", "target": 5})
	for i in 3:
		r1.confirm_plant(_plant(1, 0))
	for i in 5:
		r1.confirm_plant(_plant(1, 1))
	check_eq(r1.compute_stars(cfg), 1, "1 gwiazdka")
	var lost := _run()
	lost.tick(100.0)
	check_eq(lost.compute_stars(cfg), 0, "przegrana")


func test_species_data_loads() -> void:
	var JsonData = preload("res://scripts/core/json_data.gd")
	var sp: Dictionary = JsonData.load_species()
	check(sp.has("lavender") and sp.has("geranium") and sp.has("rose"), "gatunki")
	check_eq(int(sp["rose"]["cuts"]), 3, "róża = 3 cięcia")
