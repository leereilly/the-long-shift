extends SceneTree

# Presentation systems added by the festival build. None of them may alter a flight.

const Messages = preload("res://scripts/crash_messages.gd")
const DT := 1.0 / 120.0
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
	_test_style()
	_test_teslop()
	_test_art()
	_test_messages()
	_test_style_record()
	print("Festival tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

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
	var fired := false
	for tap in range(4):
		fired = os.shift_tapped(0) or fired
		os.update(0.1, false, false)
	check(not fired, "four quick taps do not raise the sticky-keys dialog")
	check(os.shift_tapped(0) and os.sticky > 0.0, "the fifth quick tap of one Shift key does")
	for tap in range(8):
		os.update(0.1, false, false)
		check(not os.shift_tapped(0), "the dialog cannot be re-triggered while it cools down")
	os = TeslopOS.new()
	fired = false
	for tap in range(12):
		fired = os.shift_tapped(tap % 2) or fired
		os.update(0.1, false, false)
	check(not fired, "alternating Shift keys never looks like sticky keys")
	os = TeslopOS.new()
	fired = false
	for tap in range(8):
		fired = os.shift_tapped(1) or fired
		os.update(0.6, false, false)
	check(not fired, "slow, deliberate taps do not trigger it either")

	os = TeslopOS.new()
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
