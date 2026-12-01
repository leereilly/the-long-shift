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
	_test_cutscene_input()
	_test_outcome_anchor()
	_test_outcome_stocks()
	_test_theme_notice()
	await _test_game()
	await _test_new_unlock()
	await _test_rocketman()
	print("Reentry tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _test_theme_notice() -> void:
	for state: int in [ReentryDescent.State.PERFECT, ReentryDescent.State.CAUGHT, ReentryDescent.State.WRECKED]:
		var view := FlightReentry.new()
		var current_palette := FlightPalette.new("bubblegumarcade")
		view.apply_palette(current_palette)
		root.add_child(view)
		view.set_process(false)
		view.set_physics_process(false)
		view.stage = "outcome"
		view.sim.state = state as ReentryDescent.State
		view._continue_outcome()
		check(view.stage == "broadcast" and view.find_child("ThemeNotice", true, false) == null,
			"landing flows straight into the closing news without a notice")
		view.advance(FlightReentry.BROADCAST_SECONDS)
		check(view.stage == "complete", "no unlock notice appears when no themes were newly unlocked")
		view.free()
		view = FlightReentry.new()
		view.themes_newly_unlocked = true
		view.apply_palette(current_palette)
		root.add_child(view)
		view.set_process(false)
		view.set_physics_process(false)
		view.stage = "outcome"
		view.sim.state = state as ReentryDescent.State
		view._continue_outcome()
		check(view.stage == "broadcast" and view._broadcast.palette == current_palette,
			"new unlocks still wait until after the outcome's themed broadcast")
		view.advance(FlightReentry.BROADCAST_SECONDS)
		var ok := view.find_child("ThemeNoticeOK", true, false) as Button
		var message := view.find_child("ThemeNoticeMessage", true, false) as Label
		check(view.stage == "theme_notice" and ok != null and message != null
			and message.text == "New themes unlocked. Change them in the main menu's settings.",
			"newly unlocked themes are announced after the news")
		view.advance(30.0)
		check(view.stage == "theme_notice", "the theme notice waits for acknowledgement")
		if ok != null:
			ok.pressed.emit()
			check(view.stage == "complete", "OK completes the finale after the notice")
		view.free()

func _test_outcome_anchor() -> void:
	for state: int in [ReentryDescent.State.PERFECT, ReentryDescent.State.CAUGHT, ReentryDescent.State.WRECKED]:
		var view := FlightReentry.new()
		root.add_child(view)
		view.set_process(false)
		view.set_physics_process(false)
		view.space_changed(true)
		view.space_changed(false)
		view.space_changed(true)
		var live_logo := view.find_child("NewsLogo", true, false) as TextureRect
		check(view.stage == "descent" and live_logo != null and live_logo.visible
			and live_logo.position.x < 80.0 and live_logo.position.y > 800.0
			and view.find_child("NewsAnchor", true, false) == null,
			"playable descent shows the 0FUX logo at bottom left with no newscaster")
		view.sim.state = state as ReentryDescent.State
		view._resolve()
		view._continue_outcome()
		check(live_logo != null and not live_logo.visible, "the live logo clears before the closing report")
		check(view.stage == "broadcast", "every landing outcome gets the closing news broadcast")
		if view.stage == "broadcast":
			var anchor := view.find_child("NewsAnchor", true, false) as TextureRect
			var expected := "bad-news.png" if state == ReentryDescent.State.WRECKED else "good-news.png"
			check(anchor != null and anchor.texture.resource_path.ends_with(expected),
				"closing news chooses the outcome-specific anchor: " + expected)
			var image := anchor.texture.get_image()
			var gray := true
			for point: Vector2i in [Vector2i(100, 100), Vector2i(800, 400), Vector2i(1300, 600)]:
				var color := image.get_pixelv(point)
				gray = gray and absf(color.r - color.g) < 0.04 and absf(color.g - color.b) < 0.04
			check(gray, "closing anchor assets are near-grayscale before palette processing")
		view.free()

func _test_outcome_stocks() -> void:
	for state: int in [ReentryDescent.State.PERFECT, ReentryDescent.State.CAUGHT, ReentryDescent.State.WRECKED]:
		for reduced: bool in [false, true]:
			var view := FlightReentry.new()
			view.reduced_motion = reduced
			root.add_child(view)
			view.set_process(false)
			view.set_physics_process(false)
			view.stage = "outcome"
			view.sim.state = state as ReentryDescent.State
			view._continue_outcome()
			var ticker := view.find_child("NewsTicker", true, false) as Label
			var landed := state != ReentryDescent.State.WRECKED
			var stocks := "TESLOP $342 +12%   SPACEFLEX $277 +8%   STARLEAK $198 +6%" if landed \
				else "TESLOP $342 -12%   SPACEFLEX $277 -8%   STARLEAK $198 -6%"
			var headline := FlightReentry.RETURN_HEADLINE if landed else FlightReentry.CRASH_HEADLINE
			if reduced:
				check(ticker.text == headline, "reduced-motion news starts with the outcome headline")
				view.advance(5.0)
				check(ticker.text == stocks and ticker.position.x == 0.0,
					"reduced-motion news displays stationary outcome stock prices")
			else:
				check(ticker.text == headline + "   |   " + stocks,
					"scrolling outcome headline ends with the three outcome stock prices")
				var repeat := view.find_child("NewsTickerRepeat", true, false) as Label
				check(repeat != null and repeat.text == ticker.text, "the stock ticker repeats without dropping prices")
			view.free()

func _test_cutscene_input() -> void:
	var view := FlightReentry.new()
	root.add_child(view)
	view.set_process(false)
	view.set_physics_process(false)
	var completions := {"count": 0}
	view.finished.connect(func() -> void: completions.count += 1)
	check(view._cutscene_hint().contains("SPACE") and view._cutscene_hint().contains("HOLD ESC"),
		"finale cinematic hints are available immediately")
	view.space_changed(true)
	check(view.stage == "orbit", "Space immediately advances the docking cinematic")
	view.space_changed(true)
	check(view.stage == "orbit", "holding Space cannot skip a second finale scene")
	view.space_changed(false)
	view.space_changed(true)
	check(view.stage == "descent", "a fresh Space advances orbit to the playable landing")
	view.stage = "outcome"
	view.sim.state = ReentryDescent.State.CAUGHT
	view.space_changed(false)
	view.space_changed(true)
	check(view.stage == "broadcast" and view.find_children("*", "Button", true, false).is_empty(),
		"the final broadcast has no on-screen control buttons")
	view.space_changed(false)
	view.space_changed(true)
	check(view.stage == "complete" and completions.count == 1, "Space completes the return broadcast once")
	view.free()
	view = FlightReentry.new()
	root.add_child(view)
	view.set_process(false)
	view.set_physics_process(false)
	view.escape_changed(true)
	view.advance(0.4)
	view.release_keys()
	view.advance(0.5)
	check(view.stage == "dock" and view._escape_held == 0.0, "focus loss cancels the finale skip hold")
	view.escape_changed(true)
	view.advance(0.4)
	view.escape_changed(false)
	view.escape_changed(true)
	view.advance(0.4)
	check(view.stage == "dock", "separate Escape taps cannot skip the finale")
	view.advance(0.4)
	check(view.stage == "complete", "a continuous Escape hold skips the whole finale")
	view.free()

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
	var popup_seen := false
	var done := [false]
	view.finished.connect(func() -> void: done[0] = true)
	var guard := 0
	while view.stage == "descent" and guard < 8000:
		var error := -view.sim.tilt - 0.45 * view.sim.spin
		view.shift_changed(0, error < -0.002)
		view.shift_changed(1, error > 0.002)
		view.tick(DT)
		view.advance(DT)
		popup_seen = popup_seen or view.get("dialog") != null or view.find_child("ThemeNotice", true, false) != null
		guard += 1
	check(view.stage == "outcome" and not view.sim.falling(), "the landing resolves into an outcome")
	check(not popup_seen, "the entire playable landing stays free of popup dialogs")
	check(not view.verdict().is_empty(), "the outcome has a verdict for the results screen")
	view.release_keys()
	view.advance(FlightReentry.OUTCOME_MIN + 0.1)
	check(not done[0], "the outcome waits for the pilot")
	view.shift_changed(1, true)
	check(not done[0] and view.stage == "broadcast", "a Shift press advances a successful landing directly to the news")
	if view.stage == "broadcast":
		var anchor := view.find_child("NewsAnchor", true, false) as TextureRect
		var ticker := view.find_child("NewsTicker", true, false) as Label
		var helmet := view.find_child("NewsFeature", true, false) as PilotHelmet
		check(anchor.texture.resource_path.ends_with("good-news.png")
			and ticker.text.begins_with("STARMAN RETURNS HOME AND IS FINALLY UNMASKED"),
			"a successful landing uses the happy anchor and the unmasking headline")
		check(helmet != null and helmet.avatar == null, "a guest gets the fallback helmet portrait")
		view.advance(FlightReentry.BROADCAST_SECONDS + 0.1)
		check(done[0] and view.stage == "complete", "the broadcast leads to results automatically")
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
	var arrow := InputEventKey.new()
	arrow.physical_keycode = KEY_RIGHT
	arrow.pressed = true
	game._input(arrow)
	check(view.stage == "orbit", "right advances the finale docking cinematic")
	arrow.echo = true
	game._input(arrow)
	check(view.stage == "orbit", "repeated right arrow cannot skip the finale landing")
	arrow.echo = false
	arrow.physical_keycode = KEY_LEFT
	game._input(arrow)
	check(view.stage == "dock", "left returns to the docking cinematic")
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
	check(game.screens.back() == "finale", "a tap of Escape does not skip the finale")
	view.advance(FlightReentry.SKIP_HOLD)
	check(game.screens == ["game", "results"] and game.ui.screen == "results" and game.finale == null,
		"holding Esc skips the finale to the campaign results")
	check(not game._result_record.has("landing"), "a skipped landing claims no verdict")
	check(game.ui.buttons.size() == 4 and game.ui.buttons[0].disabled
		and game.ui.buttons[1].text == "RETRY" and game.ui.buttons[3].text == "SAVE SHARE CARD"
		and game.ui.selected == 1,
		"final results offer the compact action group with Retry focused")

	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var portrait := GitHubPilot.amber_avatar(image)
	game.pilot.login = "NewsPilot"
	game.scores.avatars["newspilot"] = portrait
	game.progress.data.settings.color_scheme = "arcticradar"
	game._apply_color_scheme()
	game.ui.apply_display_settings(game.progress.data.settings)
	_finish_flight(game, last)
	check(game.screens == ["game", "finale"], "completing the final flight again replays its landing")
	view = game.finale
	view.set_process(false)
	view.set_physics_process(false)
	view.stage = "descent"
	var guard := 0
	while view.stage == "descent" and guard < 8000:
		var want := clampf(-0.02 * view.sim.offset - 0.05 * view.sim.drift, -0.14, 0.14) \
			* clampf(view.sim.altitude / 150.0, 0.0, 1.0)
		var error := want - view.sim.tilt - 0.45 * view.sim.spin
		game._key_changed(0, error < -0.002)
		game._key_changed(1, error > 0.002)
		view.tick(DT)
		view.advance(DT)
		guard += 1
	game._key_changed(0, false)
	game._key_changed(1, false)
	view.advance(FlightReentry.OUTCOME_MIN + 0.1)
	game._key_changed(1, true)
	check(game.screens.back() == "finale" and view.stage == "broadcast",
		"a successful campaign landing plays the broadcast before the results")
	check(view._broadcast.palette.id == "arcticradar" and display.settings.color_scheme == "arcticradar"
		and game.progress.data.settings.color_scheme == "arcticradar",
		"the successful broadcast uses the selected Arctic Radar theme")
	arrow.physical_keycode = KEY_LEFT
	game._input(arrow)
	check(view.stage == "outcome" and not view.sim.falling(), "rewinding the broadcast keeps the landing outcome")
	arrow.physical_keycode = KEY_RIGHT
	game._input(arrow)
	check(view.stage == "broadcast" and view._broadcast.palette.id == "arcticradar"
		and display.settings.color_scheme == "arcticradar",
		"forward navigation returns to the broadcast in the selected theme")
	var feature := view.find_child("NewsFeature", true, false) as PilotHelmet
	check(feature != null and feature.avatar == portrait, "the helmet displays the player's cached GitHub avatar")
	await process_frame
	if feature != null:
		var face := feature.find_child("PilotPortrait", true, false) as TextureRect
		check(face != null and face.visible and face.size.x > 100.0
			and feature.get_global_rect().encloses(face.get_global_rect()),
			"the avatar is visible at portrait size inside the helmet inset")
	view.advance(FlightReentry.OUTCOME_MIN + 0.1)
	game._key_changed(1, false)
	game._key_changed(1, true)
	check(game.screens == ["game", "results"] and game.ui.screen == "results",
		"a Shift press after the news opens the results without confirming a button")
	check(display.settings.color_scheme == game.progress.data.settings.color_scheme,
		"the results use the player's selected display theme")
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

func _test_new_unlock() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	var save_path := "user://new-unlock-test-%d.json" % Time.get_ticks_usec()
	game.progress.save_path = save_path
	root.add_child(display)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	check(game.audio.music.stream == preload("res://assets/audio/casualty-loop-3.wav"),
		"the main menu starts with the former map 03 song")
	game._start_intro()
	check(game.audio.music.stream == preload("res://assets/audio/casualty-loop-3.wav"),
		"the opening story uses the menu song")
	game._on_action("title", 0)
	game.progress.data.unlocked = Campaign.LEVEL_COUNT
	for index in range(Campaign.LEVEL_COUNT - 1):
		game.progress.data.records[str(index)] = {"layout_revision": Campaign.LAYOUT_REVISION}
	for first_completion: bool in [true, false]:
		game._launch(Campaign.LEVEL_COUNT - 1, false, 1982)
		game.world.state = FlightWorld.State.COMPLETE
		game._feedback({"type": "complete", "position": game.world.position})
		var view: FlightReentry = game.finale
		view.set_process(false)
		view.set_physics_process(false)
		check(view.themes_newly_unlocked == first_completion,
			"only the first campaign completion schedules an unlock notice")
		check(game.audio.music.stream == preload("res://assets/audio/casualty-loop-3.wav"),
			"the landing switches from flight music to the menu song")
		view.stage = "outcome"
		view.sim.state = ReentryDescent.State.CAUGHT
		view._continue_outcome()
		view.advance(FlightReentry.BROADCAST_SECONDS)
		if first_completion:
			check(view.stage == "theme_notice", "first completion announces themes after the news")
			view._acknowledge_theme_notice()
		check(game.screens.back() == "results", "the ending reaches results without a repeat notice")
	display.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)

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
		check(game.screens.back() == "finale" and view.stage == "broadcast",
			"a crashed cheat landing shows its closing news before returning to the title")
		check(view._broadcast.palette.id == before.settings.color_scheme
			and display.settings.color_scheme == before.settings.color_scheme and game.progress.data.settings == before.settings,
			"the crash broadcast uses the player's selected display theme")
		view.space_changed(true)
		check(game.screens == ["title"] and game.ui.screen == "title" and game.finale == null,
			"finishing the cheat finale returns safely to the title without fabricated flight results")
		check(display.settings.color_scheme == before.settings.color_scheme,
			"the title uses the player's selected display theme after the crash report")
		_type_code(display, "ROCKETMAN", false, true)
		check(game.screens.back() == "finale" and not game.audio._paused,
			"physical keycodes can start the cheat again with audio resumed")
		var escape := InputEventKey.new()
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		var repeated_view: FlightReentry = game.finale
		display._input(escape)
		repeated_view.advance(FlightReentry.SKIP_HOLD)
		check(game.screens == ["title"] and game.ui.screen == "title" and game.finale == null,
			"holding Esc safely exits a repeat cheat finale to the title")
	check(game.progress.data == before and game._score_context.is_empty() and game._score_submission_id.is_empty(),
		"ROCKETMAN changes no progress, settings, records, or online submissions")
	display.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
