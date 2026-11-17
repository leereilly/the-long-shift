extends SceneTree

# The finale landing: deterministic, always over inside 45 seconds, landable dead straight,
# and unforgiving of a pilot who lets go.

const DT := 1.0 / 120.0
var passed := 0
var failed := 0

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)

# A two-button pilot. delay is reaction time in ticks; hold is how long a decision is kept.
func _fly(seed_value: int, delay: int, hold: int, deadband: float) -> ReentryDescent:
	var sim := ReentryDescent.new(seed_value)
	var seen: Array[Vector3] = []
	var left := false
	var right := false
	var tick := 0
	while sim.falling() and tick < 12000:
		seen.append(Vector3(sim.tilt, sim.spin, 0.02 * sim.offset + 0.05 * sim.drift))
		if tick % hold == 0:
			var view: Vector3 = seen[maxi(0, seen.size() - 1 - delay)]
			var want := clampf(-view.z, -0.14, 0.14) * clampf(sim.altitude / 150.0, 0.0, 1.0)
			var error := want - view.x - 0.45 * view.y
			left = error < -deadband
			right = error > deadband
		sim.step(DT, left, right)
		tick += 1
	return sim

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_determinism()
	_test_outcomes()
	_test_wind()
	_test_view()
	await _test_game()
	await _test_rocketman()
	print("Reentry tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _test_determinism() -> void:
	var a := ReentryDescent.new(42)
	var b := ReentryDescent.new(42)
	var other := ReentryDescent.new(43)
	for tick in range(1200):
		var left := tick % 90 < 20
		var right := tick % 70 < 12
		a.step(DT, left, right)
		b.step(DT, left, right)
		other.step(DT, left, right)
	check(a.tilt == b.tilt and a.offset == b.offset and a.altitude == b.altitude and a.wind == b.wind,
		"the same seed and inputs give the same descent")
	check(a.wind != other.wind, "another seed brings different weather")

func _test_outcomes() -> void:
	var perfect := 0
	var caught := 0
	var hands_off_wrecks := 0
	var longest := 0.0
	var shortest := INF
	for seed_value in range(1, 25):
		var ace := _fly(seed_value, 0, 1, 0.002)
		if ace.state == ReentryDescent.State.PERFECT:
			perfect += 1
		longest = maxf(longest, ace.time)
		shortest = minf(shortest, ace.time)
		var human := _fly(seed_value, 30, 12, 0.03)
		if human.landed():
			caught += 1
		longest = maxf(longest, human.time)
		var idle := ReentryDescent.new(seed_value)
		while idle.falling():
			idle.step(DT, false, false)
		if idle.state == ReentryDescent.State.WRECKED:
			hands_off_wrecks += 1
		longest = maxf(longest, idle.time)
	print("  perfect %d/24, human caught %d/24, idle wrecks %d/24, time %.1f-%.1fs" % [
		perfect, caught, hands_off_wrecks, shortest, longest])
	check(perfect == 24, "a precise two-button pilot lands perfectly straight in every tested wind")
	check(caught >= 20, "a pilot with human reactions is usually caught")
	check(hands_off_wrecks >= 20, "letting go of the keys usually ends badly")
	check(longest <= ReentryDescent.TIME_LIMIT, "every descent ends within 45 seconds")
	check(shortest >= 30.0, "a flown descent lasts long enough to enjoy")

	var sim := ReentryDescent.new(5)
	sim.progress = 0.9999
	sim.tilt = deg_to_rad(6.0)
	sim.step(DT, true, true)
	sim.step(DT, true, true)
	check(sim.state == ReentryDescent.State.CAUGHT and sim.reason == "crooked", "a leaning arrival is caught crooked")
	sim.reset(5)
	sim.progress = 0.9999
	sim.offset = -60.0
	sim.step(DT, true, true)
	sim.step(DT, true, true)
	check(sim.state == ReentryDescent.State.WRECKED and sim.reason == "tower", "arriving left of the arms hits the tower")
	sim.reset(5)
	sim.tilt = deg_to_rad(80.0)
	sim.step(DT, false, false)
	check(sim.state == ReentryDescent.State.WRECKED and sim.reason == "tumble", "falling over in mid-air is a wreck")
	var frozen := sim.time
	sim.step(DT, false, false)
	check(sim.time == frozen, "a finished descent stops simulating")

func _test_wind() -> void:
	var sim := ReentryDescent.new(9)
	var sectors := {}
	var strongest := 0.0
	var t := 0.0
	while t < ReentryDescent.DURATION:
		var gust := sim.wind_at(t, ReentryDescent.START_ALTITUDE)
		sectors[int(floor(fposmod(gust.angle(), TAU) / (TAU / 8.0)))] = true
		strongest = maxf(strongest, gust.length())
		t += 0.1
	check(sectors.size() == 8, "the wind blows from every direction during a descent")
	check(strongest <= ReentryDescent.MAX_WIND + 0.001 and strongest > 20.0, "gusts are strong but bounded")
	check(sim.wind_at(3.0, 0.0).length() < sim.wind_at(3.0, 2000.0).length(), "the tower's lee calms the wind")

func _test_view() -> void:
	var view := FlightReentry.new()
	view.course_seed = 11
	root.add_child(view)
	view.prepare()
	check(view.stage == "dock", "the finale opens with the docking scene")
	view.shift_changed(0, true)
	view.shift_changed(1, true)
	view.advance(FlightReentry.SKIP_HOLD + 0.05)
	check(view.stage == "orbit", "holding both Shift keys skips the docking scene")
	view.advance(1.0)
	check(view.stage == "orbit", "the skip needs a release before it works again")
	view.release_keys()
	view.advance(FlightReentry.ORBIT_SECONDS + 0.1)
	check(view.stage == "descent" and view.sim.falling(), "the orbit cinematic hands over to the landing")
	check(view.suspended, "losing focus suspends the landing until a key is pressed")
	var before := view.sim.time
	view.tick(DT)
	check(view.sim.time == before, "a suspended landing does not advance")
	view.shift_changed(0, true)
	view.shift_changed(0, false)
	var dialogs := {}
	var done := [false]
	view.finished.connect(func() -> void: done[0] = true)
	var guard := 0
	while view.stage == "descent" and guard < 8000:
		var error := -view.sim.tilt - 0.45 * view.sim.spin
		view.shift_changed(0, error < -0.002)
		view.shift_changed(1, error > 0.002)
		view.tick(DT)
		view.advance(DT)
		if not view.dialog.is_empty():
			dialogs[str(view.dialog.text)] = true
		guard += 1
	check(view.stage == "outcome" and not view.sim.falling(), "the landing resolves into an outcome")
	check(dialogs.size() >= 4, "several different dialogs pop up on the way down (%d)" % dialogs.size())
	check(not view.verdict().is_empty(), "the outcome has a verdict for the results screen")
	view.release_keys()
	view.advance(FlightReentry.OUTCOME_MIN + 0.1)
	check(not done[0], "the outcome waits for the pilot")
	view.shift_changed(1, true)
	check(done[0] and view.stage == "complete", "a Shift press leaves the finale")
	view.queue_free()

func _finish_flight(game: Node, index: int) -> void:
	game._launch(index, false, 1982)
	game._feedback({"type": "complete", "position": game.world.position})

func _test_game() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = "user://reentry-test-%d.json" % Time.get_ticks_usec()
	root.add_child(display)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data.all_levels_unlocked = true
	game.progress.data.settings.practice = true
	var last: int = game.levels.size() - 1

	_finish_flight(game, 3)
	check(game.screens == ["game", "results"] and game.finale == null, "ordinary flights still go straight to results")
	game._on_action("finale", 0)
	check(game.screens == ["game", "results"], "ordinary flights cannot start the finale")

	_finish_flight(game, last)
	check(game.screens == ["game", "finale"] and game.ui.screen == "finale" and is_instance_valid(game.finale),
		"finishing the final flight starts the finale instead of the results")
	var view: FlightReentry = game.finale
	view.set_process(false)
	view.set_physics_process(false)
	game._key_changed(0, true)
	game._key_changed(1, true)
	check(game.screens.back() == "finale" and view._left and view._right, "Shift keys reach the finale, not a menu")
	view.advance(FlightReentry.SKIP_HOLD + 0.05)
	check(view.stage == "orbit", "both Shift keys skip a finale scene through the game's own input path")
	game._lose_focus()
	check(not view._left and not view._right and view.suspended and not game.left_down, "losing focus releases the finale's keys")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	game._input(escape)
	check(game.screens == ["game", "results"] and game.ui.screen == "results" and game.finale == null,
		"Esc skips the finale to the campaign results")
	check(not game._result_record.has("landing"), "a skipped landing claims no verdict")
	var again := -1
	for i in range(game.ui.buttons.size()):
		if game.ui.buttons[i].text == "FLY THE LANDING AGAIN":
			again = i
	check(again >= 0, "the final results offer the landing again")

	game._on_action("finale", 0)
	check(game.screens == ["game", "finale"], "the landing can be flown again from the results")
	view = game.finale
	view.set_process(false)
	view.set_physics_process(false)
	view.stage = "descent"
	var guard := 0
	while view.stage == "descent" and guard < 8000:
		var error := -view.sim.tilt - 0.45 * view.sim.spin
		game._key_changed(0, error < -0.002)
		game._key_changed(1, error > 0.002)
		view.tick(DT)
		view.advance(DT)
		guard += 1
	game._key_changed(0, false)
	game._key_changed(1, false)
	view.advance(FlightReentry.OUTCOME_MIN + 0.1)
	game._key_changed(1, true)
	check(game.screens == ["game", "results"] and game.ui.screen == "results",
		"a Shift press after the landing opens the results without confirming a button")
	check(str(game._result_record.get("landing", "")).begins_with("TOWER CATCH"), "the results carry the landing verdict")
	var shown := false
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		shown = shown or (label as Label).text == str(game._result_record.get("landing", "-"))
	check(shown, "the landing verdict is shown on the results screen")
	display.queue_free()
	await process_frame

func _type_code(display: CRTDisplay, text: String, repeats := false, physical := false) -> void:
	for letter in text:
		var event := InputEventKey.new()
		if physical:
			event.physical_keycode = letter.to_upper().unicode_at(0)
		else:
			event.keycode = letter.to_upper().unicode_at(0)
		event.pressed = true
		display._input(event)
		if repeats:
			event.echo = true
			display._input(event)
			event.echo = false
		event.pressed = false
		display._input(event)

func _test_rocketman() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	var save_path := "user://rocketman-test-%d.json" % Time.get_ticks_usec()
	game.progress.save_path = save_path
	root.add_child(display)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	var before: Dictionary = game.progress.data.duplicate(true)

	_type_code(display, "ROCKET")
	game._lose_focus()
	_type_code(display, "MAN")
	check(game.screens == ["title"], "focus loss cancels a partial ROCKETMAN code")
	_type_code(display, "ROCKET")
	game._on_action("settings", 0)
	_type_code(display, "ROCKETMAN")
	check(game.screens.back() == "settings", "ROCKETMAN does not activate in settings")
	game._on_action("back", 0)
	_type_code(display, "MAN")
	check(game.screens == ["title"], "leaving the title cancels a partial ROCKETMAN code")
	_type_code(display, "ROCKET")
	game._enter_attract()
	game._leave_attract()
	_type_code(display, "MAN")
	check(game.screens == ["title"], "attract mode cancels a partial ROCKETMAN code")
	_type_code(display, "ROCKETXMAN")
	check(game.screens == ["title"], "a mistyped ROCKETMAN code does not start the finale")
	_type_code(display, "rocketma", true)
	check(game.screens == ["title"], "repeats and releases cannot complete a partial ROCKETMAN code")
	_type_code(display, "n", true)
	check(game.screens == ["title", "finale"] and game.ui.screen == "finale" and is_instance_valid(game.finale),
		"typing ROCKETMAN on a fresh title screen immediately starts the finale")
	if is_instance_valid(game.finale):
		check(not game.audio._paused, "the cheat resumes finale audio after returning from a menu")
		var view: FlightReentry = game.finale
		view.set_process(false)
		view.set_physics_process(false)
		check(view.stage == "dock", "ROCKETMAN starts with the story, not just the descent")
		game._key_changed(0, true)
		game._key_changed(1, true)
		view.advance(FlightReentry.SKIP_HOLD + 0.05)
		game._key_changed(0, false)
		game._key_changed(1, false)
		view.advance(FlightReentry.ORBIT_SECONDS + 0.1)
		check(view.stage == "descent" and view.sim.falling(),
			"the ROCKETMAN story hands over to the playable landing")
		view.advance(ReentryDescent.TIME_LIMIT + 1.0)
		while view.stage == "descent":
			view.tick(DT)
		view.advance(FlightReentry.OUTCOME_MIN + 0.1)
		game._key_changed(1, true)
		check(game.screens == ["title"] and game.ui.screen == "title" and game.finale == null,
			"finishing the cheat finale returns safely to the title without fabricated flight results")
		_type_code(display, "ROCKETMAN", false, true)
		check(game.screens.back() == "finale" and not game.audio._paused,
			"physical keycodes can start the cheat again with audio resumed")
		var escape := InputEventKey.new()
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		display._input(escape)
		check(game.screens == ["title"] and game.ui.screen == "title" and game.finale == null,
			"Esc safely exits a repeat cheat finale to the title")
	check(game.progress.data == before and game._score_context.is_empty() and game._score_submission_id.is_empty(),
		"ROCKETMAN changes no progress, settings, records, or online submissions")
	display.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
