extends SceneTree

# Presentation systems added by the festival build. None of them may alter a flight.

const Messages = preload("res://scripts/crash_messages.gd")
const DT := 1.0 / 120.0
const DEPTH_KEYS := ["thrust_recoil", "turn_lean", "extruded_girders", "obstacle_relief", "distant_structures", "space_haze"]
var passed := 0
var failed := 0

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)

func _room() -> Dictionary:
	var level := Campaign.all()[0].duplicate(true)
	level.bounds = Rect2(-100000, -100000, 200000, 200000)
	level.start = Vector2.ZERO
	level.exit = Vector2(90000, 90000)
	for key: String in ["walls", "circles", "movers", "gravity", "hazards", "stars"]:
		level[key] = []
	level.stars = [Vector2(80000, 0), Vector2(80000, 100), Vector2(80000, 200)]
	return level

func _fly(world: FlightWorld, style: FlightStyle, ticks: int, left: bool, right: bool) -> void:
	for tick in range(ticks):
		world.step(DT, left, right)
		if style != null:
			style.observe(world, DT)
			for event: Dictionary in world.events:
				style.on_event(world, event)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_style()
	_test_teslop()
	_test_art()
	_test_roadster_bank()
	_test_depth_preferences()
	_test_depth_camera()
	_test_depth_menu()
	_test_messages()
	_test_style_record()
	print("Festival tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _test_depth_preferences() -> void:
	var store := FlightProgress.new()
	store.save_path = "user://festival-depth-test-%d.json" % Time.get_ticks_usec()
	for key: String in DEPTH_KEYS:
		check(store.data.settings.get(key) == true, key + " defaults to on")
		store.data.settings.erase(key)
	store.save()
	var loaded := FlightProgress.new()
	loaded.save_path = store.save_path
	loaded.load_save()
	for key: String in DEPTH_KEYS:
		check(loaded.data.settings.get(key) == true, "older saves gain enabled " + key)
		loaded.data.settings[key] = false
	loaded.save()
	store.load_save()
	for key: String in DEPTH_KEYS:
		check(store.data.settings.get(key) == false, key + " preserves an explicit saved off preference")
		var malformed := store.data.duplicate(true)
		malformed.settings[key] = 0.5
		check(not store._valid_save(malformed), key + " rejects non-boolean saves")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.save_path))

func _test_depth_camera() -> void:
	var settings := FlightProgress.default_settings()
	for key: String in DEPTH_KEYS:
		settings[key] = false
	var plain := FlightWorld.new()
	var decorated := FlightWorld.new()
	plain.reset(_room(), false, false, 7)
	decorated.reset(_room(), false, false, 7)
	var effect := FlightDepth.new()
	effect.ignition(0.0, settings)
	check(effect.recoil == Vector2.ZERO, "disabled recoil ignores ignition")
	for key: String in DEPTH_KEYS:
		settings[key] = true
	for phase: Array in [[80, true, true], [45, false, true], [30, false, false], [80, true, true]]:
		for tick in range(phase[0]):
			plain.step(DT, phase[1], phase[2])
			decorated.step(DT, phase[1], phase[2])
			for event: Dictionary in decorated.events:
				if event.type == "ignition":
					effect.ignition(decorated.angle, settings)
			effect.update(decorated, settings, DT)
	check(plain.position == decorated.position and plain.velocity == decorated.velocity
		and plain.angle == decorated.angle and plain.fuel == decorated.fuel and plain.ticks == decorated.ticks,
		"all six effects leave a fixed-seed two-key flight bit-for-bit unchanged")
	var results: Array[Vector3] = []
	decorated.turning = 1
	for fps in [30, 60, 144]:
		effect.reset()
		effect.ignition(PI * 0.5, settings)
		for frame in range(fps):
			effect.update(decorated, settings, 1.0 / fps)
		results.append(Vector3(effect.recoil.x, effect.recoil.y, effect.roll))
	check(results[0].is_equal_approx(results[1]) and results[1].is_equal_approx(results[2]),
		"recoil decay and turn lean match at 30, 60 and 144 FPS")
	check(effect.roll > 0.0 and effect.roll <= FlightDepth.MAX_ROLL,
		"right steering stays within half a degree of camera roll")
	decorated.turning = 0
	for frame in range(60):
		effect.update(decorated, settings, DT)
	check(absf(effect.roll) < 0.0001, "coasting or boosting eases the camera back upright")
	effect.ignition(0.0, settings)
	check(effect.recoil == Vector2(-3.5, 0), "ignition recoil opposes acceleration and is bounded")
	settings.reduced_motion = true
	effect.update(decorated, settings, DT)
	check(effect.roll == 0.0 and effect.recoil == Vector2.ZERO,
		"Reduced Motion clears camera effects without changing their saved switches")
	check(FlightDepth.relief_offset(Vector2(100, 0), Vector2.ZERO, settings)
		== FlightDepth.relief_offset(Vector2(100, 0), Vector2(500, 800), settings),
		"Reduced Motion keeps relief static despite camera travel")
	settings.reduced_motion = false
	check(FlightDepth.relief_offset(Vector2(100, 0), Vector2.ZERO, settings)
		!= FlightDepth.relief_offset(Vector2(100, 0), Vector2(500, 800), settings),
		"enabled relief follows camera position without touching obstacle coordinates")
	settings.thrust_recoil = false
	effect.apply_settings(settings)
	check(effect.recoil == Vector2.ZERO, "turning recoil off clears its current displacement")

func _test_depth_menu() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var game := display.get_node("Source/Game")
	game.progress.save_path = "user://festival-depth-menu-%d.json" % Time.get_ticks_usec()
	root.add_child(display)
	for key: String in DEPTH_KEYS:
		game.progress.data.settings[key] = false
	game._on_action("settings", 0)
	game._on_action("settings_category", FlightInterface.SettingsCategory.CAMERA)
	for i in range(DEPTH_KEYS.size()):
		game.ui.focus_setting("depth_setting", i)
		game._key_changed(1, true)
		game._key_changed(1, false)
		check(game.progress.data.settings[DEPTH_KEYS[i]]
			and game.ui.buttons[game.ui.selected].get_meta("setting_key", "") == DEPTH_KEYS[i]
			and game.ui.buttons[game.ui.selected].accessibility_name.contains(": ON."),
			"Right Shift enables " + DEPTH_KEYS[i] + " and retains focus")
		for j in range(DEPTH_KEYS.size()):
			check(game.progress.data.settings[DEPTH_KEYS[j]] == (j <= i), "depth switches remain independent")
	var saved := FlightProgress.new()
	saved.save_path = game.progress.save_path
	saved.load_save()
	for i in range(DEPTH_KEYS.size()):
		check(saved.data.settings[DEPTH_KEYS[i]], "settings menu persists " + DEPTH_KEYS[i])
		game.ui.focus_setting("depth_setting", i)
		game.ui.buttons[game.ui.selected].pressed.emit()
		check(not game.progress.data.settings[DEPTH_KEYS[i]], "mouse activation disables " + DEPTH_KEYS[i])
	game._on_action("back", 0)
	game._launch(0, false, 7)
	game.world.reset(_room())
	game.progress.data.settings.thrust_recoil = true
	game.progress.data.settings.turn_lean = true
	game._physics_process(DT)
	game._key_changed(0, true)
	game._key_changed(1, true)
	game._physics_process(DT)
	check(game.depth.recoil.is_equal_approx(-Vector2.from_angle(game.world.angle) * 3.5),
		"real two-key ignition triggers recoil through flight feedback")
	game._update_camera(DT)
	var first_recoil: Vector2 = game.depth.recoil
	game._physics_process(DT)
	check(game.depth.recoil == first_recoil, "sustained thrust does not repeat the ignition kick")
	game._key_changed(0, false)
	game._physics_process(DT)
	game._update_camera(DT)
	check(game.depth.roll > 0.0, "real Right Shift steering drives camera turn lean")
	game.world.level.bounds = Rect2(0, 0, 4000, 3000)
	for side in [-1, 1]:
		game.depth.roll = side * FlightDepth.MAX_ROLL
		for heading in [0.0, PI * 0.5, PI, PI * 1.5]:
			game.depth.ignition(heading, game.progress.data.settings)
			for corner: Vector2 in [Vector2.ZERO, Vector2(4000, 0), Vector2(0, 3000), Vector2(4000, 3000)]:
				game.camera_center = game._clamp_camera(corner, game.zoom)
				var inverse: Transform2D = game._world_draw_transform().affine_inverse()
				var contained := true
				for pixel: Vector2 in [Vector2.ZERO, Vector2(1440, 0), Vector2(0, 900), Vector2(1440, 900)]:
					contained = contained and game.world.level.bounds.grow(0.01).has_point(inverse * pixel)
				check(contained, "camera roll/recoil stay inside course bounds at every corner")
	game.world.turning = 1
	game._update_camera(DT)
	var paused_roll: float = game.depth.roll
	var paused_recoil: Vector2 = game.depth.recoil
	game._on_action("pause", 0)
	game._process(DT)
	check(game.depth.roll == paused_roll and game.depth.recoil == paused_recoil,
		"pause freezes optional camera movement")
	game._on_action("settings", 0)
	game._change_setting(3)
	check(game.depth.roll == 0.0 and game.depth.recoil == Vector2.ZERO,
		"Reduced Motion takes effect immediately while paused in Settings")
	for screen: String in ["title", "settings", "pause", "levels", "credits", "exit"]:
		game._on_action(screen, 0)
		var has_mark := false
		for label: Node in game.ui.root.find_children("*", "Label", true, false):
			has_mark = has_mark or label.text == "SH / FLIGHT SYSTEMS"
		check(not has_mark, screen + " has no top-left system label")
	game._launch(0, false, 7)
	check(game.depth.roll == 0.0 and game.depth.recoil == Vector2.ZERO, "launch/retry resets optional camera offsets")
	game._on_action("settings", 0)
	game._on_action("audio", 0)
	check(not game.ui.audio_setting_keys.has("audio_quality"), "the mixer no longer exposes the quality/sample-rate setting")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.progress.save_path))
	display.free()

func _test_roadster_bank() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var game := display.get_node("Source/Game")
	game.progress.save_path = "user://festival-bank-test-%d.json" % Time.get_ticks_usec()
	root.add_child(display)
	game.progress.data.settings.reduced_motion = false
	game._launch(0, false, 0)
	game.world.reset(_room())
	game._physics_process(DT)
	game._key_changed(0, true)
	game._physics_process(DT)
	check(game._roadster_bank < 0.0 and game._roadster_bank > -VectorArt.MAX_BANK,
		"Left Shift eases the Roadster into a bank")
	game._key_changed(0, false)
	game._key_changed(1, true)
	for i in range(36):
		game._physics_process(DT)
	check(game._roadster_bank > 0.35 and game._roadster_bank <= VectorArt.MAX_BANK,
		"Right Shift eases the Roadster into the opposite bank")
	game._key_changed(1, false)
	for i in range(36):
		game._physics_process(DT)
	check(absf(game._roadster_bank) < 0.01, "releasing Shift levels the Roadster")
	game._key_changed(1, true)
	for i in range(12):
		game._physics_process(DT)
	var before_boost: float = game._roadster_bank
	game._key_changed(0, true)
	game._physics_process(DT)
	check(game.world.thrusting and game._roadster_bank > 0.0 and game._roadster_bank < before_boost,
		"both Shifts engage thrust while the bank eases toward level")
	game.progress.data.settings.reduced_motion = true
	game._key_changed(0, false)
	game._physics_process(DT)
	check(game.world.turning == 1 and game._roadster_bank == 0.0,
		"reduced motion keeps the Roadster level while Shift still steers")
	display.free()

func _test_style() -> void:
	# The same inputs with and without the observer produce the same flight.
	var plain := FlightWorld.new()
	var watched := FlightWorld.new()
	var style := FlightStyle.new()
	plain.reset(Campaign.all()[0], false, false, 7)
	watched.reset(Campaign.all()[0], false, false, 7)
	for phase: Array in [[240, true, true], [60, false, true], [200, true, true], [90, true, false], [120, false, false]]:
		_fly(plain, null, phase[0], phase[1], phase[2])
		_fly(watched, style, phase[0], phase[1], phase[2])
	check(plain.position == watched.position and plain.velocity == watched.velocity and plain.angle == watched.angle
		and plain.ticks == watched.ticks and plain.fuel == watched.fuel and plain.state == watched.state,
		"observing style leaves position, velocity, heading, ticks, fuel and state identical")

	var world := FlightWorld.new()
	world.reset(_room())
	style.reset()
	_fly(world, style, 200, true, true)
	check(not style.drifting and not style.tally.has("DRIFT"), "flying nose-first earns no drift")
	world.angle = PI * 0.5
	check(FlightStyle.sideways(world), "a nose 90 degrees off the direction of travel counts as sideways")
	_fly(world, style, 180, false, false)
	check(style.drifting, "a sustained sideways coast is a live drift")
	world.angle = world.velocity.angle()
	_fly(world, style, 2, false, false)
	check(style.tally.has("DRIFT") and style.total > 0.0 and not style.drifting,
		"straightening after 1.5 s banks one DRIFT award: %s" % [style.tally])

	world.reset(_room())
	style.reset()
	_fly(world, style, 200, true, true)
	world.angle = PI * 0.5
	_fly(world, style, 150, true, true)
	world.angle = world.velocity.angle()
	_fly(world, style, 2, false, false)
	check(style.tally.has("POWERSLIDE"), "thrusting through a drift upgrades it to a powerslide: %s" % [style.tally])

	world.reset(_room())
	style.reset()
	_fly(world, style, ceili(TAU / FlightWorld.TURN_SPEED / DT) + 4, true, false)
	check(style.donuts == 1 and style.tally.has("DONUT"), "one full unpowered turn is a donut")
	_fly(world, style, 30, false, true)
	_fly(world, style, ceili(TAU / FlightWorld.TURN_SPEED / DT) - 40, true, false)
	check(style.donuts == 1, "changing direction restarts the spin instead of finishing a donut")

	style.reset()
	for index in range(4):
		style.on_event(world, {"type": "near", "position": Vector2.ZERO})
	check(style.tally.keys() == FlightStyle.NEAR_NAMES, "chained near misses escalate through every name in order")

	style.reset()
	check(style.grade().letter == "D", "an uneventful flight grades D")
	style.total = 400.0
	check(style.grade().letter == "B", "400 style reaches B")
	style.total = 5000.0
	check(style.grade().letter == "S" and style.summary().points == 5000, "the top grade is S")

func _test_teslop() -> void:
	var os := TeslopOS.new()
	os.begin_level("a")
	os.update(9.0, true, false)
	check(not os.hazard_lights() and not os.busy(), "nine idle seconds on the pad stay quiet")
	os.update(1.5, true, false)
	check(os.hazard_lights() and os.message == TeslopOS.IDLE[0][1], "ten idle seconds start the hazards and commentary")
	os.update(0.1, false, false)
	check(not os.hazard_lights(), "launching cancels the hazard lights")

	os = TeslopOS.new()
	os.begin_level("a")
	var screens := 0
	for wreck in range(30):
		if os.crashed(1000000 + wreck):
			screens += 1
			check(os.session_deaths == 13, "the driver fault belongs to the thirteenth wreck")
	check(screens == 1, "the driver fault appears exactly once per session")
	check(os.level_deaths == 30, "retries on one flight keep counting")
	os.begin_level("b")
	check(os.level_deaths == 0 and os.session_deaths == 30, "a different flight resets only the per-flight count")
	os = TeslopOS.new()
	os.crashed(25)
	check(os.message == TeslopOS.DEATH_MILESTONES[25], "lifetime wreck milestones are announced")
	for line: String in TeslopOS.ADS:
		check(line.length() <= 88, "ticker line fits two rows: " + line)
	os = TeslopOS.new()
	os.update(49.0, false, true)
	check(not os.busy(), "service announcements wait for a long calm coast")
	os.update(40.0, false, true)
	check(os.busy() and TeslopOS.ADS.has(os.message), "and then arrive")

func _test_art() -> void:
	for key in range(200):
		var rock := VectorArt._rock(key)
		var inside := true
		for point: Vector2 in rock.outline:
			inside = inside and point.length() <= 1.0001 and point.length() >= 0.85
		check(inside, "asteroid silhouette %d never leaves its lethal circle" % key)
	check(VectorArt._rock(3).outline != VectorArt._rock(4).outline, "different seeds give different rocks")
	check(VectorArt.nozzles(Vector2.ZERO, 0.0)[0].x < -FlightWorld.RADIUS, "boosters sit behind the car")
	var left := VectorArt.roadster_plane(Vector2.ZERO, 0.0, 1.0, -VectorArt.MAX_BANK, VectorArt.DECK_HEIGHT)
	var right := VectorArt.roadster_plane(Vector2.ZERO, 0.0, 1.0, VectorArt.MAX_BANK, VectorArt.DECK_HEIGHT)
	check(left.origin.y < -2.0 and is_equal_approx(-left.origin.y, right.origin.y),
		"opposite banks project the raised deck to opposite sides of the wheel plane")
	var font := VectorFont.font()
	check(font == VectorFont.font(), "the typeface is built once and shared")
	for code in range(33, 127):
		check(font.has_char(code), "typeface defines ASCII %d (%s)" % [code, char(code)])
	check(font.get_string_size("shift", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		< font.get_string_size("SHIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x,
		"lowercase renders as narrower small capitals")
	check(is_equal_approx(font.get_string_size("1111", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x,
		font.get_string_size("8888", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x), "digits are tabular so timers do not jitter")
	check(font.get_string_size("Your package has been delivered in several convenient locations.",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x < 1120.0, "the longest crash quip still fits the notice area")

func _test_messages() -> void:
	var messages = Messages.new()
	var event := {"reason": "HULL BREACH", "impact_speed": 300.0, "obstacle_kind": "wall"}
	var headline: String = messages.catalog.high_speed_wall[0]
	check(messages.select(event) == headline, "the first crash of a kind uses its headline quip")
	var previous := headline
	var varied := false
	for attempt in range(12):
		var next: String = messages.select(event)
		check(next != previous and messages.catalog.high_speed_wall.has(next), "later quips rotate without repeating")
		varied = varied or next != headline
		previous = next
	check(varied, "alternatives are actually used")
	messages.clear_history()
	check(messages.select(event) == headline, "a new launch starts from the headline again")

func _test_style_record() -> void:
	var progress := FlightProgress.new()
	progress.save_path = "user://festival-test-%d.json" % Time.get_ticks_usec()
	check(progress.record_style(2, 300) == 300, "the first style total is the best")
	check(progress.record_style(2, 120) == 300, "a weaker flight keeps the earlier best")
	check(progress.record_style(2, 900) == 900 and int(progress.data.style["2"]) == 900, "a better flight replaces it")
	var reloaded := FlightProgress.new()
	reloaded.save_path = progress.save_path
	reloaded.load_save()
	check(reloaded.error_message.is_empty() and int(reloaded.data.get("style", {}).get("2", 0)) == 900,
		"style bests survive a save and load")
	DirAccess.remove_absolute(progress.save_path)
