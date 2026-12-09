extends Node2D
## Rozgrywka: jeden poziom balkonów, dwa przyciski, czas, combo, cel.
## demo = true – ogrodnik gra sam (tło menu), bez HUD i zegara.

const JsonData = preload("res://scripts/core/json_data.gd")
const Plant = preload("res://scripts/core/plant_instance.gd")
const RunState = preload("res://scripts/core/run_state.gd")
const PlantView = preload("res://scripts/view/plant_view.gd")
const GardenerView = preload("res://scripts/view/gardener_view.gd")
const StreetView = preload("res://scripts/view/street_view.gd")
const Backdrop = preload("res://scripts/view/backdrop.gd")
const Ambient = preload("res://scripts/view/ambient.gd")
const Atmosphere = preload("res://scripts/view/atmosphere.gd")
const DrawUtil = preload("res://scripts/view/draw_util.gd")
const StreetLife = preload("res://scripts/view/street_life.gd")
const Finale = preload("res://scripts/view/finale.gd")

const MENU_SCENE := "res://scenes/menu.tscn"
const MAP_SCENE := "res://scenes/map.tscn"
const LEVEL_RANK := {"street": 0, "b1": 1, "b2": 2, "roof": 3}
const PLANTS_PER_FLOOR := {"street": Vector2i(1, 2), "b1": Vector2i(1, 3), "b2": Vector2i(1, 2), "roof": Vector2i(1, 3)}
const LOOKAHEAD := 8
const MAX_QUEUE := 8
const STAND_OFFSET := Vector2(-62, 0)
const CAM_OFFSET := Vector2(190, -120)
const CAM_ZOOM := 1.22

enum State { READY, AT_PLANT, CUTTING, MOVING, FINISHED }

## Wydajność: świat rysowany w stałej rozdzielczości (zamiast pełnej rozdzielczości ekranu telefonu)
## i powiększany z wygładzaniem. HUD zostaje ostry.
const WORLD_RES := Vector2i(1024, 576)

@export var demo := false

var balance: Dictionary
var species: Dictionary
var city: Dictionary
var level: Dictionary
var level_species: Array = []
var run: RunState
var state := State.READY
var plants: Array = []
var views: Array = []
var stands: Array = []
var building_of: Array = []
var floor_of: Array = []
var ladder_of: Array = []
var idx := 0
var action_queue: Array = []
var cut_time := 0.25
var rng := RandomNumberGenerator.new()

var street: StreetView
var plant_layer: Node2D
var hang_layer: Node2D  # skrzynki zawieszone na barierkach – przed barierką
var gardener: GardenerView
var ambient: Ambient
var fx: Node2D
var camera: Camera2D
var _world: Node

var _cut_timer := 0.0
var _tween: Tween
var _next_x := 0.0
var _can_restart := false
var _popup_stack := 0
var _shake := 0.0
var _demo_wait := 0.0
var level_index := 0
var atmosphere: Atmosphere
var _cam_extra := Vector2.ZERO
var _go_map := false

var _hud_root: Control
var _time_bar: ProgressBar
var _time_label: Label
var _time_fill: StyleBoxFlat
var _goal_label: Label
var _coins_label: Label
var _combo_label: Label
var _cut_hint: Control
var _next_hint: Control
var _menu_btn: Button
var _music_btn: Button
var _fps_label: Label
var _overlay: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _overlay_stars: Control
var _stars_shown := 0


func _ready() -> void:
	balance = JsonData.load_dict("res://data/balance.json")
	species = JsonData.load_species()
	city = JsonData.load_dict("res://data/cities/rome.json")
	cut_time = float(balance.get("cut_time", 0.25))
	var levels: Array = city.get("levels", [])
	level_index = 0 if demo else clampi(Progress.current, 0, maxi(0, levels.size() - 1))
	level = levels[level_index] if not levels.is_empty() else {}
	level_species = level.get("species", ["lavender", "geranium", "rose"])
	# wygląd dzielnicy: kolory kamienic, szyldy, ulice, niebo, zabytki w tle
	var look: Dictionary = level.get("look", {})
	for k in look:
		if k == "palette":
			(city["palette"] as Dictionary).merge(look["palette"], true)
		else:
			city[k] = look[k]
	if level.has("monuments"):
		city["monuments"] = level["monuments"]
	city["district"] = level.get("name", city.get("district", ""))
	# Zlecenia mają stały układ miasta (do opanowania na pamięć); demo w menu jest losowe.
	if demo or not level.has("seed"):
		rng.randomize()
	else:
		rng.seed = int(level["seed"])
	var tcfg: Dictionary = (balance.get("time", {}) as Dictionary).duplicate()
	tcfg.merge(level.get("time", {}), true)
	run = RunState.new(tcfg, balance.get("coins", {}), level.get("objective", {"type": "perfect_plants", "target": 20}))

	camera = Camera2D.new()
	camera.zoom = Vector2(CAM_ZOOM, CAM_ZOOM)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	_world = _make_world_viewport()
	var backdrop := Backdrop.new()
	backdrop.camera = camera
	backdrop.city = city
	_world.add_child(backdrop)
	street = StreetView.new()
	street.setup(city)
	_world.add_child(street)
	var life := StreetLife.new()
	life.camera = camera
	life.kinds = city.get("people", [])
	life.rain = String(city.get("weather", "")) == "rain"
	var traffic := Node2D.new()
	life.front = traffic
	var crowd := Node2D.new()
	life.crowd = crowd
	_world.add_child(life)
	plant_layer = Node2D.new()
	_world.add_child(plant_layer)
	gardener = GardenerView.new()
	_world.add_child(gardener)
	_world.add_child(street.rails)
	hang_layer = Node2D.new()
	_world.add_child(hang_layer)
	_world.add_child(traffic)
	_world.add_child(crowd)
	ambient = Ambient.new()
	ambient.camera = camera
	_world.add_child(ambient)
	fx = Node2D.new()
	_world.add_child(fx)
	atmosphere = Atmosphere.new()
	atmosphere.camera = camera
	if level.has("tint"):
		atmosphere.tint_color = Color(String(level["tint"]))
	atmosphere.weather = String(city.get("weather", "clear"))
	_world.add_child(atmosphere)
	_world.add_child(camera)
	camera.make_current()

	_ensure_lookahead()
	gardener.position = stands[0]
	camera.position = gardener.position + CAM_OFFSET
	camera.reset_smoothing()

	Audio.music(city.get("id", "rome"))
	if demo:
		state = State.AT_PLANT
		return
	_build_hud()
	_update_hud()
	var how := "Dotknij LEWEJ strony ekranu – przytnij\nDotknij PRAWEJ strony – dalej" if _is_touch() else "Strzałka w LEWO – przytnij\nStrzałka w PRAWO – dalej"
	_show_overlay("%d. %s" % [level_index + 1, city.get("district", "")], _intro_text(how), -1)


func _make_world_viewport() -> SubViewport:
	var sv := SubViewport.new()
	sv.size = WORLD_RES
	sv.size_2d_override = Vector2i(1280, 720)
	sv.size_2d_override_stretch = true
	add_child(sv)
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	var view := TextureRect.new()
	view.texture = sv.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(view)
	return sv


func _is_touch() -> bool:
	return DisplayServer.is_touchscreen_available()


# ---------------------------------------------------------------- świat

func _ensure_lookahead() -> void:
	while plants.size() - idx < LOOKAHEAD:
		_add_building()


func _add_building() -> void:
	var b := street.make_building(_next_x, rng)
	var bi := street.buildings.size() - 1
	var floors: Dictionary = b["floors"]
	# które poziomy kamienicy odwiedzamy: ulica (przed lokalem), balkony, dach
	var chosen: Array = []
	for key in ["street", "b1", "b2", "roof"]:
		if not floors.has(key):
			continue
		if key == "street" and String(b["sign"]) == "":
			continue
		var chance := 0.75 if key == "b1" else 0.5
		if rng.randf() < chance:
			chosen.append(key)
	if chosen.is_empty():
		chosen.append("b1")
	# kolejność: zaczynamy od poziomu najbliższego temu, na którym jest ogrodnik
	var asc := floor_of.is_empty() or int(LEVEL_RANK[floor_of.back()]) < 2
	chosen.sort_custom(func(a, c): return LEVEL_RANK[a] < LEVEL_RANK[c] if asc else LEVEL_RANK[a] > LEVEL_RANK[c])

	var prev_key := ""
	for key in chosen:
		var f: Dictionary = floors[key]
		var lim: Vector2i = PLANTS_PER_FLOOR[key]
		var n := rng.randi_range(lim.x, lim.y)
		var lo := float(f["l"]) + 70.0
		var hi := float(f["r"])
		if key == "street":
			lo = float(b["x"]) + 60.0
			hi = float(b["x"]) + float(b["w"]) * 0.75
		# rośliny co najmniej ~95 px od siebie, żeby ogrodnik stał z boku, a nie na poprzedniej
		n = clampi(n, 1, maxi(1, int((hi - lo) / 95.0)))
		for i in n:
			var sp: Dictionary = species[level_species[rng.randi() % level_species.size()]]
			var p := Plant.new(sp)
			p.first_on_balcony = i == 0
			p.last_on_balcony = i == n - 1
			var t := (float(i) + 0.5) / float(n)
			var pos := Vector2(lerpf(lo, hi, t), float(f["y"]))
			var stand := pos + STAND_OFFSET
			var lx := NAN
			if i == 0 and prev_key != "" and LEVEL_RANK[key] > LEVEL_RANK[prev_key]:
				# wejście po drabinie z niższego poziomu tej samej kamienicy
				var below: Dictionary = floors[prev_key]
				var ol := maxf(float(below["l"]), float(f["l"]))
				var orr := minf(float(below["r"]), float(f["r"]))
				lx = clampf(stand.x - 40.0, ol + 14.0, orr - 14.0)
				street.add_ladder(lx, float(f["y"]), float(below["y"]))
			plants.append(p)
			stands.append(stand)
			building_of.append(bi)
			floor_of.append(key)
			ladder_of.append(lx)
			var v := PlantView.new()
			v.pot_style = String(city.get("pots", "terracotta"))
			v.setup(sp, plants.size() * 7 + rng.randi() % 50)
			v.position = pos
			if key in ["b1", "b2"] and rng.randf() < float(city.get("hanging", 0.0)):
				# wisi na zewnątrz barierki: górna krawędź skrzynki na poręczy
				v.hanging = true
				v.position = pos + Vector2(0, -8)
				hang_layer.add_child(v)
			else:
				plant_layer.add_child(v)
			views.append(v)
		prev_key = key
	_next_x += float(b["w"]) + rng.randf_range(60.0, 110.0)


# ---------------------------------------------------------------- wejście

func _input(event: InputEvent) -> void:
	if demo:
		return
	var pos := Vector2.ZERO
	var hit := false
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
		hit = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != -1:
		# device -1 = mysz emulowana z dotyku (dotyk obsłużony wyżej)
		pos = event.position
		hit = true
	if not hit:
		return
	if _menu_btn.get_global_rect().has_point(pos) or _music_btn.get_global_rect().has_point(pos):
		return  # obsłuży sam przycisk
	if state == State.READY or state == State.FINISHED:
		_press("any")
	elif pos.x < get_viewport_rect().size.x * 0.5:
		_press("cut")
	else:
		_press("next")


func _unhandled_input(event: InputEvent) -> void:
	if demo:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_DOWN, KEY_SPACE, KEY_J, KEY_A:
				_press("cut")
			KEY_RIGHT, KEY_UP, KEY_ENTER, KEY_KP_ENTER, KEY_K, KEY_D:
				_press("next")
			KEY_ESCAPE:
				_go_menu()
			KEY_F8, KEY_F7:
				# testowe: natychmiastowa wygrana (F8) / przegrana (F7)
				if state != State.FINISHED and state != State.READY:
					run.perfect_count = run.objective_target() if event.keycode == KEY_F8 else run.perfect_count
					run.confirmed_count = maxi(run.confirmed_count, run.perfect_count)
					run._finish(event.keycode == KEY_F8, "time")


func _press(action: String) -> void:
	if state == State.FINISHED:
		if _can_restart:
			if _go_map:
				get_tree().change_scene_to_file(MAP_SCENE)
			else:
				get_tree().reload_current_scene()
		return
	if state == State.READY:
		_overlay.visible = false
		state = State.AT_PLANT
		return
	if action == "any":
		return
	_pulse(_cut_hint if action == "cut" else _next_hint)
	if action_queue.size() < MAX_QUEUE:
		action_queue.append(action)


func _go_menu() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)


func _intro_text(how: String) -> String:
	var t := "Idealnie przytnij %d roślin" % run.objective_target()
	if run.max_errors() >= 0:
		t += " · najwyżej %d błędy" % run.max_errors() if run.max_errors() < 5 else " · najwyżej %d błędów" % run.max_errors()
	t += ".\n"
	var fresh: Array = level.get("new", [])
	var lines := []
	for id in (level_species if level_index == 0 else fresh):
		var sp: Dictionary = species.get(id, {})
		var c := int(sp.get("cuts", 0))
		var word := "cięć" if c == 0 or c >= 5 else ("cięcie" if c == 1 else "cięcia")
		lines.append("%s – %d %s" % [sp.get("name", id), c, word])
	if not lines.is_empty():
		t += ("Rośliny: " if level_index == 0 else "Nowość! ") + ",  ".join(lines) + "\n"
	return t + "\n%s\n\nNaciśnij dowolny klawisz, aby zacząć" % how


# ---------------------------------------------------------------- pętla gry

func _process(delta: float) -> void:
	if demo:
		_demo_brain(delta)
	if state != State.READY and state != State.FINISHED:
		if not demo:
			run.tick(delta)
		if run.finished:
			_finish()
		else:
			if state == State.CUTTING:
				_cut_timer -= delta
				if _cut_timer <= 0.0:
					state = State.AT_PLANT
			while state == State.AT_PLANT and not action_queue.is_empty():
				var a: String = action_queue.pop_front()
				if a == "cut":
					_do_cut()
				else:
					_do_next()
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	var shake_off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 7.0 * _shake
	camera.position = gardener.position + CAM_OFFSET + _cam_extra
	camera.offset = shake_off
	if not demo and state != State.FINISHED:
		_update_hud()


func _puff(at: Vector2, n: int) -> void:
	ambient.puff(at, n)


func _sfx(id: String, jitter: float = 0.06, db: float = 0.0) -> void:
	if not demo:
		Audio.play(id, jitter, db)


## Tryb demo: ogrodnik sam przycina rośliny, czasem z drobną pomyłką.
func _demo_brain(delta: float) -> void:
	if state != State.AT_PLANT or not action_queue.is_empty():
		return
	_demo_wait -= delta
	if _demo_wait > 0.0:
		return
	var p: Plant = plants[idx]
	if p.cuts < p.required_cuts():
		action_queue.append("cut")
		_demo_wait = 0.05
	else:
		action_queue.append("next")
		_demo_wait = 0.35


func _do_cut() -> void:
	var p: Plant = plants[idx]
	var v: PlantView = views[idx]
	p.cut()
	v.on_cut()
	gardener.play_cut(cut_time)
	_sfx("snip", 0.1)
	if p.cuts == p.required_cuts():
		v.set_bloomed()
		_sfx("bloom", 0.0, -3.0)
	elif p.cuts == p.required_cuts() + 1:
		v.set_damaged()
		_sfx("damage")
		gardener.flinch()
		_shake = 0.8
	state = State.CUTTING
	_cut_timer = cut_time


func _do_next() -> void:
	var p: Plant = plants[idx]
	var ev := run.confirm_plant(p) if not demo else {"result": p.evaluate(), "time_delta": 0.0, "combo_bonus": false, "balcony_perfect": false}
	var ok := int(ev["result"]) == Plant.Result.PERFECT
	views[idx].on_confirmed(ok)
	if not demo:
		_feedback(ev, p, views[idx].position)
		if ok:
			_sfx("combo" if ev["combo_bonus"] else "perfect", 0.0)
		else:
			_sfx("error", 0.0)
		if not ok:
			gardener.flinch()
			_shake = maxf(_shake, 0.5)
	if run.finished:
		_finish()
		return
	idx += 1
	_ensure_lookahead()
	_prune()
	_move_to(idx)


func _prune() -> void:
	var min_x := gardener.position.x - 1500.0
	while street.buildings.size() > 2 and float(street.buildings[0]["x"]) + float(street.buildings[0]["w"]) < min_x:
		street.drop_first()
		for i in building_of.size():
			building_of[i] = int(building_of[i]) - 1
	for i in range(maxi(0, idx - 20), idx):
		var v = views[i]
		if v != null and v.position.x < min_x:
			v.queue_free()
			views[i] = null


func _move_to(i: int) -> void:
	state = State.MOVING
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var from := gardener.position
	var target: Vector2 = stands[i]
	var key_a: String = floor_of[i - 1]
	var key_b: String = floor_of[i]
	if building_of[i] == building_of[i - 1]:
		if key_a == key_b:
			_walk(from, target)
		elif target.y < from.y:
			var lx: float = ladder_of[i]
			var foot := Vector2(lx, from.y)
			var top := Vector2(lx, target.y)
			_walk(from, foot)
			_tween.tween_callback(gardener.set_anim.bind("climb"))
			_tween.tween_callback(_sfx.bind("climb", 0.05, -4.0))
			_tween.tween_property(gardener, "position", top, absf(top.y - foot.y) / 300.0)
			_walk(top, target)
		else:
			_jump(from, target, 40.0)
	else:
		var fa: Dictionary = street.buildings[building_of[i - 1]]["floors"][key_a]
		var fb: Dictionary = street.buildings[building_of[i]]["floors"][key_b]
		if key_a == "street" and key_b == "street":
			_walk(from, target)
		else:
			var edge_a := Vector2(float(fa["r"]) - 4.0, from.y)
			if key_a == "street":
				edge_a = Vector2(float(fb["l"]) - 30.0, 0.0)
			var edge_b := Vector2(float(fb["l"]) + 4.0, target.y)
			if key_b == "street":
				edge_b = Vector2(edge_a.x + 70.0, 0.0)
			edge_b.x = minf(edge_b.x, target.x)
			edge_a.x = minf(edge_a.x, edge_b.x - 20.0)
			edge_a.x = maxf(edge_a.x, from.x)
			gardener.set_anim("run")
			_puff(from, 3)
			_walk(from, edge_a)
			_jump(edge_a, edge_b, 70.0)
			_walk(edge_b, target)
	_tween.tween_callback(_arrived)


func _walk(a: Vector2, b: Vector2) -> void:
	var d := a.distance_to(b)
	if d < 1.0:
		return
	var running := d > 160.0
	_tween.tween_callback(gardener.set_anim.bind("run" if running else "walk"))
	_tween.tween_property(gardener, "position", b, maxf(d / (620.0 if running else 380.0), 0.06))


func _jump(a: Vector2, b: Vector2, height: float) -> void:
	var dy := absf(b.y - a.y)
	_tween.tween_callback(gardener.set_anim.bind("hop"))
	_tween.tween_callback(_sfx.bind("jump", 0.08, -5.0))
	_tween.tween_method(_hop_step.bind(a, b, height + dy * 0.35), 0.0, 1.0, 0.36 + dy / 700.0)
	_tween.tween_callback(_landed.bind(b))


func _hop_step(t: float, a: Vector2, b: Vector2, height: float) -> void:
	var p := a.lerp(b, t)
	p.y -= 4.0 * height * t * (1.0 - t)
	gardener.position = p


func _landed(at: Vector2) -> void:
	gardener.land()
	gardener.set_anim("idle")
	_puff(at, 6)
	_sfx("land", 0.1, -6.0)


func _arrived() -> void:
	if state != State.MOVING:
		return
	gardener.set_anim("idle")
	state = State.AT_PLANT


func _finish() -> void:
	if state == State.FINISHED:
		return
	state = State.FINISHED
	if _tween:
		_tween.kill()
	action_queue.clear()
	gardener.set_anim("happy" if run.success else "sad")
	_sfx("win" if run.success else "lose", 0.0)
	var stars := run.compute_stars(balance.get("stars", {}))
	var levels: Array = city.get("levels", [])
	var title := "Zlecenie wykonane!"
	var again := ""
	if run.success:
		var first := Progress.record(String(level.get("id", "")), stars)
		var has_next := level_index + 1 < levels.size()
		Progress.last = {"level": level_index, "unlocked": first and has_next}
		_go_map = true
		if first and has_next:
			title = "Odblokowano: %s!" % levels[level_index + 1].get("name", "")
		elif not has_next:
			title = "Rzym podbity!"
		again = "Dotknij ekranu – mapa" if _is_touch() else "Dowolny klawisz – mapa"
	else:
		title = "Za dużo błędów!" if run.fail_reason == "errors" else "Koniec czasu!"
		again = "Dotknij – jeszcze raz   ·   Mapa – przycisk u góry" if _is_touch() else "Dowolny klawisz – jeszcze raz     Esc – mapa"
	var body := "Idealne rośliny: %d / %d\nBłędy: %d     Celność: %d%%\nNajlepsze combo: %d     Monety: %d\n\n%s" % [
		run.perfect_count, run.objective_target(), run.errors(), roundi(run.accuracy() * 100.0),
		run.best_combo, run.coins, again]
	if run.success:
		await _celebrate()
	else:
		await _scold()
	_show_overlay(title, body, 0 if run.success else -1)
	for i in stars:
		await get_tree().create_timer(0.35).timeout
		_stars_shown = i + 1
		_overlay_stars.queue_redraw()
		_sfx("perfect", 0.0)
	await get_tree().create_timer(0.5).timeout
	_can_restart = true


## Wygrana: sąsiedzi machają z okien, sypią się płatki, kamera odjeżdża, monety lecą do licznika.
func _celebrate() -> void:
	var sc := camera.get_screen_center_position()
	var p := Finale.petals(sc + Vector2(0, -460), 1500.0)
	fx.add_child(p)
	p.emitting = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_cam_extra", Vector2(0, -90), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(camera, "zoom", Vector2(0.98, 0.98), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var sunset := atmosphere.tint.color.lerp(Color(1.0, 0.86, 0.78), 0.5)
	tw.tween_property(atmosphere.tint, "color", sunset, 2.4)
	var spots := _window_spots(3)
	var nrng := RandomNumberGenerator.new()
	nrng.randomize()
	for i in spots.size():
		var n := _spawn_window_person(spots[i], nrng, false)
		var nt := n.pop(0.25 + i * 0.35, "")
		nt.parallel().tween_callback(_sfx.bind("bloom", 0.1))
	_coins_fly()
	await get_tree().create_timer(2.6).timeout
	p.emitting = false


## Przegrana: wkurzony sąsiad wychyla się z okna i krzyczy, a doniczka spada na bruk.
func _scold() -> void:
	var spots := _window_spots(1)
	if not spots.is_empty():
		var nrng := RandomNumberGenerator.new()
		nrng.randomize()
		var n := _spawn_window_person(spots[0], nrng, true)
		var nt := n.pop(0.1, "Mamma mia!")
		nt.tween_callback(_sfx.bind("error", 0.0))
	# doniczka z balkonu leci w dół
	if idx < views.size() and String(floor_of[idx]) != "street":
		var v: Node2D = views[idx]
		var ft := v.create_tween()
		ft.tween_interval(0.5)
		ft.tween_callback(_sfx.bind("jump", 0.0))
		ft.tween_property(v, "position:y", 6.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ft.parallel().tween_property(v, "rotation", 1.4, 0.55)
		ft.tween_callback(func():
			_puff(v.position, 12)
			_sfx("damage", 0.0)
			_shake = 0.6
			v.visible = false)
	await get_tree().create_timer(2.6).timeout


## Okna kamienic w kadrze – sąsiedzi wychylają się z nich. Najpierw okna bez balustrady przed nimi.
func _window_spots(n: int) -> Array:
	var c := gardener.position + CAM_OFFSET + _cam_extra
	var cand: Array = []
	for b in street.buildings:
		var x: float = b["x"]
		var w: float = b["w"]
		var h: float = b["h"]
		var cols := maxi(1, int((w - 40.0) / 90.0))
		var step := w / float(cols)
		var fy := -110.0
		while -fy < h - 40.0:
			var rail := false
			for bal in b["balconies"]:
				if absf(float(bal["y"]) - fy) < 1.0:
					rail = true
			for i in cols:
				var p := Vector2(x + step * (i + 0.5), fy - 16.0)
				if absf(p.x - c.x) < 470.0 and p.y > c.y - 230.0 and p.y < c.y + 230.0 and p.distance_to(gardener.position) > 70.0:
					cand.append({"p": p, "rail": rail, "facade": b["facade"], "score": absf(p.x - c.x) + (400.0 if rail else 0.0)})
			fy -= 110.0
	cand.sort_custom(func(a, b2): return float(a["score"]) < float(b2["score"]))
	var out: Array = []
	for cd in cand:
		if out.size() >= n:
			break
		var ok := true
		for o in out:
			if (o["p"] as Vector2).distance_to(cd["p"]) < 160.0:
				ok = false
		if ok:
			out.append(cd)
	return out


func _spawn_window_person(spot: Dictionary, nrng: RandomNumberGenerator, angry: bool) -> Finale.WindowPerson:
	var n := Finale.WindowPerson.new()
	n.facade = spot["facade"]
	n.trim = DrawUtil.color_of((city.get("palette", {}) as Dictionary).get("trim"), Color("#F3E3C6"))
	n.railing = spot["rail"]
	n.setup(nrng, angry)
	n.position = spot["p"]
	plant_layer.add_child(n)
	return n


func _coins_fly() -> void:
	var total := run.coins
	var start := _world_to_hud(gardener.position + Vector2(0, -60))
	var target := _coins_label.get_global_rect().get_center() + Vector2(60, 0)
	var shown := [0]
	var n := 10
	for i in n:
		var c := Control.new()
		c.size = Vector2(22, 22)
		c.position = start - Vector2(11, 11)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func():
			c.draw_circle(Vector2(11, 11), 11.0, Color("#8A5A00"))
			c.draw_circle(Vector2(11, 11), 9.0, Color("#FFD34A"))
			c.draw_circle(Vector2(8, 8), 3.0, Color("#FFF1A8")))
		c.visible = false
		_hud_root.add_child(c)
		var mid := start.lerp(target, 0.5) + Vector2(randf_range(-120, 120), randf_range(-160, -60))
		var tw := c.create_tween()
		tw.tween_interval(0.6 + i * 0.09)
		tw.tween_callback(func(): c.visible = true)
		tw.tween_method(_coin_path.bind(c, start, mid, target), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			shown[0] = roundi(float(total) * float(i + 1) / float(n))
			_coins_label.text = "Monety: %d" % shown[0]
			_sfx("click", 0.15)
			c.queue_free())
	_coins_label.text = "Monety: 0"


func _coin_path(t: float, c: Control, a: Vector2, m: Vector2, b: Vector2) -> void:
	c.position = a.lerp(m, t).lerp(m.lerp(b, t), t) - Vector2(11, 11)


func _world_to_hud(p: Vector2) -> Vector2:
	var sc := camera.get_screen_center_position()
	var v := (p - sc) * camera.zoom + Vector2(640, 360)
	return v * (get_viewport_rect().size / Vector2(1280, 720))


# ---------------------------------------------------------------- efekty

func _feedback(ev: Dictionary, p: Plant, pos: Vector2) -> void:
	_popup_stack = 0
	var dt := float(ev["time_delta"])
	var result := int(ev["result"])
	if result == Plant.Result.PERFECT:
		_popup(pos, "Idealnie!  +%.0f s" % dt, Color("#7CF29B"))
		if ev["combo_bonus"]:
			_popup(pos, "COMBO x%d!" % run.combo, Color("#FFC93C"))
	elif result == Plant.Result.UNDER:
		_popup(pos, "%s: za mało  -%.0f s" % [p.species.get("name", ""), absf(dt)], Color("#FF7A6B"))
	else:
		_popup(pos, "%s: za dużo  -%.0f s" % [p.species.get("name", ""), absf(dt)], Color("#FF7A6B"))
	if ev["balcony_perfect"]:
		_popup(pos, "Idealny balkon!", Color("#9FD8FF"))


func _popup(pos: Vector2, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.05, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_constant_override("outline_size", 8)
	var vw := get_viewport_rect().size.x
	l.size = Vector2(600, 44)
	l.pivot_offset = Vector2(300, 22)
	l.position = Vector2(vw * 0.5 - 300.0, 120.0 + 42.0 * _popup_stack)
	l.scale = Vector2(0.5, 0.5)
	_popup_stack += 1
	_hud_root.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 30.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


func _pulse(c: Control) -> void:
	c.scale = Vector2(1.25, 1.25)
	c.modulate = Color(1, 1, 1, 1)
	var tw := c.create_tween()
	tw.set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate", Color(1, 1, 1, 0.75), 0.3)


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hud_root)
	var root := _hud_root

	_time_bar = ProgressBar.new()
	_time_bar.show_percentage = false
	_time_bar.max_value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.08, 0.05, 0.45)
	bg.set_corner_radius_all(14)
	_time_fill = StyleBoxFlat.new()
	_time_fill.bg_color = Color("#5CC46A")
	_time_fill.set_corner_radius_all(14)
	_time_bar.add_theme_stylebox_override("background", bg)
	_time_bar.add_theme_stylebox_override("fill", _time_fill)
	_place(_time_bar, Control.PRESET_TOP_LEFT, 20, 16, 440, 64)
	root.add_child(_time_bar)
	_time_label = _label(28, Color.WHITE)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_time_label, Control.PRESET_FULL_RECT, 0, 0, 0, 0)
	_time_bar.add_child(_time_label)

	_goal_label = _label(28, Color.WHITE)
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_goal_label, Control.PRESET_CENTER_TOP, -330, 20, 330, 64)
	root.add_child(_goal_label)

	_coins_label = _label(28, Color("#FFE27A"))
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_coins_label, Control.PRESET_TOP_RIGHT, -420, 18, -110, 56)
	root.add_child(_coins_label)
	_combo_label = _label(30, Color("#FFB347"))
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_combo_label, Control.PRESET_TOP_RIGHT, -480, 58, -186, 100)
	root.add_child(_combo_label)

	_menu_btn = Button.new()
	_menu_btn.text = "Mapa"
	_menu_btn.focus_mode = Control.FOCUS_NONE
	_menu_btn.add_theme_font_size_override("font_size", 22)
	var mb := StyleBoxFlat.new()
	mb.bg_color = Color(0.1, 0.08, 0.05, 0.45)
	mb.set_corner_radius_all(14)
	_menu_btn.add_theme_stylebox_override("normal", mb)
	_menu_btn.add_theme_stylebox_override("hover", mb)
	_menu_btn.add_theme_stylebox_override("pressed", mb)
	_place(_menu_btn, Control.PRESET_TOP_RIGHT, -96, 16, -20, 64)
	_menu_btn.pressed.connect(_go_menu)
	root.add_child(_menu_btn)
	_music_btn = Button.new()
	_music_btn.text = Audio.music_label()
	_music_btn.focus_mode = Control.FOCUS_NONE
	_music_btn.add_theme_font_size_override("font_size", 17)
	_music_btn.add_theme_stylebox_override("normal", mb)
	_music_btn.add_theme_stylebox_override("hover", mb)
	_music_btn.add_theme_stylebox_override("pressed", mb)
	_place(_music_btn, Control.PRESET_TOP_RIGHT, -170, 72, -20, 110)
	_music_btn.pressed.connect(_on_music_pressed)
	root.add_child(_music_btn)

	_fps_label = _label(16, Color(1, 1, 1, 0.8))
	_fps_label.add_theme_constant_override("outline_size", 4)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_fps_label, Control.PRESET_CENTER_BOTTOM, -220, -30, 220, -8)
	root.add_child(_fps_label)

	var touch := _is_touch()
	_cut_hint = _hint("PRZYTNIJ", true, touch)
	_place(_cut_hint, Control.PRESET_BOTTOM_LEFT, 28, -70, 300, -16)
	root.add_child(_cut_hint)
	_next_hint = _hint("DALEJ", false, touch)
	_place(_next_hint, Control.PRESET_BOTTOM_RIGHT, -300, -70, -28, -16)
	root.add_child(_next_hint)

	_overlay = PanelContainer.new()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(1.0, 0.97, 0.9, 0.96)
	panel.set_corner_radius_all(26)
	panel.set_content_margin_all(28)
	panel.shadow_color = Color(0, 0, 0, 0.25)
	panel.shadow_size = 10
	_overlay.add_theme_stylebox_override("panel", panel)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_overlay, Control.PRESET_CENTER, -380, -230, 380, 190)
	root.add_child(_overlay)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_overlay.add_child(box)
	_overlay_title = Label.new()
	_overlay_title.add_theme_font_size_override("font_size", 46)
	_overlay_title.add_theme_color_override("font_color", Color("#C2452D"))
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)
	_overlay_stars = Control.new()
	_overlay_stars.custom_minimum_size = Vector2(0, 64)
	_overlay_stars.draw.connect(_draw_stars)
	box.add_child(_overlay_stars)
	_overlay_body = Label.new()
	_overlay_body.add_theme_font_size_override("font_size", 24)
	_overlay_body.add_theme_color_override("font_color", Color("#3B2A1A"))
	_overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_body)


func _on_music_pressed() -> void:
	Audio.toggle_music()
	_music_btn.text = Audio.music_label()


func _show_overlay(title: String, body: String, stars: int) -> void:
	_overlay_title.text = title
	_overlay_body.text = body
	_stars_shown = stars
	_overlay_stars.visible = stars >= 0
	_overlay_stars.queue_redraw()
	_overlay.visible = true
	_overlay.pivot_offset = _overlay.size * 0.5
	_overlay.scale = Vector2(0.85, 0.85)
	var tw := _overlay.create_tween()
	tw.tween_property(_overlay, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw_stars() -> void:
	var w := _overlay_stars.size.x
	for i in 3:
		var c := Vector2(w * 0.5 + (i - 1) * 70.0, 32.0)
		var pts := DrawUtil.star_points(c, 28.0, 12.0)
		_overlay_stars.draw_colored_polygon(pts, Color("#FFC93C") if i < _stars_shown else Color(0, 0, 0, 0.15))
		pts.append(pts[0])
		_overlay_stars.draw_polyline(pts, Color("#8A5A00"), 2.0)


func _update_hud() -> void:
	var frac := run.time_left / maxf(run.time_max, 0.01)
	_time_bar.value = frac * 100.0
	_time_label.text = "%.1f s" % run.time_left
	if frac < 0.25:
		_time_fill.bg_color = Color("#E8573C")
	elif frac < 0.5:
		_time_fill.bg_color = Color("#F2B33D")
	else:
		_time_fill.bg_color = Color("#5CC46A")
	_goal_label.text = "Idealne: %d / %d" % [run.perfect_count, run.objective_target()]
	if run.max_errors() >= 0:
		_goal_label.text += "   Błędy: %d / %d" % [run.errors(), run.max_errors()]
	_coins_label.text = "Monety: %d" % run.coins
	_combo_label.visible = run.combo >= 2
	_combo_label.text = "Combo x%d" % run.combo
	_fps_label.text = "%d FPS · %d dc · %dk tri · %.1f ms" % [Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0]


## Podpowiedź przycisku z narysowaną strzałką (czcionka webowa nie ma znaków strzałek).
func _hint(text: String, left: bool, touch: bool) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate = Color(1, 1, 1, 0.75)
	box.pivot_offset = Vector2(40, 27) if left else Vector2(232, 27)
	var l := _label(26, Color.WHITE)
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if left:
		_place(l, Control.PRESET_FULL_RECT, 0 if touch else 58, 0, 0, 0)
	else:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(l, Control.PRESET_FULL_RECT, 0, 0, 0 if touch else -58, 0)
	box.add_child(l)
	if not touch:
		box.draw.connect(_draw_arrow.bind(box, left))
	return box


func _draw_arrow(c: Control, left: bool) -> void:
	var cy := c.size.y * 0.5
	var cx := 22.0 if left else c.size.x - 22.0
	var d := -1.0 if left else 1.0
	var pts := PackedVector2Array([
		Vector2(cx - 14 * d, cy - 5), Vector2(cx + 2 * d, cy - 5), Vector2(cx + 2 * d, cy - 13),
		Vector2(cx + 18 * d, cy), Vector2(cx + 2 * d, cy + 13), Vector2(cx + 2 * d, cy + 5), Vector2(cx - 14 * d, cy + 5)])
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.1, 0.05, 0.55)
	bg.set_corner_radius_all(10)
	c.draw_style_box(bg, Rect2(cx - 24, cy - 22, 48, 44))
	c.draw_colored_polygon(pts, Color.WHITE)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.05, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b
