extends SceneTree

var passed := 0
var failed := 0
var save_path := "user://engagement-test-%d.json" % Time.get_ticks_usec()

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)

func _run() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	if "--release-polish-only" in OS.get_cmdline_user_args():
		await _test_release_polish()
		await _test_controls_reminder()
		print("Release polish: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--endless-retry-only" in OS.get_cmdline_user_args():
		await _test_endless_retry()
		print("Endless retry: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	_test_completion_progress()
	await _test_endless_unlock()
	await _test_release_polish()
	await _test_controls_reminder()
	_test_next_target()
	_test_retired_rewards_migration()
	await _test_title_username()
	await _test_campaign_entry()
	await _test_practice_and_brake_guidance()
	await _test_endless_retry()
	await _test_result_actions()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("Engagement: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _test_endless_unlock() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = save_path + "-unlock"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data = FlightProgress.new().data
	game._on_action("title", 0)
	check(not game.progress.is_endless_unlocked() and not game.ui.buttons.any(
		func(button: Button) -> bool: return button.text.contains("ENDLESS")),
		"new pilots cannot see or launch locked Endless")
	game._launch(0, true, 42)
	check(game.screens == ["title"] and not game.world.endless,
		"direct launch cannot bypass campaign completion")
	game.progress.data.unlocked = Campaign.LEVEL_COUNT
	check(not game.progress.is_endless_unlocked(), "opening the final flight is not completing every flight")
	for index in range(Campaign.LEVEL_COUNT):
		game.world.reset(Campaign.all()[index], false, false, 42)
		game.world.state = FlightWorld.State.COMPLETE
		game.progress.finish(index, game.world)
		if index < Campaign.LEVEL_COUNT - 1:
			check(not game.progress.is_endless_unlocked(), "Endless waits for every completed flight: %d" % index)
	var loaded := FlightProgress.new()
	loaded.save_path = game.progress.save_path
	loaded.load_save()
	check(loaded.is_endless_unlocked(), "campaign completion unlocks Endless after reloading the save")
	game._on_action("title", 0)
	check(game.ui.buttons.any(func(button: Button) -> bool: return button.text.contains("ENDLESS")),
		"the completed campaign reveals Endless in the menu")
	game._launch(0, true, 42)
	check(game.screens == ["game"] and game.world.endless, "unlocked Endless starts without replaying the story")
	loaded.data.records.erase("0")
	check(not loaded.is_endless_unlocked(), "a missing campaign completion cannot be replaced by the final record")
	loaded.data.all_levels_unlocked = true
	check(loaded.is_endless_unlocked(), "the deliberate unlock-all override includes Endless")
	DirAccess.remove_absolute(game.progress.save_path)
	display.queue_free()
	await process_frame

func _test_release_polish() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = save_path + "-polish"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.pilot.login = "ReleasePilot"
	game.pilot.eligible = false
	game.ui.title(game.progress)
	check(game.ui.buttons[-2].text == "%02d    Playing as: @ReleasePilot [change]" % (game.ui.buttons.size() - 1)
		and game.ui.buttons[-1].text.ends_with("EXIT GAME"),
		"the numbered pilot identity option sits just above Exit Game")
	check(not CampaignPilotPrompt.SECURITY_NOTICE.contains("guest instead"), "identity notice omits the guest alternative")
	game.progress.data.settings.practice = true
	game._launch(0, false, 123)
	check(not game.world.practice, "legacy practice settings cannot launch assisted flights")
	var handle := game.ui.root.find_child("PilotHandle", true, false) as Label
	check(handle != null and handle.text == "@ReleasePilot", "gameplay shows a username without requiring avatar eligibility")
	game._on_action("pause", 0)
	check(not game.ui.buttons.any(func(button: Button) -> bool: return button.text.contains("PRACTICE")), "pause offers no practice mode")
	game._on_action("practice_flight", 0)
	check(game.screens.back() == "pause" and not game.world.practice, "retired practice actions cannot start practice")
	game._on_action("title", 0)
	game.progress.data.unlocked = Campaign.LEVEL_COUNT
	game.progress.unlock_all()
	game.progress.toggle_unlock_all()
	game.world.state = FlightWorld.State.COMPLETE
	game.progress.finish(0, game.world)
	check(game.progress.is_unlocked(1) and not game.progress.is_unlocked(2), "completing a relocked flight opens only the next flight")
	var loaded := FlightProgress.new()
	loaded.save_path = game.progress.save_path
	loaded.load_save()
	check(loaded.is_unlocked(1) and not loaded.is_unlocked(2), "relocked sequential access survives reload")
	game._on_action("play", 0)
	check(game.level_index == 1 and game.screens == ["game"], "Continue Campaign follows relocked sequential progress")
	check(not game.progress.is_endless_unlocked(), "Endless stays locked during sequential campaign progression")
	for index in range(1, Campaign.LEVEL_COUNT):
		game.world.reset(Campaign.all()[index])
		game.world.state = FlightWorld.State.COMPLETE
		game.progress.finish(index, game.world)
	check(game.progress.is_endless_unlocked(), "finishing the relocked campaign restores Endless")
	game.world.ticks = 240
	var goal := FlightGoals.for_run(game.world, {"previous_time": 1.183})
	check(goal.headline == "0.817s BEHIND YOUR BEST", "slower results show an exact personal best deficit")
	goal = FlightGoals.for_run(game.world, {"previous_time": 2.342})
	check(goal.headline == "0.342s FASTER THAN YOUR BEST", "faster results show an exact personal best improvement")
	goal = FlightGoals.for_run(game.world, {"previous_time": 2.0})
	check(goal.headline == "MATCHED YOUR BEST", "equal results describe a tie rather than a loss")
	display.free()
	await process_frame
	if FileAccess.file_exists(save_path + "-polish"):
		DirAccess.remove_absolute(save_path + "-polish")

func _test_controls_reminder() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = save_path + "-controls"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game._launch(0, false, 123)
	check(game._prompt().contains("TURN") and game._prompt().contains("THRUST") and game._prompt().contains("COAST")
		and game.ui.controls_skip.visible, "first flight shows all three actions and a skip button")
	var room: Dictionary = game.world.level.duplicate(true)
	room.bounds = Rect2(0, 0, 20000, 20000)
	room.start = Vector2(10000, 10000)
	room.exit = Vector2(19000, 19000)
	for key: String in ["walls", "circles", "movers", "hazards", "gravity", "shutters"]:
		room[key] = []
	room.stars = [Vector2(18000, 18000), Vector2(18500, 18500), Vector2(19000, 18000)]
	game.world.reset(room)
	game.input_armed = true
	game.flight_started = true
	var baseline := FlightWorld.new()
	baseline.reset(room)
	for phase: Array in [[24, false, false, 0], [24, true, false, 1], [24, true, true, 3], [60, false, false, 7]]:
		game._key_changed(0, phase[1])
		game._key_changed(1, phase[2])
		for tick in range(phase[0]):
			game._physics_process(1.0 / 120.0)
			baseline.step(1.0 / 120.0, phase[1], phase[2])
		check(game._controls_demonstrated == phase[3], "reminder marks only demonstrated actions: %d" % phase[3])
	check(not game.ui.controls_skip.visible and not game._controls_reminder_active(), "reminder disappears when all actions are demonstrated")
	check(game.world.position == baseline.position and game.world.velocity == baseline.velocity
		and game.world.fuel == baseline.fuel and game.world.ticks == baseline.ticks, "reminder never changes movement, fuel or ranked time")
	game._on_action("retry", 0)
	check(not game._controls_reminder_active(), "learned controls stay dismissed on retry")
	var loaded := FlightProgress.new()
	loaded.save_path = game.progress.save_path
	loaded.load_save()
	check(loaded.data.get("controls_demonstrated") == 7, "demonstrated controls persist across reloads")
	game.progress.data.controls_demonstrated = 0
	game._launch(0, false)
	var skip := InputEventKey.new()
	skip.physical_keycode = KEY_S
	skip.pressed = true
	game._input(skip)
	check(not game._controls_reminder_active() and not game.ui.controls_skip.visible, "S skips the reminder immediately without starting a flight")
	game.progress.data.controls_demonstrated = 0
	game._launch(0, false)
	game.ui.controls_skip.pressed.emit()
	check(not game._controls_reminder_active(), "the clickable skip button also dismisses the reminder")
	check(FlightInterface.control_text("LEFT / RIGHT SHIFT: TURN", true) == "LEFT / RIGHT HALF: TURN",
		"touch reminders describe screen halves rather than keyboard keys")
	display.free()
	await process_frame
	if FileAccess.file_exists(save_path + "-controls"):
		DirAccess.remove_absolute(save_path + "-controls")

func _test_title_username() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = save_path + "-username"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	var entry: Button
	for button: Button in game.ui.buttons:
		if button.text.ends_with("ENTER USERNAME"):
			entry = button
	check(entry != null, "the main menu offers username entry before starting a flight")
	if entry != null:
		game.ui.focus_option(game.ui.buttons.find(entry))
		game._key_changed(1, true)
		game._key_changed(1, false)
		var prompt := game.ui.root.get_child(0) as CampaignPilotPrompt
		check(game.screens == ["title", "pilot"] and prompt.return_only,
			"the title username option opens the editor with keyboard confirmation")
		prompt._dismiss_security_notice()
		prompt.username.text = "FirstPilot"
		prompt.username.text_submitted.emit(prompt.username.text)
		check(game.screens == ["title"] and game.pilot.login == "FirstPilot",
			"saving a new username returns to the main menu without launching a flight")
		entry = null
		for button: Button in game.ui.buttons:
			if button.text.ends_with("Playing as: @FirstPilot [change]"):
				entry = button
		check(entry != null, "setting a username changes the main-menu caption")
		if entry == null:
			display.free()
			await process_frame
			return
		entry.pressed.emit()
		prompt = game.ui.root.get_child(0) as CampaignPilotPrompt
		check(prompt != null and prompt.username.text == "FirstPilot",
			"the main-menu change action prepopulates the current username")
		prompt._dismiss_security_notice()
		prompt.username.text = "NextPilot"
		prompt.username.text_submitted.emit(prompt.username.text)
		check(game.screens == ["title"] and game.pilot.login == "NextPilot",
			"a changed username is applied without starting a flight")
		game._on_action("pilot", 0)
		prompt = game.ui.root.get_child(0) as CampaignPilotPrompt
		prompt._dismiss_security_notice()
		prompt.username.text = "UnsavedPilot"
		prompt._cancel()
		check(game.screens == ["title"] and game.pilot.login == "NextPilot",
			"cancelling main-menu username editing preserves the current name")
		var loaded := FlightProgress.new()
		loaded.save_path = game.progress.save_path
		loaded.load_save()
		check(loaded.data.get("pilot_username", "") == "NextPilot",
			"the chosen username survives local save reloads without a GitHub request")
		game.progress.data.campaign_intro_seen = true
		game._request_campaign(0)
		check(game.screens == ["game"] and game.pilot.login == "NextPilot",
			"a known pilot starts an unfinished flight without story or identity prompts")
	display.free()
	await process_frame
	display = (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	game = display.get_node("Source/Game")
	game.progress.save_path = save_path + "-username"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.pilot.login == "NextPilot" and game.ui.buttons[-2].text.ends_with("Playing as: @NextPilot [change]"),
		"restarting restores the remembered pilot in the main-menu action")
	display.free()
	await process_frame
	if FileAccess.file_exists(save_path + "-username"):
		DirAccess.remove_absolute(save_path + "-username")

func _test_completion_progress() -> void:
	var progress := FlightProgress.new()
	progress.save_path = save_path
	var world := FlightWorld.new()
	world.reset(Campaign.all()[0])
	world.state = FlightWorld.State.COMPLETE
	world.stars_taken.fill(true)
	world.elapsed = 100.0
	world.ticks = 12000
	progress.finish(0, world)
	check(progress.is_unlocked(1), "a slow completed flight unlocks the next flight")
	var loaded := FlightProgress.new()
	loaded.save_path = save_path
	loaded.load_save()
	check(loaded.is_unlocked(1), "completion-based progression survives a save reload")
	world.reset(Campaign.all()[1], true)
	world.state = FlightWorld.State.COMPLETE
	world.stars_taken.fill(true)
	loaded.finish(1, world)
	check(not loaded.is_unlocked(2), "practice still cannot unlock campaign flights")

func _test_campaign_entry() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = save_path + "-entry"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data = FlightProgress.new().data
	game.ui.title(game.progress)
	var title_text := ""
	for button: Button in game.ui.buttons:
		title_text += button.text + "\n"
	check(not title_text.contains("DAILY") and not title_text.contains("FRIEND CHALLENGE"),
		"retired daily and friend modes are absent from the main menu")
	game._on_action("settings", 0)
	var settings_text := ""
	for button: Button in game.ui.buttons:
		settings_text += button.text + "\n"
	check(not settings_text.contains("REPLAY CAPTURE"), "settings no longer offer portrait replay capture")
	game._on_action("back", 0)
	check(game.ui.buttons[0].text.ends_with("PLAY CAMPAIGN") and game.ui.buttons[0].has_focus(),
		"Play Campaign is the first focused option for a new pilot")
	game.ui.focus_option(0)
	game._key_changed(1, true)
	game._key_changed(1, false)
	check(game.screens.back() == "startup", "campaign entry restores the introduction before playing")
	if game.screens.back() == "startup":
		game._finish_startup()
		check(game.screens.back() == "pilot", "the introduction leads to username or guest confirmation")
		var prompt := game.ui.root.get_child(0) as CampaignPilotPrompt
		prompt._guest()
		check(game.screens == ["game"] and game.level_index == 0 and not game.input_armed,
			"guest confirmation starts flight one with the original input guard")
	display.free()
	await process_frame
	if FileAccess.file_exists(save_path + "-entry"):
		DirAccess.remove_absolute(save_path + "-entry")

func _test_next_target() -> void:
	var world := FlightWorld.new()
	world.reset(Campaign.all()[0])
	world.ticks = 4200
	world.elapsed = 35.0
	world.state = FlightWorld.State.COMPLETE
	world.stars_taken.fill(true)
	var goal := FlightGoals.for_run(world, {"previous_time": 36.0, "next_unlocked": true})
	check(goal.headline == "1.000s FASTER THAN YOUR BEST" and goal.next.contains("RACE YOUR GHOST"),
		"results celebrate an exact improvement and suggest a personal-best target")
	goal = FlightGoals.for_run(world, {}, [{"username": "Rival", "score": FlightWorld.campaign_score(4190)}])
	check(goal.next.contains("@Rival"), "an available rival provides a concrete time target")

func _test_practice_and_brake_guidance() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = save_path + "-brake"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data.unlocked = 3
	game._launch(2, false, 123)
	game.flight_started = true
	game.tutorial_step = 4
	game.world.position = Vector2(1200, 650)
	check(not game._brake_lesson_guide().is_empty(),
		"Room to Brake marks the approach to its braking zone")
	game.tutorial_step = 6
	check(game._brake_lesson_guide().is_empty(),
		"the braking zone clears after demonstrated braking")
	var hit := {"type": "death", "reason": "HULL BREACH", "position": Vector2(2250, 650),
		"obstacle_kind": "asteroid", "obstacle_id": "drift:0", "impact_speed": 200.0}
	for attempt in range(2):
		game.world.state = FlightWorld.State.DEAD
		game._feedback(hit)
		check(game.ui.root.find_child("PracticeThisFlight", true, false) == null,
			"a wreck cannot offer retired practice mode")
		game._restart_after_death()
	check(game.world.state == FlightWorld.State.FLYING and not game.world.practice,
		"a quick restart stays in normal flight mode")
	var practice_key := InputEventKey.new()
	practice_key.physical_keycode = KEY_P
	practice_key.pressed = true
	game._input(practice_key)
	check(not game.world.practice and game.flight_seed == 123,
		"the retired wreck shortcut cannot launch practice")
	game._on_action("retry", 0)
	check(not game.world.practice, "retry always starts a normal campaign flight")
	game.world.position = game.world.level.checkpoints[0]
	game.world._update_checkpoint()
	game._restart_after_death()
	check(game.world.position == game.world.level.start,
		"retry returns to the start rather than a retired checkpoint")
	game.world.state = FlightWorld.State.COMPLETE
	game.world.stars_taken.fill(true)
	game._feedback({"type": "complete", "position": game.world.position})
	check(game.progress.is_unlocked(3) and not game.progress.data.records.is_empty(),
		"normal completion saves records and unlocks the next flight")
	display.free()
	await process_frame
	if FileAccess.file_exists(save_path + "-brake"):
		DirAccess.remove_absolute(save_path + "-brake")

func _test_endless_retry() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	var retry_save := save_path + "-endless"
	game.progress.save_path = retry_save
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data.settings.practice = false
	game.progress.data.all_levels_unlocked = true
	game._launch(0, true, 42)
	var course: Dictionary = game.world.level.duplicate(true)
	var start: Vector2 = game.world.position
	game.flight_started = true
	game.input_armed = true
	game.world.points = 1234.5
	game.world.streak = 3.0
	game.world.velocity = Vector2(300, 0)
	game.world.level.walls.append(Rect2(start - Vector2(1, 20), Vector2(2, 40)))
	game._physics_process(1.0 / 120.0)
	var score := roundi(game.world.points)
	check(game.world.state == FlightWorld.State.DEAD and game.death_timer > 0.5,
		"a real Endless collision keeps the existing brief crash feedback")
	game._lose_focus()
	check(not game.left_down and not game.right_down and not game.input_armed,
		"focus loss during a crash clears the controls before the next attempt")
	for frame in range(10):
		game._process(0.05)
	check(game.world.state == FlightWorld.State.DEAD and game.screens == ["game"],
		"Endless does not skip the existing half-second crash animation")
	game._process(0.05)
	check(game.screens == ["game"] and game.ui.screen == "game"
		and game.world.state == FlightWorld.State.FLYING,
		"Endless restarts automatically without opening the survival report")
	check(game.world.position == start and game.world.velocity == Vector2.ZERO
		and game.world.elapsed == 0.0 and game.world.ticks == 0 and game.world.distance == 0.0
		and game.world.points == 0.0 and game.world.streak == 1.0 and not game.flight_started,
		"Endless retry resets the flight, score, streak, time and distance to the beginning")
	check(game.flight_seed == 42 and game.world.level == course and game.style.total == 0.0,
		"automatic retry preserves the complete seeded course and clears the previous style tally")
	var loaded := FlightProgress.new()
	loaded.save_path = retry_save
	loaded.load_save()
	check(loaded.error_message.is_empty() and loaded.data.endless_forward_best == score,
		"the finished Endless high score is saved before the attempt resets")
	game._key_changed(0, true)
	game._key_changed(1, true)
	game.world.points = 10.0
	game.world.level.walls.append(Rect2(start - Vector2(1, 20), Vector2(2, 40)))
	game._physics_process(1.0 / 120.0)
	for frame in range(11):
		game._process(0.05)
	game._physics_process(1.0 / 120.0)
	check(game.screens == ["game"] and game.world.state == FlightWorld.State.FLYING
		and game.input_armed and game.world.thrusting and game.world.position != start,
		"held Shift keys control the next attempt without another menu confirmation")
	check(game.progress.data.endless_forward_best == score,
		"a shorter repeated attempt cannot overwrite the saved Endless best")
	game.progress.data.settings.practice = true
	game._launch(0, true, 42)
	game.progress.data.settings.reduced_motion = true
	var settings: Dictionary = game.progress.data.settings.duplicate(true)
	game.flight_started = true
	game.input_armed = true
	game.world.points = score + 50000.0
	game.world.level.walls.append(Rect2(start - Vector2(1, 20), Vector2(2, 40)))
	game._physics_process(1.0 / 120.0)
	for frame in range(11):
		game._process(0.05)
	check(game.screens == ["game"] and game.world.state == FlightWorld.State.FLYING
		and not game.world.practice and game.progress.data.endless_forward_best > score
		and game.progress.data.settings == settings,
		"retired practice overrides cannot suppress Endless records or change accessibility preferences")
	display.free()
	await process_frame
	if FileAccess.file_exists(retry_save):
		DirAccess.remove_absolute(retry_save)

func _test_retired_rewards_migration() -> void:
	var progress := FlightProgress.new()
	progress.save_path = save_path + "-legacy-rewards"
	var world := FlightWorld.new()
	world.reset(Campaign.all()[0])
	world.state = FlightWorld.State.COMPLETE
	world.stars_taken.fill(true)
	world.elapsed = 35.0
	progress.finish(0, world)
	var expected: Dictionary = progress.data.records["0"].duplicate(true)
	expected.erase("medal")
	expected = JSON.parse_string(JSON.stringify(expected))
	progress.data.records["0"]["medal"] = "GOLD"
	progress.data.identity = {"earned": {"reverse": true}, "equipped": "reverse"}
	progress.save()
	var loaded := FlightProgress.new()
	loaded.save_path = progress.save_path
	loaded.load_save()
	check(loaded.error_message.is_empty() and loaded.data.records["0"] == expected
		and not loaded.data.has("identity") and loaded.is_unlocked(1),
		"legacy reward data is removed without losing records or progression")
	var reloaded := FlightProgress.new()
	reloaded.save_path = progress.save_path
	reloaded.load_save()
	check(reloaded.data == loaded.data, "retired reward migration is persisted")
	DirAccess.remove_absolute(progress.save_path)

func _test_result_actions() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = save_path + "-result"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game._launch(0, false, 1982)
	game.world.state = FlightWorld.State.COMPLETE
	game.world.stars_taken.fill(true)
	game.world.ticks = 6000
	game.world.elapsed = 50.0
	game._feedback({"type": "complete", "position": game.world.position})
	var actions: Array[String] = []
	for button: Button in game.ui.buttons:
		actions.append(str(button.get_meta("action")))
	check(actions == ["next", "retry", "title", "share_card"],
		"results offer next map, retry, main menu and the share card")
	check(game.ui.buttons[0].has_focus() and game.ui.selected == 0,
		"next map is the default focused result action")
	check(game.ui.buttons[0].get_parent() == game.ui.buttons[1].get_parent()
		and game.ui.buttons[1].get_parent() == game.ui.buttons[2].get_parent()
		and game.ui.buttons[2].get_parent() == game.ui.buttons[3].get_parent()
		and game.ui.buttons[0].get_parent().name == "ResultActions",
		"all result actions form one uninterrupted group")
	game.ui.update_score_result("Offline. Your time is saved locally.", true)
	check(game.ui.buttons.size() == 4 and game.ui.buttons[0].has_focus(),
		"online score status cannot insert an action or steal Next Map focus")
	var card := ResultCard.details(game.world, false, 0, "octocat")
	check(card.heading == "FLIGHT 01 OF %02d" % Campaign.LEVEL_COUNT and card.label == "COMPLETED IN"
		and card.figure == "50.000s" and card.pilot == "@octocat"
		and card.filename == "the-long-shift-flight-01-50-000s.png",
		"share card shows the flight and completion time: %s" % str(card))
	check(not card.values().any(func(value: Variant) -> bool:
		return str(value).contains("STYLE") or str(value).contains("RANK")),
		"share card has no grade or rank")
	game.ui.update_share_card("Share card saved: /tmp/card.png")
	var share_status := game.ui.root.find_child("ShareCardStatus", true, false) as Label
	check(share_status.visible and share_status.text.ends_with("card.png")
		and game.ui.buttons[3].text == "SAVE SHARE CARD" and game.ui.buttons[0].has_focus(),
		"saving a share card reports its destination without stealing focus")
	game.world.course_seed = 77
	game.world.points = 1234.4
	var endless_card := ResultCard.details(game.world, true, 0)
	check(endless_card.figure == "50.00s" and endless_card.extra == "SCORE 001234"
		and endless_card.subtitle == "SEED 77" and endless_card.pilot == "",
		"endless share card shows survival time, score and seed")
	var card_dir := OS.get_user_data_dir().path_join("share-card-test")
	ResultCard.output_dir = card_dir
	var pixels := Image.create(ResultCard.SIZE.x, ResultCard.SIZE.y, false, Image.FORMAT_RGB8)
	var saved := ResultCard.save(pixels, str(card.filename))
	ResultCard.output_dir = ""
	var card_path := card_dir.path_join(str(card.filename))
	var loaded := Image.load_from_file(card_path) if FileAccess.file_exists(card_path) else null
	check(saved == "Share card saved: " + card_path and loaded != null
		and loaded.get_size() == ResultCard.SIZE, "share card writes a 1200x630 PNG: " + saved)
	check(ResultCard.save(null, "x.png") == "Share card needs a graphical renderer.",
		"share card explains when pixels cannot be captured")
	if FileAccess.file_exists(card_path):
		DirAccess.remove_absolute(card_path)
		DirAccess.remove_absolute(card_dir)
	game.ui.confirm()
	check(game.level_index == 1 and game.screens == ["game"], "default confirmation advances to the next map")
	for option: Dictionary in [{"endless": true, "index": 0},
		{"endless": false, "index": Campaign.LEVEL_COUNT - 1}, {"endless": false, "index": 0}]:
		game.ui.results(game.world, {}, option.endless, option.index)
		check(game.ui.buttons.size() == 4 and game.ui.buttons[0].disabled
			and game.ui.buttons[1].has_focus() and game.ui.selected == 1,
			"Retry is the safe default when the next map is unavailable: %s" % str(option))
	display.free()
	await process_frame
	if FileAccess.file_exists(save_path + "-result"):
		DirAccess.remove_absolute(save_path + "-result")

