extends SceneTree

const DT := 1.0 / 120.0
var passed := 0
var failed := 0
var temporary_save := "user://shift-test-%d.json" % Time.get_ticks_usec()

class StubExitGame extends "res://scripts/main.gd":
	var exit_requests := 0

	func _close_cabinet() -> void:
		exit_requests += 1

class StubPilot extends GitHubPilot:
	var requested_username := ""
	var requested_avatar := 0
	var request_error := OK

	func _request_profile(username: String) -> Error:
		requested_username = username
		return request_error

	func _request_avatar(user_id: int) -> Error:
		requested_avatar = user_id
		return OK

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)

func _room() -> Dictionary:
	var level := Campaign.endless_level()
	level.bounds = Rect2(0, 0, 20000, 20000)
	level.start = Vector2(5000, 5000)
	level.exit = Vector2(19000, 19000)
	return level

func _run() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	_test_flight()
	_test_breath_rescue()
	_test_collision_and_gravity()
	_test_required_stars_and_orbits()
	_test_cargo_and_checkpoints()
	_test_saves()
	_test_medal_progression()
	_test_hdr_style_migration()
	_test_all_stars_ghost_saves()
	_test_mastery_and_courses()
	_test_crt_profile()
	_test_audio()
	await _test_startup()
	await _test_campaign_prompt()
	_test_endless()
	_test_campaign_hazards()
	_test_progression_encounters()
	_test_flow_routes()
	_test_flow_records()
	await _test_open_flight_log()
	await _test_campaign_access()
	_test_spiral_route()
	_test_procedural_course()
	_test_campaign()
	_test_opening_routes()
	await _test_interface_and_focus()
	await _test_exit_confirmation()
	await _test_campaign_story_flow()
	if FileAccess.file_exists(temporary_save):
		DirAccess.remove_absolute(temporary_save)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _breath_room() -> FlightWorld:
	var level := _room()
	level.exit = level.start + Vector2(80, 0)
	level.stars = [level.start, level.start, level.start]
	var w := FlightWorld.new()
	w.reset(level)
	w.stars_taken.fill(true)
	w.fuel = 0
	return w

func _test_breath_rescue() -> void:
	var approach := FlightWorld.new()
	approach.reset(Campaign.all()[1])
	approach.stars_taken.fill(true)
	approach.position = approach.level.exit - Vector2(91, 0)
	approach.velocity = Vector2(30, 0)
	approach.fuel = 0.001
	approach.step(DT, true, true)
	check(approach.fuel == 0 and not approach.breath.triggered,
		"flight 02 can run dry just outside the rescue distance")
	for tick in range(12):
		approach.step(DT, false, false)
		if approach.breath.state == BreathRescue.State.OFFER:
			break
	check(approach.breath.state == BreathRescue.State.OFFER \
		and approach.events.any(func(event: Dictionary) -> bool: return event.type == "breath_offer"),
		"flight 02 offers the microphone when an empty-fuel ship coasts into exit range")
	var far := _breath_room()
	far.position.x -= 500
	far.step(DT, false, false)
	check(not far.breath.triggered, "empty fuel far from the exit cannot request a microphone")
	for tick in range(601):
		far.step(DT, false, false)
	check(far.state == FlightWorld.State.DEAD, "far empty-fuel flight retains its normal finishing coast and death")
	var locked := _breath_room()
	locked.stars_taken[0] = false
	locked.step(DT, false, false)
	check(not locked.breath.triggered, "missing required stars keeps the microphone Easter egg locked")
	var cargo := _breath_room()
	cargo.cargo_delivered = false
	cargo.step(DT, false, false)
	check(not cargo.breath.triggered, "undelivered cargo cannot unlock emergency propulsion")
	var w := _breath_room()
	w.step(DT, false, false)
	check(w.breath.state == BreathRescue.State.OFFER and w.breath.triggered,
		"empty fuel within three ship lengths of an unlocked exit offers one last chance")
	for tick in range(1800):
		w.step(DT, false, false)
	check(w.ticks == 0 and w.breath.remaining == 0, "permission and calibration waits consume neither countdown nor flight ticks")
	check(w.breath.request() and not w.breath.request(), "one attempt cannot request the microphone twice")
	w.breath.activate()
	check(w.breath.remaining == 10, "the full ten seconds begin only when the microphone is calibrated")
	w.angle = PI * 0.5
	w.breath.strength = 0.5
	w.step(DT, true, true)
	check(w.velocity.y > 0 and absf(w.velocity.x) < 0.001 and w.fuel == 0 and not w.thrusting,
		"breath pushes along the nose without restoring fuel or regular thrust")
	w.fuel = 8.0
	w.step(DT, true, true)
	check(not w.thrusting and w.fuel == 8.0,
		"salvage fuel cannot restore normal thrust during the emergency challenge")
	var timeout := _breath_room()
	timeout.step(DT, false, false)
	timeout.breath.request()
	timeout.breath.activate()
	for tick in range(1201):
		timeout.step(DT, false, false)
	check(timeout.state == FlightWorld.State.DEAD and timeout.breath.remaining == 0,
		"a silent microphone challenge ends after ten seconds without extending the timer")
	var denied := _breath_room()
	denied.step(DT, false, false)
	denied.breath.fail("Permission denied.")
	denied.step(DT, false, false)
	check(denied.state == FlightWorld.State.DEAD, "denied or lost microphones return to normal death")
	var hit := _breath_room()
	hit.step(DT, false, false)
	hit.breath.request()
	hit.breath.activate()
	hit.level.walls.append(Rect2(hit.position + Vector2(12, -50), Vector2(20, 100)))
	hit.breath.strength = 1
	for tick in range(120):
		hit.step(DT, false, false)
	check(hit.state == FlightWorld.State.DEAD, "breath propulsion still collides with normal wall geometry")
	var win := _breath_room()
	win.step(DT, false, false)
	win.breath.request()
	win.breath.activate()
	win.breath.strength = 1
	for tick in range(240):
		win.step(DT, false, false)
	check(win.state == FlightWorld.State.COMPLETE and win.breath.state == BreathRescue.State.WON \
		and win.points == FlightWorld.campaign_score(win.ticks),
		"a breath finish uses ordinary completion and time scoring with a special victory flag")
	win.reset(_room())
	check(not win.breath.triggered and win.breath.state == BreathRescue.State.IDLE,
		"retry resets the last-chance trigger without leaving an active challenge")
	var detector := BreathDetector.new()
	for frame in range(60):
		detector.feed({"rms": 0.005, "tonality": 0.1, "low_ratio": 0.3}, 1.0 / 60)
	for frame in range(60):
		detector.feed({"rms": 0.15, "tonality": 0.95, "low_ratio": 0.3}, 1.0 / 60)
	check(detector.ready and detector.strength < 0.001, "calibration rejects sustained tonal speech or music above the noise floor")
	detector.feed({"rms": 0.15, "tonality": 0.1, "low_ratio": 0.3}, 0.05)
	check(detector.strength < 0.001, "brief broadband noises cannot propel the ship")
	for frame in range(60):
		detector.feed({"rms": 0.15, "tonality": 0.1, "low_ratio": 0.3}, 1.0 / 60)
	check(detector.strength > 0.9, "sustained broadband blowing produces smoothed emergency propulsion")
	var microphone := BreathMicrophone.new()
	var silent := PackedVector2Array()
	silent.resize(2048)
	silent.fill(Vector2.ZERO)
	check(microphone._native_sample(silent, 60).status == "requesting",
		"silent native output-bus buffers cannot start calibration before permission is confirmed")
	microphone.elapsed = 61
	check(microphone._native_sample(silent, 60).status == "error",
		"native permission denial or unavailable input times out gracefully")
	var signal_frames := silent.duplicate()
	for index in range(signal_frames.size()):
		signal_frames[index] = Vector2.ONE * sin(index * 0.03) * 0.02
	check(microphone._native_sample(signal_frames, 60).status == "live",
		"real nonzero native input makes capture available for calibration")
	microphone.sample_wait = 0.8
	check(microphone._native_sample(silent, 60).status == "error",
		"lost or muted native input cannot retain stale breath propulsion")
	microphone.free()

func _test_all_stars_ghost_saves() -> void:
	var store := FlightProgress.new()
	store.save_path = temporary_save + "-ghosts"
	var w := FlightWorld.new()
	w.reset(Campaign.all()[0])
	w.state = FlightWorld.State.COMPLETE
	w.elapsed = 10.0
	w.trajectory = [[0.05, 100.0, 500.0, 0.0]]
	store.finish(0, w)
	check(store.data.records["0"].get("all_stars_ghost", []).is_empty()
		and not store.data.records["0"].has("ghost"),
		"a star-skipping fastest run cannot create any ghost")
	w.elapsed = 15.0
	w.stars_taken.fill(true)
	w.trajectory = [[0.05, 200.0, 500.0, 0.0]]
	var result := store.finish(0, w)
	var loaded := FlightProgress.new()
	loaded.save_path = store.save_path
	loaded.load_save()
	var record: Dictionary = loaded.data.records["0"]
	check(float(record.get("all_stars_time", 0)) == 15.0
		and record.get("all_stars_ghost", []) == w.trajectory and not record.has("ghost")
		and result.get("new_all_stars_best", false) and not result.new_best,
		"first all-stars ghost persists and is announced even with a faster star-skipping time")
	w.elapsed = 8.0
	w.stars_taken.fill(false)
	w.trajectory = [[0.05, 300.0, 500.0, 0.0]]
	loaded.finish(0, w)
	w.elapsed = 12.0
	w.stars_taken.fill(true)
	w.trajectory = [[0.05, 400.0, 500.0, 0.0]]
	loaded.finish(0, w)
	record = loaded.data.records["0"]
	check(record.time == 8.0 and not record.has("ghost")
		and record.get("all_stars_time", 0) == 12.0
		and record.get("all_stars_ghost", []) == w.trajectory,
		"only a faster all-stars finish replaces the single ghost")
	var retained := record.duplicate(true)
	for elapsed: float in [12.0, 18.0]:
		w.elapsed = elapsed
		w.trajectory = [[0.05, 999.0, 500.0, 0.0]]
		loaded.finish(0, w)
	w.elapsed = 1.0
	w.practice = true
	loaded.finish(0, w)
	w.practice = false
	w.state = FlightWorld.State.DEAD
	loaded.finish(0, w)
	w.state = FlightWorld.State.COMPLETE
	w.endless = true
	loaded.finish(0, w)
	check(loaded.data.records["0"] == retained,
		"ties, slower runs, practice, deaths and endless cannot replace the all-stars ghost")
	w.endless = false
	w.elapsed = 6.0
	loaded.finish(0, w)
	record = loaded.data.records["0"]
	check(record.time == 6.0 and record.get("all_stars_time", 0) == 6.0
		and record.get("all_stars_ghost", []) == w.trajectory and not record.has("ghost"),
		"a fastest all-stars run still stores only one replay")
	var dual := loaded.data.duplicate(true)
	dual.records["0"]["ghost"] = [[0.05, 123.0, 500.0, 0.0]]
	var file := FileAccess.open(store.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(dual))
	file.close()
	loaded.load_save()
	check(not loaded.data.records["0"].has("ghost")
		and loaded.data.records["0"].all_stars_ghost == w.trajectory,
		"loading a dual-ghost save removes the fastest-only replay and retains all-stars")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.save_path))
	check(not saved.records["0"].has("ghost"), "ghost migration also removes the obsolete replay on disk")
	var legacy := loaded.data.duplicate(true)
	legacy.records["0"].erase("all_stars_time")
	legacy.records["0"].erase("all_stars_ghost")
	legacy.records["0"]["ghost"] = [[0.05, 123.0, 500.0, 0.0]]
	check(loaded._valid_save(legacy), "legacy fastest-only saves remain valid")
	file = FileAccess.open(store.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	loaded.load_save()
	check(not loaded.data.records["0"].has("ghost")
		and loaded.data.records["0"].get("all_stars_ghost", []).is_empty()
		and loaded.data.records["0"].time == 6.0 and loaded.data.records["0"].stars == 3,
		"legacy independent time and star records cannot qualify an unproven all-stars replay")
	for invalid: Variant in [-1, "fast", INF]:
		var malformed := loaded.data.duplicate(true)
		malformed.records["0"]["all_stars_time"] = invalid
		check(not loaded._valid_save(malformed), "invalid all-stars time rejected: %s" % invalid)
	for invalid: Variant in ["broken", [[0.05, 1, 2]], [[0.05, 1, 2, INF]]]:
		var malformed := loaded.data.duplicate(true)
		malformed.records["0"]["all_stars_ghost"] = invalid
		check(not loaded._valid_save(malformed), "malformed all-stars trajectory rejected")
	DirAccess.remove_absolute(store.save_path)

func _test_flight() -> void:
	var w := FlightWorld.new()
	w.reset(_room())
	for i in range(120):
		w.step(DT, true, true)
	check(w.velocity.x > 290 and absf(w.angle) < 0.001, "both physical inputs thrust without turning")
	check(w.thrust_activations == 1, "held thrust counts as one ignition")
	var before := w.velocity
	w.step(DT, true, false)
	check(w.angle < 0 and not w.thrusting, "release right immediately switches to left rotation")
	check(w.velocity.distance_to(before) < 1, "rotation preserves momentum")
	var previous_angle := w.angle
	w.step(DT, false, true)
	check(w.angle > previous_angle and not w.thrusting, "release left immediately switches to right rotation")
	var coast_speed := w.velocity.length()
	for i in range(120):
		w.step(DT, false, false)
	check(w.velocity.length() > coast_speed * 0.96, "drag is subtle during coasting")
	for i in range(126):
		w.step(DT, false, true)
	for i in range(90):
		w.step(DT, true, true)
	check(w.velocity.x < 70.0, "180-degree counter-thrust brakes without steering assistance")
	check(w.fuel < 100 and w.thrust_activations == 2, "fuel and ignition stats track actual thrust")
	var a := FlightWorld.new()
	var b := FlightWorld.new()
	a.reset(_room())
	b.reset(_room())
	for i in range(900):
		var left := i % 200 < 130
		var right := i % 260 < 190
		a.step(DT, left, right)
		b.step(DT, left, right)
	check(a.position == b.position and a.velocity == b.velocity, "identical fixed-step inputs are deterministic")
	w.reset(_room())
	w.fuel = 0
	for i in range(590):
		w.step(DT, true, true)
	check(w.state == FlightWorld.State.FLYING and not w.thrusting, "empty fuel allows a five-second finishing coast")
	for i in range(20):
		w.step(DT, true, true)
	check(w.state == FlightWorld.State.DEAD, "stranded empty-fuel attempts retry instead of soft-locking")
	w.reset(_room(), true)
	for i in range(2400):
		w.step(DT, true, true)
	check(w.fuel == 100 and w.state == FlightWorld.State.FLYING, "practice has unlimited fuel")

func _test_collision_and_gravity() -> void:
	var w := FlightWorld.new()
	var l := _room()
	l.walls = [Rect2(5100, 4800, 1, 400)]
	w.reset(l)
	w.velocity = Vector2(440, 0)
	w.step(0.5, false, false)
	check(w.state == FlightWorld.State.DEAD and w.position.x < 5100, "swept substeps cannot tunnel through a one-pixel wall")
	l = _room()
	l.gravity = [{"position": Vector2(5500, 5000), "strength": 1800000.0, "range": 1000.0}]
	w.reset(l)
	for i in range(120):
		w.step(DT, false, false)
	check(w.velocity.x > 5.0 and absf(w.velocity.y) < 0.01, "gravity accelerates toward its well")
	l.movers = [{"kind": "rotate", "position": Vector2(5000, 5000), "length": 300.0, "speed": 1.0, "width": 8.0}]
	w.reset(l)
	check(w.clearance(Vector2(5100, 5000), 11, 0) < 0, "rotating-bar collision includes its entire segment")
	check(w.clearance(Vector2(5100, 5000), 11, PI / 2) > 60, "rotating-bar collision follows simulation time")
	check(FlightWorld.rect_distance(Vector2(5, 5), Rect2(0, 0, 10, 10)) == -5, "wall signed distance is negative inside geometry")

func _test_required_stars_and_orbits() -> void:
	var levels := Campaign.all()
	check(levels[0].stars[2].y != levels[0].stars[0].y
		and levels[0].exit.y != levels[0].stars[0].y,
		"first flight offsets its third star and exit from the first two stars")
	for index in range(levels.size()):
		var level: Dictionary = levels[index]
		for section: Dictionary in level.get("sections", []):
			check(not str(section.label).contains("RECOVERY / COAST")
				and not str(section.label).contains("SHORTCUT")
				and not str(section.label).contains("TIMED"),
				"flight %02d omits the removed recovery and shortcut labels" % (index + 1))
		for practice: bool in [false, true]:
			for count in [0, 2, 3]:
				var w := FlightWorld.new()
				w.reset(level, practice)
				w.position = w.level.exit
				w.cargo_delivered = true
				for star in range(count):
					w.stars_taken[star] = true
				w.step(DT, false, false)
				check(w.state == (FlightWorld.State.COMPLETE if count == 3 else FlightWorld.State.FLYING),
					"flight %02d requires three stars before exiting (practice=%s stars=%d)" % [
						index + 1, practice, count])
	var orbit_world := FlightWorld.new()
	orbit_world.reset(levels[8])
	var moved := false
	for index in range(orbit_world.level.stars.size()):
		var initial := orbit_world.star_position(index, 0.0)
		var later := orbit_world.star_position(index, 20.0)
		if initial.distance_to(later) > 10:
			moved = true
			orbit_world.elapsed = 20.0 - DT
			orbit_world.position = later
			orbit_world.step(DT, false, false)
			check(orbit_world.stars_taken[index], "moving stars are collected at their current orbital position")
	check(moved, "level nine stars slowly orbit their gravity wells")
	for level: Dictionary in levels:
		orbit_world.reset(level)
		for index: int in level.get("star_orbits", {}):
			var orbit: Dictionary = level.star_orbits[index]
			var radius: float = orbit.offset.length()
			var safe := true
			for phase in range(72):
				var time := TAU * phase / (72 * absf(float(orbit.speed)))
				var point := orbit_world.star_position(index, time)
				safe = safe and is_equal_approx(point.distance_to(orbit.center), radius)
				safe = safe and orbit_world.clearance(point, FlightWorld.RADIUS, time, false) > 0
			check(safe and radius * absf(float(orbit.speed)) < 25,
				"%s orbital stars stay slow, maintain their radius, and remain reachable for a full revolution" % level.name)
	orbit_world.reset(levels[8], true)
	orbit_world.level.checkpoints = [orbit_world.position]
	orbit_world.step(DT, false, false)
	var saved_position := orbit_world.star_position(1)
	orbit_world.elapsed += 100
	orbit_world.state = FlightWorld.State.DEAD
	orbit_world.respawn_checkpoint()
	check(orbit_world.star_position(1).is_equal_approx(saved_position),
		"practice checkpoints restore orbital phase with the simulation clock")

func _test_cargo_and_checkpoints() -> void:
	var l := _room()
	l.stars = [Vector2(5400, 5000), Vector2(5500, 5000), Vector2(5600, 5000)]
	l.cargo = Vector2(5035, 5000)
	l.delivery = Vector2(5200, 5000)
	var w := FlightWorld.new()
	w.reset(l)
	w.step(DT, false, false)
	check(w.cargo_attached, "tractor beam attaches automatically within pickup radius")
	w.position = Vector2(5230, 5000)
	w.cargo_position = Vector2(5200, 5000)
	w.cargo_velocity = Vector2.ZERO
	w.step(DT, false, false)
	check(w.cargo_delivered and not w.cargo_attached, "cargo delivers automatically at low speed")
	w.reset(l)
	w.cargo_attached = true
	w.cargo_position = Vector2(4960, 5000)
	w.level.walls = [Rect2(4940, 4980, 30, 40)]
	w.step(DT, false, false)
	check(w.state == FlightWorld.State.DEAD, "cargo hazard collision destroys the attempt")
	w.reset(l)
	w.position = l.exit
	w.stars_taken.fill(true)
	w.step(DT, false, false)
	check(w.state == FlightWorld.State.FLYING, "three collected stars do not bypass cargo delivery")
	w.cargo_delivered = true
	w.step(DT, false, false)
	check(w.state == FlightWorld.State.COMPLETE, "cargo exits open after both delivery and three stars")
	l = _room()
	l.precision = true
	l.stars = [Vector2(5100, 5000), Vector2(5200, 5000), Vector2(5300, 5000)]
	w.reset(l)
	w.stars_taken.fill(true)
	w.position = l.exit
	w.velocity = Vector2(200, 0)
	w.step(DT, false, false)
	check(w.state == FlightWorld.State.FLYING, "precision exit rejects excessive speed")
	w.velocity = Vector2.ZERO
	w.step(DT, false, false)
	check(w.state == FlightWorld.State.COMPLETE, "precision exit accepts safe arrival")
	l = _room()
	l.stars = [Vector2(5000, 5000)]
	l.checkpoints = [Vector2(5010, 5000)]
	w.reset(l, true)
	w.step(DT, false, false)
	check(w.checkpoint == 0 and w.collected_count() == 1, "practice checkpoint snapshots collected stars")
	w.position = Vector2(7000, 7000)
	w.state = FlightWorld.State.DEAD
	w.respawn_checkpoint()
	check(w.position.distance_to(l.start) < 20 and w.velocity == Vector2.ZERO and w.collected_count() == 1,
		"checkpoint respawn restores a consistent safe snapshot")

func _test_saves() -> void:
	var store := FlightProgress.new()
	store.save_path = temporary_save
	var w := FlightWorld.new()
	w.reset(Campaign.all()[0])
	w.elapsed = 12.0
	w.ticks = 1440
	w.points = 2345
	w.thrust_activations = 4
	w.stars_taken = [true, true, true]
	w.state = FlightWorld.State.COMPLETE
	w.trajectory = [[0.05, 220.0, 500.0, 0.0]]
	store.finish(0, w)
	var loaded := FlightProgress.new()
	loaded.save_path = temporary_save
	loaded.load_save()
	check(int(loaded.data.unlocked) == 2 and int(loaded.data.records["0"].score) == 214561, "save survives a fresh instance")
	check(loaded.data.records["0"].all_stars_ghost.size() == 1, "compact all-stars ghost persists")
	var renamed := FlightProgress.new()
	renamed.save_path = temporary_save + "-renamed"
	renamed._load_save_file(temporary_save)
	var migrated := FlightProgress.new()
	migrated.save_path = renamed.save_path
	migrated.load_save()
	check(FileAccess.file_exists(temporary_save) and int(migrated.data.unlocked) == 2
		and migrated.data.records["0"].all_stars_ghost.size() == 1,
		"renaming the game copies existing progress without removing the original save")
	DirAccess.remove_absolute(renamed.save_path)
	w.elapsed = 20
	w.ticks = 2400
	w.points = 3000
	w.thrust_activations = 7
	w.stars_taken = [false, false, false]
	w.trajectory = []
	var result := loaded.finish(0, w)
	check(not result.new_best and float(loaded.data.records["0"].time) == 12.0, "slower run preserves fastest time and ghost")
	check(int(loaded.data.records["0"].score) == 214561 and int(loaded.data.records["0"].thrusts) == 4
		and int(loaded.data.records["0"].stars) == 3, "slower or star-skipping runs cannot replace a time-only score; other achievements persist")
	check(loaded.data.records["0"].medal == "GOLD" and loaded.data.records["0"].all_stars_ghost.size() == 1,
		"later runs cannot downgrade medals or erase fastest ghost")
	var malformed := loaded.data.duplicate(true)
	malformed.settings.music = "broken"
	check(not loaded._valid_save(malformed), "invalid save settings are rejected before use")
	malformed = loaded.data.duplicate(true)
	malformed.records["0"].all_stars_ghost = [["not", "a", "valid", "frame"]]
	check(not loaded._valid_save(malformed), "malformed ghost samples are rejected")
	var legacy := loaded.data.duplicate(true)
	legacy.erase("campaign_intro_seen")
	legacy.settings.erase("color_scheme")
	for key: String in ["burn_in", "scanlines", "motion_blur", "curvature"]:
		legacy.settings.erase(key)
	var legacy_file := FileAccess.open(temporary_save, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(legacy))
	legacy_file.close()
	loaded.load_save()
	check(loaded.data.get("campaign_intro_seen", false),
		"legacy saves with campaign records migrate without forcing the introduction again")
	var unseen := loaded.data.duplicate(true)
	unseen.erase("campaign_intro_seen")
	unseen.records = {}
	unseen.unlocked = 1
	check(loaded._valid_save(unseen), "legacy saves without an intro flag remain valid")
	for invalid: Variant in ["yes", 1, null]:
		var invalid_intro := loaded.data.duplicate(true)
		invalid_intro.campaign_intro_seen = invalid
		check(not loaded._valid_save(invalid_intro), "invalid intro flags are rejected: %s" % str(invalid))
	check(loaded.error_message.is_empty() and loaded.data.settings.has("curvature"),
		"older saves gain CRT settings without losing progress")
	check(loaded.data.settings.get("color_scheme") == "defaultamber",
		"v1 saves without a color scheme retain exact Default Amber")
	loaded.data.settings.color_scheme = "arcticradar"
	check(loaded.save(), "selected color scheme saves alongside existing progress")
	store.load_save()
	check(store.data.settings.get("color_scheme") == "arcticradar"
		and store.data.records == loaded.data.records, "a fresh instance restores the scheme without losing records")
	for invalid: Variant in ["unknown", "", 1, false, null]:
		malformed = loaded.data.duplicate(true)
		malformed.settings.color_scheme = invalid
		check(not loaded._valid_save(malformed), "invalid color schemes follow existing save rejection: %s" % str(invalid))
	loaded.data.settings.burn_in = 0.75
	loaded.data.settings.scanlines = 0.0
	loaded.data.settings.motion_blur = 0.5
	loaded.data.settings.curvature = 1.0
	loaded.save()
	store.load_save()
	check(store.data.settings == loaded.data.settings, "all CRT intensities survive a save round-trip")
	malformed = loaded.data.duplicate(true)
	malformed.settings.curvature = 1.25
	check(not loaded._valid_save(malformed), "out-of-range CRT intensities are rejected")
	legacy = loaded.data.duplicate(true)
	for key: String in CRTProfile.PARAMETERS:
		if key not in ["burn_in", "scanlines", "motion_blur", "curvature"]:
			legacy.settings.erase(key)
	legacy_file = FileAccess.open(temporary_save, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(legacy))
	legacy_file.close()
	loaded.load_save()
	check(loaded.data.settings.persistence_enabled and loaded.data.settings.curvature == 1.0
		and loaded.data.settings.burn_in == 0.75 and loaded.data.records == legacy.records,
		"legacy CRT preferences migrate without changing artwork preferences or flight records")
	loaded.data.settings.offset_x = -0.025
	loaded.data.settings.persistence_duration = 1.5
	loaded.data.settings.scan_density = 600.0
	loaded.data.settings.hdr_enabled = false
	loaded.data.settings.hdr_peak = 2.5
	loaded.data.settings.phosphor_brightness = 0.4
	loaded.save()
	store.load_save()
	check(store.data.settings == loaded.data.settings, "advanced CRT values survive a save round-trip")
	for bad: Dictionary in [{"persistence_duration": 0.0}, {"offset_x": -0.2},
		{"ghost_samples": 1.5}, {"roll_direction": 0}, {"glow_enabled": 1}, {"noise_intensity": INF},
		{"hdr_enabled": 1}, {"hdr_peak": 0.5}, {"hdr_peak": INF}, {"phosphor_brightness": 1.1},
		{"hdr_thrusters": 1}, {"hdr_collisions": "yes"}]:
		malformed = loaded.data.duplicate(true)
		malformed.settings.merge(bad, true)
		check(not loaded._valid_save(malformed), "invalid advanced CRT settings are rejected: %s" % bad)

func _test_medal_progression() -> void:
	var store := FlightProgress.new()
	store.save_path = temporary_save + "-medals"
	var w := FlightWorld.new()
	w.reset(Campaign.all()[0])
	w.state = FlightWorld.State.COMPLETE
	w.stars_taken.fill(true)
	w.elapsed = 10000.0
	check(w.medal() == "NO MEDAL", "a completion slower than bronze earns no medal")
	store.finish(0, w)
	check(store.data.unlocked == 1 and store.data.records.has("0"),
		"a slow completion saves its record without unlocking the next flight")
	for level: Dictionary in Campaign.all():
		check(level.has("medal_times"), "flight has explicit measured gold, silver and bronze times: " + level.name)
		if not level.has("medal_times"):
			continue
		w.reset(level)
		w.state = FlightWorld.State.COMPLETE
		w.stars_taken.fill(true)
		var times: Dictionary = w.level.medal_times
		check(times.gold > 0 and times.gold < times.silver and times.silver < times.bronze,
			"medal thresholds increase from gold to bronze: " + level.name)
		for tier: String in ["gold", "silver", "bronze"]:
			w.elapsed = float(times[tier])
			check(w.medal() == tier.to_upper(), "exact %s threshold earns its medal: %s" % [tier, level.name])
		w.elapsed = float(times.bronze) + DT
		check(w.medal() == "NO MEDAL", "a time just outside bronze cannot earn a medal: " + level.name)
		if level == Campaign.all()[0]:
			store.finish(0, w)
			check(store.data.unlocked == 1, "missing bronze by one physics tick keeps the next flight locked")
			w.elapsed = float(times.bronze)
			w.practice = true
			store.finish(0, w)
			check(store.data.unlocked == 1, "a bronze practice time cannot unlock a flight")
			w.practice = false
			store.finish(0, w)
			var loaded := FlightProgress.new()
			loaded.save_path = store.save_path
			loaded.load_save()
			check(loaded.data.unlocked == 2 and loaded.data.records["0"].medal == "BRONZE",
				"an exact bronze completion unlocks the next flight across save reloads")
			w.elapsed = float(times.bronze) + 10.0
			store.finish(0, w)
			check(store.data.unlocked == 2 and store.data.records["0"].medal == "BRONZE",
				"a later slow run cannot remove an earned medal or relock a flight")
	var legacy := store.data.duplicate(true)
	legacy.erase("all_levels_unlocked")
	check(store._valid_save(legacy), "older saves without an unlock override remain compatible")
	for invalid: Variant in [1, "true", null]:
		var malformed := store.data.duplicate(true)
		malformed.all_levels_unlocked = invalid
		check(not store._valid_save(malformed), "invalid permanent-unlock flags are rejected: %s" % str(invalid))
	DirAccess.remove_absolute(store.save_path)

func _test_campaign_access() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = temporary_save + "-access"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data = FlightProgress.new().data
	game.progress.data.campaign_intro_seen = true
	game._on_action("levels", 0)
	await process_frame
	var locked: bool = not game.ui.buttons[0].disabled
	for index in range(1, game.levels.size()):
		locked = locked and game.ui.buttons[index].disabled and game.ui.buttons[index].text.contains("LOCKED")
	check(locked, "only flight one is available on a fresh save")
	game._on_action("level", 22)
	check(game.screens.back() == "levels", "a direct level action cannot bypass a locked card")
	game._launch(22, false)
	game._on_action("next", 0)
	check(game.screens.back() == "levels", "direct launch and next actions cannot bypass a bronze lock")
	game._launch(0, false)
	game.world.state = FlightWorld.State.COMPLETE
	game.world.stars_taken.fill(true)
	game.world.elapsed = float(game.world.level.medal_times.bronze) + 1.0 if game.world.level.has("medal_times") else 10000.0
	game._feedback({"type": "complete", "position": game.world.position})
	check(game.ui.buttons[0].disabled and game.ui.buttons[0].text.contains("BRONZE REQUIRED"),
		"a slow completion keeps Next Flight visibly locked on results")
	game._on_action("retry", 0)
	game.world.state = FlightWorld.State.COMPLETE
	game.world.stars_taken.fill(true)
	game.world.elapsed = float(game.world.level.medal_times.bronze) if game.world.level.has("medal_times") else 1.0
	game._feedback({"type": "complete", "position": game.world.position})
	check(not game.ui.buttons[0].disabled and game.ui.buttons[0].text == "NEXT FLIGHT",
		"earning bronze enables Next Flight immediately on results")
	game.ui.confirm()
	check(game.screens == ["game"] and game.level_index == 1, "Next Flight launches the newly unlocked course")
	game.progress.data = FlightProgress.new().data
	game.progress.data.campaign_intro_seen = true
	game._on_action("title", 0)
	var sequence := [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]
	for key: int in sequence.slice(0, 5):
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		display._input(event)
	game._lose_focus()
	for key: int in sequence.slice(5):
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		display._input(event)
	check(not game.progress.data.get("all_levels_unlocked", false), "focus loss cancels a partial Konami code")
	game._on_action("levels", 0)
	for key: int in sequence:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		display._input(event)
	check(not game.progress.data.get("all_levels_unlocked", false), "the code only works on the title screen")
	game._on_action("title", 0)
	var wrong_sequence := sequence.duplicate()
	wrong_sequence[4] = KEY_RIGHT
	for key: int in wrong_sequence:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		display._input(event)
	check(not game.progress.data.get("all_levels_unlocked", false), "an incorrect code cannot unlock maps")
	for key: int in sequence.slice(0, 9):
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		display._input(event)
		event.echo = true
		display._input(event)
		event.echo = false
		event.pressed = false
		display._input(event)
	check(not game.progress.data.get("all_levels_unlocked", false), "releases, repeat events and an incomplete code do not unlock maps")
	var last_key := InputEventKey.new()
	last_key.physical_keycode = KEY_A
	last_key.pressed = true
	display._input(last_key)
	check(game.progress.data.get("all_levels_unlocked", false) and game.screens == ["title"],
		"the complete Konami code unlocks all maps without leaving the title")
	var loaded := FlightProgress.new()
	loaded.save_path = game.progress.save_path
	loaded.load_save()
	check(loaded.data.get("all_levels_unlocked", false) and loaded.data.records.is_empty()
		and loaded.data.unlocked == 1, "the override persists without fabricating medals or changing earned progression")
	game._on_action("levels", 0)
	var all_open := true
	for index in range(game.levels.size()):
		all_open = all_open and not game.ui.buttons[index].disabled
	check(all_open, "Konami unlock makes every mission selectable")
	display.free()
	DirAccess.remove_absolute(loaded.save_path)

func _test_hdr_style_migration() -> void:
	var store := FlightProgress.new()
	store.save_path = temporary_save + "-hdr-style"
	store.data.deaths = 7
	for custom: bool in [false, true]:
		store.data.settings.erase("hdr_thrusters")
		store.data.settings.erase("hdr_collisions")
		store.data.settings.glow_intensity = 0.5 if custom else 0.4
		store.data.settings.glow_radius = 4.0 if custom else 3.0
		store.data.settings.bloom_softness = 0.5 if custom else 0.35
		check(store.save(), "write a previous HDR-style save for migration")
		store.load_save()
		check(is_equal_approx(float(store.data.settings.glow_intensity), 0.5 if custom else 0.3)
			and is_equal_approx(float(store.data.settings.glow_radius), 4.0 if custom else 2.0)
			and is_equal_approx(float(store.data.settings.bloom_softness), 0.5 if custom else 0.25)
			and store.data.deaths == 7 and store.data.settings.hdr_thrusters
			and store.data.settings.hdr_collisions,
			"old glow returns while custom calibration and progress survive migration")
	DirAccess.remove_absolute(store.save_path)

func _test_crt_profile() -> void:
	var decay_30 := pow(CRTProfile.decay(1.0 / 30.0, 0.4, 1.0), 30)
	var decay_144 := pow(CRTProfile.decay(1.0 / 144.0, 0.4, 1.0), 144)
	check(is_equal_approx(decay_30, decay_144), "phosphor decay is independent of render frame rate")
	check(is_equal_approx(CRTProfile.decay(0.4, 0.4, 1.0), 0.01),
		"persistence duration leaves one percent brightness at the nominal decay rate")
	check(CRTProfile.cycle("offset_x", 0.05) == -0.05
		and CRTProfile.cycle("roll_direction", -1.0) == 1.0,
		"calibration cycles signed ranges without clamping away negative settings")

func _test_audio() -> void:
	var patch := {"duration": 0.06, "frequency": 240.0, "end_frequency": 80.0,
		"sine": 0.2, "triangle": 0.2, "square": 0.2, "saw": 0.2, "noise": 0.3}
	var first := ArcadeSoundGenerator.generate(patch, 16000, 1982)
	var second := ArcadeSoundGenerator.generate(patch, 16000, 1982)
	var other_seed := ArcadeSoundGenerator.generate(patch, 16000, 1983)
	check(first.data == second.data and first.data != other_seed.data,
		"PCM synthesis is deterministic per seed, including filtered noise")
	check(first.data.decode_s16(0) == 0 and first.data.decode_s16(first.data.size() - 2) == 0,
		"one-shots start and finish at zero to prevent boundary clicks")
	var peak := 0
	for offset in range(0, first.data.size(), 2):
		peak = maxi(peak, absi(first.data.decode_s16(offset)))
	check(peak > 100 and peak < 11000, "synthesis produces non-silent PCM with mix headroom")
	var synth := FlightSynth.new()
	root.add_child(synth)
	synth.set_process(false)
	synth.enabled = true
	check(synth.sounds.thruster_left.data != synth.sounds.thruster_right.data,
		"left and right thrusters use independent cached waveforms")
	var loop: AudioStreamWAV = synth.sounds.thruster_left
	check(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and absi(loop.data.decode_s16(0) - loop.data.decode_s16(loop.data.size() - 2)) < 1800,
		"thruster overlap-crossfades create a continuous loop boundary")
	synth.set_endless_music(true)
	var endless_track := synth.music.stream as AudioStreamMP3
	check(endless_track != null and endless_track.loop and endless_track.get_length() > 30.0,
		"endless mode selects the bundled song with looping enabled")
	var music_settings := synth.settings.duplicate()
	music_settings.audio_quality = 0.0
	music_settings.sound_music_loop_pitch = 1.3
	synth.apply_settings(music_settings)
	check(synth.music.stream == endless_track and is_equal_approx(synth.music.pitch_scale, 1.0),
		"cache rebuilds keep the endless song selected at its original pitch")
	var full_music_volume := synth.music.volume_db
	synth.set_paused(true)
	synth._process(0.1)
	check(synth.music.stream == endless_track and synth.music.volume_db < full_music_volume,
		"pausing ducks endless music without replacing its stream")
	synth.set_paused(false)
	synth.set_endless_music(false)
	check(synth.music.stream == synth.sounds.music_loop and is_equal_approx(synth.music.pitch_scale, 1.3),
		"leaving endless mode restores the generated cabinet loop and its tuning")
	synth.apply_settings(ArcadeAudioProfile.defaults())
	var generations := synth.generation_count
	synth.update_flight(true, false, 1.0)
	synth._process(0.2)
	check(synth.left_level > 0.99 and synth.right_level == 0.0,
		"left Shift activates only the left thruster")
	var single_power := pow(db_to_linear(synth.engine.volume_db), 2.0)
	synth.update_flight(true, true, 1.0)
	synth._process(0.2)
	var both_power := pow(db_to_linear(synth.engine.volume_db), 2.0) + pow(db_to_linear(synth.jets.volume_db), 2.0)
	check(absf(single_power - both_power) < 0.01 and synth.right_level > 0.99,
		"both thrusters fire with constant-power normalization rather than a loudness spike")
	synth.update_flight(false, true, 1.0)
	synth._process(0.01)
	check(synth.left_level > 0.0 and synth.left_level < 0.99 and synth.right_level > 0.99,
		"releasing one Shift fades only that thruster")
	synth._process(0.5)
	check(synth.left_level < 0.001 and synth.generation_count == generations,
		"continuous engine modulation does not regenerate audio buffers")
	synth.play_event("star")
	var base_pitch: float = synth.last_event.pitch
	synth._process(0.1)
	synth.play_event("star")
	check(synth.star_combo == 1 and synth.last_event.pitch > base_pitch,
		"rapid star pickups climb the musical sequence")
	synth._process(1.4)
	synth.play_event("star")
	check(synth.star_combo == 0, "pickup combo resets after the combo interval")
	synth.update_fuel(19.0, false)
	check(synth.last_event.effect == "low_fuel" and synth._low_fuel_warned,
		"crossing the low-fuel threshold warns once per attempt")
	synth.play_event("cargo")
	synth.update_fuel(18.0, false)
	check(synth.last_event.effect == "cargo", "low fuel cannot retrigger continuously")
	synth._process(1.0)
	synth.collision(40.0)
	check(synth.last_event.effect == "impact_small", "slow collision selects a small impact")
	synth._process(0.2)
	synth.collision(400.0, true)
	check(synth.last_event.effect == "destruction" and synth._shock > 0.8,
		"high-speed destruction triggers a bounded cabinet shock")
	var last := synth.last_event.duplicate()
	synth.collision(400.0, true)
	check(synth.last_event == last, "collision cooldown suppresses repeated contact sounds")
	synth._process(2.0)
	for i in range(40):
		synth.play_event("impact_medium")
	check(synth.voices.size() == FlightSynth.VOICE_LIMIT and synth.dropped_voices > 0,
		"rapid effects respect a fixed voice budget")
	synth.play_event("record")
	synth._process(0.01)
	var important_voices := 0
	for voice: Dictionary in synth._voice_state:
		if voice.priority == 4 and voice.remaining > 0.0:
			important_voices += 1
	check(important_voices > 0, "high-priority sounds replace low-priority voices gracefully")
	synth.set_paused(true)
	synth._process(0.5)
	check(synth.left_level < 0.001 and synth.right_level < 0.001
		and not synth.play_event("star") and synth.play_event("pause"),
		"pause fades engines and gameplay voices while preserving UI audio")
	synth.preview("thruster_left")
	synth._process(0.1)
	check(synth.left_level > 0.9, "individual thrusters can be previewed from paused settings")
	synth._process(1.5)
	check(synth.left_level < 0.001, "loop previews stop instead of becoming stuck on")
	var values := synth.settings.duplicate()
	values.stereo_separation = 0.0
	values.audio_master = 0.4
	synth.apply_settings(values)
	check(synth.generation_count == generations and synth._left_pan.pan == 0.0 and synth._right_pan.pan == 0.0,
		"volume and stereo changes update buses without resynthesizing")
	values.sound_star_length = 1.5
	synth.apply_settings(values)
	check(synth.generation_count == generations + 1,
		"changing a sound duration regenerates only that cached sound")
	values.sound_star_enabled = false
	synth.apply_settings(values)
	synth.set_paused(false)
	check(not synth.play_event("star"), "per-effect disable is honored at the event boundary")
	synth.free()
	check(AudioServer.get_bus_index(FlightSynth.MIX) == -1, "audio nodes release their owned buses")
	var store := FlightProgress.new()
	var legacy := store.data.duplicate(true)
	for key: String in ArcadeAudioProfile.defaults():
		if key not in ["sfx", "music", "mute"]:
			legacy.settings.erase(key)
	var file := FileAccess.open(temporary_save, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	store.save_path = temporary_save
	store.load_save()
	check(store.data.settings.audio_preset == 1.0 and store.data.settings.sfx == legacy.settings.sfx,
		"legacy saves gain the Classic Arcade palette without losing existing audio levels")
	store.data.settings.sound_star_pitch = 1.3
	store.data.settings.left_pan = -0.6
	store.save()
	var loaded := FlightProgress.new()
	loaded.save_path = temporary_save
	loaded.load_save()
	check(loaded.data.settings.sound_star_pitch == 1.3 and loaded.data.settings.left_pan == -0.6,
		"individual sound tuning and stereo positioning survive saving")
	for invalid: Dictionary in [{"audio_quality": 1.5}, {"sound_star_pitch": 3.0},
		{"sound_star_enabled": 1}, {"retro_distortion": NAN}]:
		var malformed := loaded.data.duplicate(true)
		malformed.settings.merge(invalid, true)
		check(not loaded._valid_save(malformed), "invalid audio preferences are rejected: %s" % invalid)

func _test_startup() -> void:
	var pilot := StubPilot.new()
	root.add_child(pilot)
	var response: Dictionary = {}
	pilot.resolved.connect(func(outcome: String, message: String) -> void:
		response.outcome = outcome
		response.message = message)
	for invalid: String in ["-lee", "lee-", "lee--test", "../users/lee", "hello world", "a".repeat(40)]:
		pilot.lookup(invalid)
		check(response.outcome == "invalid" and pilot.requested_username.is_empty(),
			"malformed handles cannot become API paths: " + invalid)
	pilot.lookup(" @Octocat ")
	check(pilot.requested_username == "Octocat", "lookup trims whitespace and an optional @")
	var profile := JSON.stringify({"login": "octocat", "id": 583231}).to_utf8_buffer()
	pilot._profile_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), profile)
	check(pilot.eligible and pilot.login == "octocat" and pilot.requested_avatar == 583231,
		"a successful GitHub profile resolves its canonical handle and avatar ID")
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	image.set_pixel(0, 0, Color(0.0, 0.0, 1.0))
	pilot._avatar_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), image.save_png_to_buffer())
	var amber := pilot.avatar.get_image()
	var pixel := amber.get_pixel(80, 80)
	check(amber.get_size() == Vector2i(96, 96) and pixel.r > pixel.g and pixel.g > pixel.b,
		"downloaded avatars are resized and converted to amber phosphor")
	check(amber.get_pixel(0, 0).a == 0.0 and amber.get_pixel(95, 95).a == 0.0
		and amber.get_pixel(48, 48).a > 0.99 and amber.get_pixel(48, 0).a > 0.0
		and amber.get_pixel(48, 0).a < 1.0,
		"pilot avatars have a circular crop with transparent corners and an antialiased rim")
	pilot._avatar_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray([1, 2, 3]))
	check(pilot.eligible and not pilot.avatar_status.is_empty(),
		"an avatar error is visible but never invalidates a confirmed profile")
	for code: int in [403, 429, 500]:
		pilot.lookup("octocat")
		pilot._profile_completed(HTTPRequest.RESULT_SUCCESS, code, PackedStringArray(), PackedByteArray())
		check(response.outcome == "error" and not pilot.eligible and not str(response.message).is_empty(),
			"HTTP %d is a retryable service error, not an invalid username" % code)
	pilot.lookup("octocat")
	pilot._profile_completed(HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray())
	check(response.outcome == "error", "connection failure does not trigger the Lee fallback")
	for body: String in ["not json", "[]", '{"login":"octocat","id":-1}', '{"login":"../lee","id":1}']:
		pilot.lookup("octocat")
		pilot._profile_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), body.to_utf8_buffer())
		check(response.outcome == "error" and not pilot.eligible,
			"malformed GitHub responses cannot grant high-score eligibility")
	pilot.request_error = ERR_CANT_CONNECT
	pilot.lookup("octocat")
	check(response.outcome == "error", "failure to start a request is surfaced")
	pilot.request_error = OK
	var startup := FlightStartup.new()
	root.add_child(startup)
	startup.set_process(false)
	var completion := {"count": 0}
	startup.finished.connect(func() -> void: completion.count += 1)
	var space := startup.find_child("SpaceDrift", true, false) as FlightStartup.SpaceDrift
	space.set_process(false)
	check(startup.stage == "space" and startup.cutscene == -1
		and space.car.texture.resource_path.ends_with("drifting-roadster.webp"),
		"screen zero opens on the supplied floating car before any news broadcast")
	var launch_story := startup.find_child("LaunchStory", true, false) as Label
	check(launch_story != null and launch_story.text.contains("one-way")
		and launch_story.text.contains("sentient"),
		"the floating car establishes Starman as a sentient driver on a one-way launch")
	check(startup.adrift_label.text == FlightStartup.adrift_duration(Time.get_datetime_dict_from_system(true)),
		"the opening counter uses the current UTC time rather than the machine's local timezone")
	check(FlightStartup.adrift_duration({"year": 2018, "month": 2, "day": 6, "hour": 20, "minute": 45, "second": 1})
		== "You've been adrift in space for 0 years, 0 months, 0 days, 0 hours, 0 minutes and 1 seconds.",
		"the adrift counter starts at the requested launch timestamp and advances in seconds")
	check(FlightStartup.adrift_duration({"year": 2020, "month": 3, "day": 6, "hour": 20, "minute": 44, "second": 59})
		== "You've been adrift in space for 2 years, 0 months, 28 days, 23 hours, 59 minutes and 59 seconds.",
		"the counter handles leap-year February before the calendar-month boundary")
	check(FlightStartup.adrift_duration({"year": 2020, "month": 3, "day": 6, "hour": 20, "minute": 45, "second": 0})
		== "You've been adrift in space for 2 years, 1 months, 0 days, 0 hours, 0 minutes and 0 seconds.",
		"the calendar month rolls over at exactly 20:45 UTC")
	var car_position := space.car.position
	space._process(3.0)
	check(space.car.position != car_position and absf(space.car.rotation) < 0.02,
		"the introductory car floats gently rather than remaining a static background")
	startup._process(8.0)
	check(startup.stage == "news" and startup.cutscene == 0,
		"screen zero advances to the flying-bubble broadcast without identity entry")
	check((startup.find_child("BroadcastPhoto", true, false) as TextureRect).texture.resource_path.ends_with("bubble.webp"),
		"the removed roadster broadcast no longer appears before the bubble car")
	var reaction := startup.find_child("NewsReaction", true, false) as Label
	check(reaction != null and reaction.text.contains("wakes")
		and reaction.text.contains("rocket boosters"),
		"the broadcast explicitly wakes Starman and gives him a reason to want the upgrade")
	check(startup.clock.text == FlightStartup.local_timestamp(Time.get_datetime_dict_from_system()),
		"broadcast clock uses the current local time")
	check(FlightStartup.local_timestamp({"hour": 0, "minute": 5, "second": 9}) == "12:05:09 AM / LOCAL"
		and FlightStartup.local_timestamp({"hour": 12, "minute": 0, "second": 0}) == "12:00:00 PM / LOCAL",
		"live clock formats midnight and noon correctly")
	startup.shift_changed(0, true)
	startup._process(1.0)
	check(startup.cutscene == 0, "one Shift key cannot skip a cutscene")
	startup.shift_changed(1, true)
	startup._process(0.4)
	check(startup.cutscene == 0, "skipping requires a sustained hold")
	startup.release_keys()
	startup.shift_changed(0, true)
	startup.shift_changed(1, true)
	startup._process(0.5)
	check(startup.cutscene == 0, "focus loss clears partial skip progress")
	startup._process(0.4)
	check(startup.stage == "transmission" and startup.cutscene == 1,
		"holding both Shifts advances from the news directly to Starman's update")
	check((startup.find_child("UpdateHeading", true, false) as Label).text == "AUTOMATIC UPDATE / NO CONSENT REQUIRED"
		and startup.find_child("StarmanPhoto", true, false) is TextureRect,
		"Starman's reaction leads to an unsolicited automatic update, not a download request")
	startup._process(0.1)
	check(startup.cutscene == 1, "continued holding cannot skip multiple cutscenes")
	startup.shift_changed(0, false)
	startup.shift_changed(0, true)
	startup._process(0.1)
	check(startup.cutscene == 1, "both Shifts must be released before skipping again")
	startup.release_keys()
	startup.shift_changed(0, true)
	startup.shift_changed(1, true)
	startup._process(0.9)
	startup.release_keys()
	check(startup.stage == "terminal" and startup.cutscene == 2 and startup.download_progress.value == 0,
		"the second cutscene skips to a separate terminal with download progress starting at zero")
	var instructions := startup.find_child("FlightInstructions", true, false) as Label
	check(instructions != null and instructions.text.contains("LEFT SHIFT")
		and instructions.text.contains("RIGHT SHIFT") and instructions.text.contains("BOTH")
		and instructions.text.contains("counter-thrust"),
		"the fake installer teaches paired Shift controls and momentum braking before flight")
	startup._process(3.0)
	check(startup.download_status.text == "Downloading... 50%" and startup.download_progress.value == 50
		and startup.output.text.is_empty() and not startup.mission_message.visible,
		"download progress advances before installation notes or the mission message appear")
	startup._process(3.0)
	check(startup.download_status.text == "Downloading... 100%" and startup.download_progress.value == 100
		and startup.output.text.contains("checksum verified") and not startup.output.text.contains("Thrusters installed"),
		"download reaches 100 percent before installation begins")
	startup._process(3.0)
	check(startup.output.text.contains("Preparing debris collection")
		and startup.output.text.contains("Thrusters installed") and not startup.output.text.contains("Thrusters configured"),
		"installation notes precede the installed confirmation")
	startup._process(1.0)
	check(startup.output.text.contains("Thrusters configured") and not startup.output.text.contains("Thrusters enabled"),
		"configuration follows installation and precedes enabling")
	startup._process(1.0)
	check(startup.output.text.ends_with("Thrusters enabled") and not startup.mission_message.visible,
		"all three thruster confirmations appear before the mission")
	startup._process(1.0)
	var message := startup.find_child("HomeMessage", true, false) as Label
	check(startup.mission_message.visible and message.text.contains("Your SHIFT is up")
		and message.text.contains("Starlunk") and message.text.contains("Come home"),
		"the installed upgrade turns the one-way launch into a return mission")
	startup._process(13.0)
	check(startup.stage == "terminal" and completion.count == 0,
		"the mission message remains visible for a full reading interval")
	startup._process(1.0)
	startup._process(20.0)
	check(completion.count == 1, "the story finishes exactly once")
	startup.free()
	startup = FlightStartup.new()
	startup.reduced_motion = true
	root.add_child(startup)
	startup.set_process(false)
	space = startup.find_child("SpaceDrift", true, false) as FlightStartup.SpaceDrift
	car_position = space.car.position
	space._process(3.0)
	check(not space.is_processing() and space.car.position == car_position and is_zero_approx(space._time),
		"reduced motion keeps both the introductory car and starfield static")
	startup._process(8.0)
	startup._process(8.0)
	check(startup.stage == "transmission", "the broadcast advances to Starman before the installer")
	startup._process(9.0)
	check(startup.stage == "terminal" and startup.download_progress.value == 100
		and startup.output.text.ends_with("Thrusters enabled") and startup.mission_message.visible,
		"reduced motion shows the completed download, installation notes, and mission without animation")
	startup._process(25.0)
	check(startup.stage == "terminal", "reduced motion preserves the transmission reading interval")
	startup._process(1.0)
	check(startup.stage == "complete", "reduced-motion story reaches the menu automatically")
	startup.free()
	pilot.free()
	await process_frame

func _test_campaign_prompt() -> void:
	var pilot := StubPilot.new()
	root.add_child(pilot)
	var prompt := CampaignPilotPrompt.new()
	prompt.pilot = pilot
	prompt.reduced_motion = true
	root.add_child(prompt)
	var security_notice := prompt.find_child("SecurityNotice", true, false) as Control
	check(security_notice != null and security_notice.is_visible_in_tree()
		and pilot.requested_username.is_empty(),
		"name entry first shows a security notice without contacting GitHub")
	if security_notice != null:
		var notice_text := ""
		for label: Node in security_notice.find_children("*", "Label", true, false):
			notice_text += (label as Label).text
		check(notice_text == "Security notice: Enter your GitHub username to show your avatar on the high score table. No need to actually log in.",
			"the security dialog contains only the requested explanation")
		prompt.username.text_submitted.emit(prompt.username.text)
		check(prompt.stage == "identify", "the security dialog prevents starting the campaign behind it")
		prompt._cancel()
		check(not is_instance_valid(prompt.find_child("SecurityNotice", true, false))
			and prompt.username.has_focus() and prompt.stage == "identify",
			"Escape dismisses only the notice and returns focus to username entry")
	check(FlightProgress.default_settings().color_scheme == "solarflare",
		"new pilots start with Solar Flare")
	var solar := FlightPalette.new("solarflare")
	check(solar.background.v > Color("#160B08").v and solar.primary.v == 1.0,
		"Solar Flare raises ambient brightness while keeping bright highlights")
	var prefix := prompt.find_child("UsernamePrefix", true, false) as Label
	check(prefix != null and prefix.text == "@" and prefix.get_parent() == prompt.username.get_parent(),
		"username entry has a separate persistent @ prefix")
	prompt.username.text = "Ab@_./ éC-7"
	prompt.username.caret_column = 7
	prompt.username.text_changed.emit(prompt.username.text)
	check(prompt.username.text == "AbC-7" and prompt.username.caret_column == 2,
		"username edits strip unsupported characters and preserve the insertion position")
	prompt._web_username_changed(["@" + "a".repeat(39) + "!"])
	check(prompt.username.text == "a".repeat(39),
		"browser paste sanitizes before limiting the GitHub handle to 39 characters")
	check(pilot.requested_username.is_empty(),
		"username entry does not wait for a GitHub request")
	var prompt_text := ""
	for label: Node in prompt.find_children("*", "Label", true, false):
		prompt_text += (label as Label).text + "\n"
	check(not prompt_text.contains(CampaignScoreProtocol.NOTICE)
		and not prompt_text.contains("GitHub handles:") and not prompt_text.contains("ENTER confirms")
		and not prompt_text.contains("Online scores require"),
		"pilot entry omits the disclaimer and blocks of instructions")
	var entry_buttons := prompt.find_children("*", "Button", true, false)
	check(entry_buttons.size() == 1 and (entry_buttons[0] as Button).text == "PLAY AS GUEST"
		and prompt.find_child("PilotHeading", true, false) == null
		and prompt.username.placeholder_text.to_upper().contains("ENTER"),
		"pilot entry offers only a username with an Enter hint and Play as Guest")
	for handle: String in ["@elonmusk", "@ELONMUSK", " ElonMusk "]:
		prompt.username.text = handle
		prompt.username.text_changed.emit(handle)
		check(prompt.fan.visible and prompt.fan.text == "Big fan, Elon. Hope you like. Don't sue plz.",
			"Elon greeting accepts an optional @ and any capitalization: " + handle)
	prompt.username.text = "@notelonmusk"
	prompt.username.text_changed.emit(prompt.username.text)
	check(not prompt.fan.visible, "other usernames do not trigger the Elon greeting")
	prompt.username.text = "ab"
	prompt.username.text_submitted.emit(prompt.username.text)
	check(prompt.stage == "error" and prompt.username.editable and prompt.status.visible,
		"an invalid name shows an inline error without leaving username entry")
	prompt.username.text = "elonmusk"
	prompt.username.text_changed.emit(prompt.username.text)
	check(prompt.stage == "identify" and not prompt.status.visible and prompt.fan.visible,
		"editing an invalid name clears the error and retains the special greeting")
	var completion := {"count": 0}
	prompt.finished.connect(func() -> void: completion.count += 1)
	prompt.username.text_submitted.emit(prompt.username.text)
	prompt.username.text_submitted.emit(prompt.username.text)
	check(completion.count == 1 and pilot.login == "elonmusk",
		"Enter retains the username and repeated submission cannot launch twice")
	prompt.free()
	prompt = CampaignPilotPrompt.new()
	prompt.pilot = pilot
	root.add_child(prompt)
	check(prompt.username.text == "elonmusk",
		"starting another campaign can immediately reuse the prefilled name")
	prompt._dismiss_security_notice()
	(prompt.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	check(not pilot.eligible and pilot.avatar == null, "campaign guest play clears the previous avatar and remains offline")
	prompt.free()
	prompt = CampaignPilotPrompt.new()
	prompt.pilot = pilot
	root.add_child(prompt)
	completion.count = 0
	prompt.finished.connect(func() -> void: completion.count += 1)
	pilot.requested_username = ""
	prompt._dismiss_security_notice()
	prompt.username.text = "Pilot-7"
	prompt.username.text_submitted.emit(prompt.username.text)
	prompt.username.text_submitted.emit(prompt.username.text)
	check(completion.count == 1 and pilot.login == "Pilot-7" and pilot.requested_username.is_empty(),
		"Enter plays with a name in one step, without a lookup or duplicate launch")
	prompt.free()
	prompt = CampaignPilotPrompt.new()
	prompt.pilot = pilot
	root.add_child(prompt)
	prompt._dismiss_security_notice()
	prompt.username.text = ""
	prompt.username.text_submitted.emit(prompt.username.text)
	check(prompt.stage == "complete" and not pilot.eligible and pilot.display_name == "Starman",
		"Enter with a blank name starts as the offline guest")
	prompt.free()
	prompt = CampaignPilotPrompt.new()
	prompt.pilot = pilot
	root.add_child(prompt)
	prompt._dismiss_security_notice()
	prompt._web_username_changed(["MobilePilot", true])
	check(prompt.stage == "complete" and pilot.login == "MobilePilot",
		"submitting the native browser editor starts the named campaign without another button")
	prompt.free()
	pilot.free()
	await process_frame

func _test_endless() -> void:
	var a := FlightWorld.new()
	var b := FlightWorld.new()
	var c := FlightWorld.new()
	a.reset(Campaign.endless_level(), false, true, 42)
	b.reset(Campaign.endless_level(), false, true, 42)
	c.reset(Campaign.endless_level(), false, true, 43)
	check(a.level == b.level and a.level.walls != c.level.walls, "endless seeds reproduce every geometry array and give variety")
	var fair := true
	for seed_value in range(30):
		a.reset(Campaign.endless_level(), false, true, seed_value)
		for i in range(45):
			a._add_endless_chunk()
		for i in range(0, a.level.walls.size(), 2):
			var top: Rect2 = a.level.walls[i]
			var bottom: Rect2 = a.level.walls[i + 1]
			fair = fair and bottom.position.y - top.end.y >= 204.9
			fair = fair and top.end.y > 0 and bottom.position.y < 1000
	check(fair, "30 seeds retain an always-open, generous navigable corridor at maximum difficulty")
	a.reset(Campaign.endless_level(), false, true, 42)
	for i in range(1800):
		a.step(DT, false, false)
	check(a.state == FlightWorld.State.DEAD, "advancing storm prevents stationary endless survival")
	a.reset(_room(), false, true, 42)
	a.velocity = Vector2(0, 120)
	for i in range(120):
		a.step(DT, false, false)
	check(a.points == 0 and a.distance > 100, "vertical travel records distance but earns no forward score")
	a.velocity = Vector2(120, 0)
	for i in range(120):
		a.step(DT, false, false)
	var banked := a.points
	var high_water := a.furthest_x
	a.velocity = Vector2(-120, 0)
	for i in range(120):
		a.step(DT, false, false)
	a.velocity = Vector2(110, 0)
	for i in range(120):
		a.step(DT, false, false)
	check(a.points == banked and a.furthest_x == high_water,
		"backtracking and revisiting old territory cannot farm forward score")
	var near_room := _room()
	near_room.walls = [Rect2(4000, 5025, 4000, 30)]
	a.reset(near_room, false, true, 42)
	a.velocity = Vector2(200, 0)
	for i in range(120):
		a.step(DT, false, false)
	var near_count := a.near_misses
	for loop in range(3):
		for direction: float in [-1.0, 1.0]:
			a.velocity = Vector2(direction * 200, 0)
			for i in range(240):
				a.step(DT, false, false)
	check(near_count == 1 and a.near_misses == near_count, "repeated near-hazard loops cannot farm close-call bonuses")
	var bonus_room := _room()
	bonus_room.stars = [bonus_room.start]
	bonus_room.star_values = [600.0]
	a.reset(bonus_room, false, true, 42)
	a.level.stars = [a.position]
	a.level.star_values = [600.0]
	a.stars_taken = [false]
	a.step(DT, false, false)
	var award := a.points
	for i in range(240):
		a.step(DT, false, false)
	check(award == 600 and a.points == award and a.collected_count() == 1,
		"bonus pocket awards its triple-value star once, not on every overlap")
	var patterns := {}
	for seed_value: int in [7, 42, 1982]:
		a.reset(Campaign.endless_level(), false, true, seed_value)
		for frame in range(20000):
			while a.level.safe_route.size() > 1 and a.position.distance_to(a.level.safe_route[0]) < 80:
				a.level.safe_route.pop_front()
			var target: Vector2 = a.level.safe_route[0]
			var aim := target + (target - a.position).normalized() * 160
			var input := _pilot(a, aim, 310, false)
			a.step(DT, bool(input.x), bool(input.y))
			for marker: Dictionary in a.level.markers:
				patterns[marker.label] = true
				if marker.get("recovery", false):
					patterns["RECOVERY"] = true
					if not str(marker.label).is_empty():
						patterns["RECOVERY TEXT"] = true
			if a.state != FlightWorld.State.FLYING:
				break
		check(a.state == FlightWorld.State.FLYING and a.furthest_x > 26000,
			"seed %d has a real-physics safe bypass through late difficulty (%s, %.0f at %.1fs)" % [
				seed_value, FlightWorld.State.keys()[a.state], a.furthest_x, a.elapsed])
		check(a.level.circles.size() < 20 and a.level.gravity.size() < 8 and a.level.markers.size() < 35
			and a.level.star_values.size() == a.stars_taken.size(),
			"endless trims every generated hazard, marker and pickup state together")
	for pattern: String in ["SLALOM", "ROTATING BARS", "ASTEROID FIELD", "GRAVITY", "RECOVERY"]:
		check(patterns.has(pattern), "endless contains functional %s sections" % pattern)
	check(not patterns.has("RECOVERY TEXT"), "endless recovery stretches omit the removed text")
	a.reset(Campaign.endless_level(), false, true, 42)
	var gate_center := 500.0
	for index in range(0, a.level.walls.size(), 2):
		var wall: Rect2 = a.level.walls[index]
		if wall.position.x > 1280 and wall.position.x < 1920:
			gate_center = (wall.end.y + a.level.walls[index + 1].position.y) * 0.5
	var route := [Vector2(1000, 500), a.level.stars[0], Vector2(1480, gate_center),
		Vector2(1700, gate_center), Vector2(1920, 500)]
	var waypoint := 0
	for frame in range(9000):
		var input := _pilot(a, route[waypoint], 220, true)
		a.step(DT, bool(input.x), bool(input.y))
		if a.state != FlightWorld.State.FLYING:
			break
		if a.position.distance_to(route[waypoint]) < 38 and a.velocity.length() < 95:
			waypoint += 1
			if waypoint == route.size():
				break
	check(waypoint == route.size() and a.collected_count() >= 1 and a.state == FlightWorld.State.FLYING,
		"optional 600-point pocket is reachable and rejoins safely using two-button physics (%s at %s, waypoint %d, t %.1f)" % [
			FlightWorld.State.keys()[a.state], a.position, waypoint, a.elapsed])

func _test_mastery_and_courses() -> void:
	var store := FlightProgress.new()
	store.save_path = temporary_save
	var w := FlightWorld.new()
	w.reset(Campaign.all()[0])
	w.state = FlightWorld.State.COMPLETE
	w.elapsed = 12
	w.fuel = 30
	w.thrust_activations = 8
	w.trajectory = [[1, 300, 500, 0]]
	store.finish(0, w)
	check(store.achievements(0).time and not store.achievements(0).stars and not store.achievements(0).fuel,
		"fast safe finish earns time independently of stars, fuel and burns")
	w.elapsed = 40
	w.fuel = 94
	w.thrust_activations = 2
	w.stars_taken = [true, true, true]
	w.trajectory = [[1, 400, 500, 0]]
	store.finish(0, w)
	var loaded := FlightProgress.new()
	loaded.save_path = temporary_save
	loaded.load_save()
	var mastery := loaded.achievements(0)
	check(mastery.finish and mastery.stars and mastery.time and mastery.fuel and mastery.burns
		and float(loaded.data.records["0"].time) == 12
		and float(loaded.data.records["0"].all_stars_time) == 40
		and float(loaded.data.records["0"].all_stars_ghost[0][1]) == 400,
		"independent attempts union mastery and keep fastest time separate from all-stars ghost: %s" % mastery)
	var before := JSON.stringify(loaded.data)
	for mode: String in ["practice", "incomplete", "endless"]:
		w.practice = mode == "practice"
		w.endless = mode == "endless"
		w.state = FlightWorld.State.FLYING if mode == "incomplete" else FlightWorld.State.COMPLETE
		loaded.finish(1, w)
	check(JSON.stringify(loaded.data) == before, "practice, incomplete and endless flights cannot earn campaign rewards")
	loaded.data.records["0"].erase("mastery")
	loaded.data.records["0"].stars = 1
	loaded.data.records["0"].efficient = false
	loaded.data.records["0"].thrusts = 8
	check(loaded.achievements(0).finish and loaded.achievements(0).time
		and not loaded.achievements(0).fuel and not loaded.achievements(0).stars,
		"legacy records infer only provable independent achievements")
	check(loaded.save(), "optional mastery fields remain compatible with v1 saves")
	loaded.load_save()
	check(loaded.error_message.is_empty(), "legacy v1 records reload without mastery")
	w.reset(Campaign.endless_level(), false, true, 42)
	w.state = FlightWorld.State.DEAD
	w.points = 400
	loaded.data.endless_best = 999999
	loaded.finish_endless(w)
	w.points = 200
	loaded.finish_endless(w)
	w.practice = true
	w.points = 800
	loaded.finish_endless(w)
	loaded.load_save()
	check(loaded.data.endless_best == 999999 and loaded.data.endless_forward_best == 400,
		"lower scores and practice runs cannot replace the forward best or legacy best")
	check(not Campaign.all()[0].precision and not Campaign.all()[2].precision and Campaign.all()[3].precision,
		"first mandatory precision landing follows three nonblocking brake lesson flights")

func _test_campaign_hazards() -> void:
	var introductions := {"asteroid": 3, "debris": 6, "patrol": 9, "rival": 12, "interceptor": 15}
	var levels := Campaign.all()
	for index in range(20):
		var kinds: Array = []
		for hazard: Dictionary in levels[index].get("hazards", []):
			kinds.append(hazard.kind)
		for kind: String in introductions:
			if index + 1 <= int(introductions[kind]):
				check(kinds.has(kind) == (index + 1 == int(introductions[kind])),
					"flight %02d introduces %s at the correct milestone" % [index + 1, kind])
	check(levels[12].hazards.is_empty(), "the first cargo lesson leaves room to learn towing")
	if not levels[2].has("hazards"):
		return
	var room := _room()
	room.hazards = [{"kind": "asteroid", "lane": Rect2(4900, 4900, 200, 200),
		"radius": 22.0, "speed": 160.0, "phase": 0.0}]
	var w := FlightWorld.new()
	w.reset(room)
	w.step(1.0, false, false)
	check(w.state == FlightWorld.State.DEAD, "a moving asteroid sweeps into a stationary rocket without tunneling")
	var cargo_room := room.duplicate(true)
	cargo_room.cargo = Vector2(5000, 5000)
	cargo_room.delivery = Vector2(9000, 9000)
	w.reset(cargo_room)
	w.position = Vector2(5060, 5000)
	w.cargo_attached = true
	w.step(1.0, false, false)
	check(w.state == FlightWorld.State.DEAD and w.events.back().reason == "CARGO LOST",
		"a moving asteroid also sweeps into tethered cargo while missing the rocket")
	w.reset(room)
	w.position = Vector2(7000, 7000)
	var first_position: Vector2 = w.hazards[0].position
	w.step(DT, false, false)
	check(w.hazards[0].position != first_position
		and w.clearance(w.hazards[0].position, 0, w.elapsed) < 0,
		"hazard movement and collision clearance use the same simulated position")
	var a := FlightWorld.new()
	var b := FlightWorld.new()
	a.reset(levels[17])
	b.reset(levels[17])
	for frame in range(240):
		a.step(DT, false, false)
		b.step(DT, false, false)
	check(a.hazards == b.hazards, "mixed campaign hazards replay deterministically from fixed-step inputs")
	room.hazards = [{"kind": "interceptor", "lane": Rect2(4900, 4900, 400, 200),
		"radius": 18.0, "speed": 190.0, "phase": 0.0}]
	w.reset(room)
	w.position = Vector2(5180, 5000)
	w.step(DT, false, false)
	check(w.hazards[0].state == "warning" and w.state == FlightWorld.State.FLYING,
		"an interceptor telegraphs before its first attack")
	var locked_target: Vector2 = w.hazards[0].target
	w.position = Vector2(5180, 5200)
	w.step(0.4, false, false)
	check(w.hazards[0].target == locked_target and w.hazards[0].state == "warning",
		"interceptors lock their aim during the warning instead of homing on evasive movement")
	for frame in range(100):
		w.step(DT, false, false)
	check(w.hazards[0].state == "charge" and w.hazards[0].target == locked_target
		and w.hazards[0].position.x > w.hazards[0].lane.position.x,
		"after the full warning the interceptor actually charges along its locked line")
	w.reset(room)
	check(w.hazards[0].state == "idle" and w.hazards[0].time == 0.0,
		"retry resets interceptor attack state instead of inheriting an in-progress charge")
	room.hazards = [{"kind": "rival", "lane": Rect2(4900, 4900, 200, 200),
		"radius": 18.0, "speed": 45.0, "phase": 0.0}]
	w.reset(room)
	w.position = w.hazards[0].bonus_position
	w.step(DT, false, false)
	var bonus_points := w.points
	check(bonus_points == 0 and w.hazards[0].bonus_owner == "player" and w.collected_count() == 0,
		"winning salvage preserves the encounter without adding campaign points or mastery stars")
	w.step(DT, false, false)
	check(w.points == bonus_points, "salvage bonuses cannot be collected repeatedly")
	w.reset(room)
	w.position = Vector2(5300, 5000)
	for frame in range(1200):
		w.step(DT, false, false)
	check(w.hazards[0].bonus_owner == "rival" and w.points == 0 and w.state == FlightWorld.State.FLYING,
		"the rival can win optional salvage without stealing stars or preventing campaign completion")
	w.reset(room, true)
	w.position = Vector2(5400, 5000)
	w.level.checkpoints = [w.position]
	w.step(DT, false, false)
	var saved_hazards: Array = w.hazards.duplicate(true)
	for frame in range(600):
		w.step(DT, false, false)
	w.state = FlightWorld.State.DEAD
	w.respawn_checkpoint()
	check(w.hazards == saved_hazards, "practice checkpoint respawns restore hazard and bonus state consistently")

func _test_progression_encounters() -> void:
	var levels := Campaign.all()
	check(levels[0].bounds.size == Vector2(2850, 1100)
		and levels[3].bounds.size == Vector2(2300, 1200),
		"progression expansion preserves the four opening lessons")
	for index in range(4, 20):
		var level: Dictionary = levels[index]
		check(level.get("sections", []).size() >= 3 and level.bounds.size.x >= 3900,
			"flight %02d has an expanded teach/develop/recovery structure" % (index + 1))
		check(level.route.back() == level.exit and level.star_route.back() == level.exit,
			"expanded completion and mastery routes rejoin the exit")
		var recovery: Vector2 = level.sections[1].position
		var signposts: Array[Vector2] = []
		for section: Dictionary in level.sections:
			check(not signposts.has(section.position),
				"flight %02d does not stack section labels at the same waypoint" % (index + 1))
			signposts.append(section.position)
		var staging := Rect2(recovery - Vector2(300, 100), Vector2(400, 200))
		for hazard: Dictionary in level.hazards:
			check(not staging.intersects(hazard.lane.grow(float(hazard.radius))),
				"flight %02d leaves its recovery approach clear of traffic" % (index + 1))
		if level.has("cargo"):
			check(level.route[-2] == level.delivery and level.star_route[-2] == level.delivery,
				"expanded cargo routes deliver before unlocking the exit")
	var room := _room()
	var shutter := {"position": Vector2(5300, 5000), "gap": 320.0, "width": 32.0,
		"period": 12.0, "open_time": 7.0, "travel_time": 0.8, "warning": 1.5, "phase": 0.0}
	room.shutters = [shutter]
	var w := FlightWorld.new()
	w.reset(room)
	check(w.clearance(shutter.position, FlightWorld.RADIUS, 1.0) > 0,
		"an open shutter has a genuinely traversable aperture")
	check(w.clearance(shutter.position, FlightWorld.RADIUS, 9.0) <= 0,
		"a closed shutter blocks its full aperture")
	var cargo_probe: Vector2 = shutter.position + Vector2(0, 8)
	check(w.clearance(cargo_probe, FlightWorld.CARGO_RADIUS, 9.0) <= 0,
		"shutter collision applies to the complete cargo body")
	w.position = shutter.position
	w.elapsed = 8.9
	w.step(DT, false, false)
	check(w.state == FlightWorld.State.DEAD, "a shutter closes lethally even on a stationary ship")
	w.reset(room)
	w.position = shutter.position
	w.step(DT, false, false)
	check(w.state == FlightWorld.State.FLYING, "retry resets a shutter to its deterministic opening phase")
	room.checkpoints = [room.start]
	w.reset(room, true)
	w.step(DT, false, false)
	var saved_time := w.elapsed
	w.elapsed = 9.0
	w.state = FlightWorld.State.DEAD
	w.respawn_checkpoint()
	check(w.elapsed == saved_time,
		"practice checkpoints restore encounter time as well as actor state")

func _test_campaign() -> void:
	var all_levels := Campaign.all()
	check(all_levels.size() == 23, "campaign preserves earlier flights and appends the procedural maze")
	var artifacts: Dictionary = {}
	for index in range(all_levels.size()):
		var completed := false
		var last_report := ""
		for cruise: float in [180.0, 145.0, 110.0]:
			var w := FlightWorld.new()
			w.reset(all_levels[index])
			var route_index := 0
			var trace: Array = []
			var last_bits := -1
			for frame in range(45000 if index == 22 else 36000 if index >= 20 else 24000):
				if w.state != FlightWorld.State.FLYING:
					break
				var route: Array = w.level.star_route
				var target := _route_target(w, route[route_index])
				if w.level.has("cargo") and route_index == route.size() - 2 and not w.cargo_delivered:
					target = w.level.delivery + Vector2(28, 0)
				var input := _pilot(w, target, cruise, index != 7 or route_index == route.size() - 1)
				var bits := int(input.x) + int(input.y) * 2
				if bits != last_bits:
					trace.append([frame, bits])
					last_bits = bits
				w.step(DT, bool(input.x), bool(input.y))
				var star_index: int = w.level.stars.find(route[route_index])
				var reached_star: bool = star_index >= 0 and w.level.get("star_orbits", {}).has(star_index) and w.stars_taken[star_index]
				if w.state == FlightWorld.State.FLYING and (reached_star or (
					w.position.distance_to(target) < 20 and (index == 7 or w.velocity.length() < 95))):
					if route_index < route.size() - 1 and (
						not w.level.has("cargo") or route_index != route.size() - 2 or w.cargo_delivered):
						route_index += 1
			last_report = "%s t=%.2f fuel=%.1f pos=%s cargo=%s target=%d" % [
				FlightWorld.State.keys()[w.state], w.elapsed, w.fuel, w.position, w.cargo_delivered, route_index]
			if w.state == FlightWorld.State.COMPLETE:
				completed = true
				var replay := FlightWorld.new()
				replay.reset(all_levels[index])
				var cursor := 0
				var bits := 0
				for frame in range(roundi(w.elapsed / DT) + 1):
					if cursor < trace.size() and int(trace[cursor][0]) == frame:
						bits = int(trace[cursor][1])
						cursor += 1
					replay.step(DT, (bits & 1) != 0, (bits & 2) != 0)
				check(replay.state == FlightWorld.State.COMPLETE and replay.collected_count() == 3,
					"flight %02d replays its three-star completion using only the two input bits" % (index + 1))
				check(w.medal() == "GOLD", "flight %02d has an achievable gold target on its measured all-star route" % (index + 1))
				artifacts[str(index + 1)] = {"time": w.elapsed, "fuel": w.fuel,
					"medal_times": w.level.medal_times, "inputs": trace}
				print("FLIGHT %02d: %.2fs / %.1f%% fuel / %d thrusts / %d stars" % [
					index + 1, w.elapsed, w.fuel, w.thrust_activations, w.collected_count()])
				break
		check(completed, "flight %02d three-star route is completable with real two-button physics: %s" % [index + 1, last_report])
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	var file := FileAccess.open("res://build/qa/campaign-inputs.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(artifacts))

func _test_flow_routes() -> void:
	var levels := Campaign.all()
	for index: int in [6, 9, 11, 14, 17, 19, 21]:
		var level: Dictionary = levels[index]
		var bypass: Array = level.get("bypass_star_route", [])
		var fast: Array = level.get("fast_star_route", [])
		check(not bypass.is_empty() and not fast.is_empty() and bypass != fast,
			"flight %02d has distinct all-star bypass and fast routes" % (index + 1))
		if bypass.is_empty():
			continue
		var world := FlightWorld.new()
		world.reset(level)
		var shutters: Array = level.get("shutters", [])
		var shutter: Dictionary = shutters[0] if not shutters.is_empty() else {}
		var previous := world.position
		var clear := true
		for target: Vector2 in bypass:
			for sample in range(41):
				var point := previous.lerp(target, float(sample) / 40.0)
				for gate: Dictionary in shutters:
					for panel: Rect2 in FlightWorld.shutter_panels(gate, float(gate.open_time) + 1.0):
						clear = clear and FlightWorld.rect_distance(point, panel) > FlightWorld.CARGO_RADIUS
			previous = target
		check(clear and bypass.has(level.stars[2]) and fast.has(level.stars[2]),
			"both branches collect the shared third star, without forcing a closed shutter")
		for branch: Array in [bypass, fast]:
			var completed := false
			var last_state := ""
			for cruise: float in [180.0, 145.0, 110.0]:
				world.reset(level)
				var waypoint := 0
				var committed := false
				for frame in range(36000):
					var target := _route_target(world, branch[waypoint])
					var holding := false
					if branch == fast and not shutter.is_empty() and target.x > shutter.position.x and world.position.x < shutter.position.x and not committed:
						var staging: Vector2 = shutter.position - Vector2(260, 0)
						var status := FlightWorld.shutter_status(shutter, world.elapsed)
						committed = world.position.distance_to(staging) < 30 and world.velocity.length() < 95 and status.label == "OPEN" and status.remaining > 4.0
						if not committed:
							target = staging
							holding = true
					if world.level.has("cargo") and waypoint == branch.size() - 2 and not world.cargo_delivered:
						target = world.level.delivery + Vector2(28, 0)
					var input := _pilot(world, target, cruise, true)
					world.step(DT, bool(input.x), bool(input.y))
					if world.state != FlightWorld.State.FLYING:
						break
					var star: int = world.level.stars.find(branch[waypoint])
					var reached: bool = star >= 0 and world.stars_taken[star] and world.level.get("star_orbits", {}).has(star)
					if not holding and (reached or (world.position.distance_to(target) < 20 and world.velocity.length() < 95)):
						if waypoint < branch.size() - 1 and (not world.level.has("cargo")
							or waypoint != branch.size() - 2 or world.cargo_delivered):
							waypoint += 1
				completed = world.state == FlightWorld.State.COMPLETE and world.collected_count() == 3
				last_state = "%s at %s / waypoint %d" % [FlightWorld.State.keys()[world.state], world.position, waypoint]
				if completed:
					break
			check(completed, "flight %02d %s route completes with real inputs: %s" % [
				index + 1, "bypass" if branch == bypass else "fast", last_state])
	var maze := FlightWorld.new()
	maze.reset(levels[22], false, false, 42)
	check(maze.level.room_links.size() > maze.level.rooms.size() - 1
		and maze.level.get("room_roles", []).has("CHICANE"),
		"procedural mazes contain loops and playable room roles")
	var salvage := _room()
	salvage.hazards = [{"kind": "rival", "lane": Rect2(5100, 4900, 160, 80),
		"radius": 18.0, "speed": 45.0, "phase": 0.0}]
	maze.reset(salvage)
	maze.fuel = 30.0
	maze.position = maze.hazards[0].bonus_position
	maze.step(DT, false, false)
	var after := maze.fuel
	maze.step(DT, false, false)
	check(after == 38.0 and maze.fuel == after and maze.points == 0.0,
		"optional campaign salvage restores fuel once without adding time-score points")
	var towing := _room()
	towing.cargo = towing.start + Vector2(50, 0)
	towing.delivery = towing.cargo
	maze.reset(towing)
	maze.step(DT, false, false)
	maze.step(DT, false, false)
	check(maze.cargo_delivered and maze.flow_awards.get("smooth", false) and maze.points == 0.0,
		"a settled delivery earns smooth-flight feedback without changing the campaign score")
	var arena := FlightHazards.reset([{"kind": "interceptor", "lane": Rect2(100, 100, 100, 80),
		"arena": Rect2(100, 100, 500, 500), "radius": 18.0, "speed": 190.0, "phase": 0.0}])
	FlightHazards.step(arena, DT, Vector2(350, 300))
	check(arena[0].target == Vector2(350, 300) and arena[0].state == "warning",
		"an arena interceptor can lock a telegraphed flight line beyond its parking lane")

func _test_flow_records() -> void:
	var store := FlightProgress.new()
	store.save_path = temporary_save + "-flow"
	var world := FlightWorld.new()
	for seed_value: int in [1, 2]:
		world.reset(Campaign.all()[22], false, false, seed_value)
		world.state = FlightWorld.State.COMPLETE
		world.stars_taken.fill(true)
		world.elapsed = float(seed_value) * 10.0
		world.ticks = seed_value * 1200
		store.finish(22, world)
	check(store.record_for(22, 1).time == 10.0 and store.record_for(22, 2).time == 20.0,
		"procedural personal bests compare only runs of the same seed")
	world.elapsed = 25.0
	world.ticks = 3000
	var result := store.finish(22, world)
	check(not result.new_best and result.previous_time == 20.0 and store.record_for(22).seed == 2,
		"the current maze summary retains its seed-specific best")
	store.data.records["0"] = {"time": 1.0, "score": 999999, "thrusts": 1,
		"stars": 3, "medal": "GOLD", "efficient": true}
	store.data.unlocked = 23
	store.save()
	store.load_save()
	check(store.record_for(0).is_empty() and store.data.record_archive.has("original/0")
		and store.data.unlocked == 23 and store.record_for(22, 1).time == 10.0,
		"old-layout records are archived without losing unlocks or current seed records")
	DirAccess.remove_absolute(store.save_path)

func _test_open_flight_log() -> void:
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = temporary_save + "-open-log"
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data.unlocked = 1
	game.progress.data.all_levels_unlocked = true
	game.progress.data.settings.practice = false
	game.progress.data.campaign_intro_seen = true
	game._on_action("levels", 0)
	await process_frame
	check(game.ui.buttons.size() == game.levels.size() + 3,
		"flight log contains every flight, an Endless tile, replay, and back")
	check(game.ui.root.find_children("*", "ScrollContainer", true, false).is_empty(),
		"flight log has no scrollbar or clipped scrolling content")
	var clean_cards := true
	var all_visible := true
	var safe_area := Rect2(65, 155, 1310, 620)
	for index in range(game.levels.size()):
		check(not game.ui.buttons[index].disabled and not game.ui.buttons[index].text.contains("LOCKED"),
			"flight %02d is selectable on a fresh non-practice save" % (index + 1))
		clean_cards = clean_cards and game.ui.buttons[index].text.split("\n").size() == 2
		all_visible = all_visible and safe_area.encloses(game.ui.buttons[index].get_global_rect())
	check(clean_cards, "flight-log cards show only flight identity and ready/record status, without mastery rows")
	check(all_visible, "all 23 mission cards fit on the flight-log screen at once")
	var legend_removed := true
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		legend_removed = legend_removed and not (label as Label).text.begins_with("F finish /")
	check(legend_removed, "flight log omits the removed mastery row's legend")
	var endless: Button = game.ui.buttons[game.levels.size()]
	check(endless.text == "ENDLESS MODE" and endless.get_parent() == game.ui.buttons[0].get_parent(),
		"Endless fills the last slot of the mission grid")
	if endless.text == "ENDLESS MODE":
		game.ui.focus_option(game.levels.size())
		game.ui.confirm()
		check(game.screens == ["game"] and game.world.endless,
			"the glowing Endless tile launches survival with Shift-only menu controls")
		game._on_action("title", 0)
		game._on_action("levels", 0)
	game._on_action("level", game.levels.size() - 1)
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._guest()
	check(game.level_index == game.levels.size() - 1 and game.screens == ["game"] and not game.world.practice,
		"the new final flight launches normally without prior unlocks")
	if game.levels.size() >= 21:
		var level: Dictionary = game.levels[20]
		game.world.reset(level)
		check(level.bounds.size.y > level.bounds.size.x and level.sections.size() >= 6,
			"new flight explores a tall room network instead of another horizontal extension")
		for shaft: Dictionary in level.shafts:
			var clear := true
			for sample in range(101):
				var y := lerpf(shaft.top, shaft.bottom, sample / 100.0)
				clear = clear and game.world.clearance(Vector2(shaft.x, y), FlightWorld.RADIUS, 0.0) > 100
			check(clear, "the shortened station shafts preserve uninterrupted braking clearance")
		var store := FlightProgress.new()
		store.save_path = game.progress.save_path
		game.world.reset(game.levels.back())
		game.world.state = FlightWorld.State.COMPLETE
		game.world.stars_taken.fill(true)
		store.finish(game.levels.size() - 1, game.world)
		var loaded := FlightProgress.new()
		loaded.save_path = store.save_path
		loaded.load_save()
		check(loaded.error_message.is_empty() and loaded.data.unlocked == game.levels.size()
			and loaded.data.records.has(str(game.levels.size() - 1)),
			"new flight records and progression survive save reload")
	if game.levels.size() >= 23:
		game.progress.data.records["22"] = {"time": 1.0, "score": 0, "thrusts": 0,
			"stars": 3, "medal": "GOLD", "efficient": true,
			"ghost": [[0.0, 650.0, 600.0, 0.0]],
			"all_stars_ghost": [[0.0, 650.0, 600.0, 0.0]]}
		game._launch(22, false, 42)
		check(game.best_ghost.is_empty(),
			"procedural attempts never display saved ghosts from an unrelated maze")
		var layout: Dictionary = game.world.level.duplicate(true)
		game._launch(22, false, 42)
		check(game.world.level == layout, "an explicit procedural seed reproduces the complete layout")
		game._on_action("retry", 0)
		check(game.flight_seed == 42 and game.world.level.walls == layout.walls,
			"manual retries preserve the procedural seed for learning the route")
		game._on_action("new_maze", 0)
		check(game.flight_seed != 42 and game.world.level.walls != layout.walls,
			"the explicit new-maze action generates a different course")
		layout = game.world.level.duplicate(true)
		game.world.state = FlightWorld.State.DEAD
		game._restart_after_death()
		check(game.world.level.walls == layout.walls and game.world.level.course_seed == game.flight_seed,
			"automatic crash retries preserve the maze and displayed seed")
		game.progress.data.settings.practice = true
		game._launch(22, false, 42)
		game.world.position = game.world.level.checkpoints[0]
		game.world.step(DT, false, false)
		layout = game.world.level.duplicate(true)
		game.world.state = FlightWorld.State.DEAD
		game._restart_after_death()
		check(game.world.level == layout and game.flight_seed == 42
			and game.world.state == FlightWorld.State.FLYING,
			"practice checkpoint respawns preserve the maze containing the checkpoint")
	display.free()
	if FileAccess.file_exists(temporary_save + "-open-log"):
		DirAccess.remove_absolute(temporary_save + "-open-log")

func _test_spiral_route() -> void:
	var levels := Campaign.all()
	if levels.size() < 22:
		check(false, "spiral maze is available as flight twenty-two")
		return
	var w := FlightWorld.new()
	w.reset(levels[21])
	var from := w.position
	var clear_route := true
	for target: Vector2 in w.level.route:
		for step in range(101):
			clear_route = clear_route and w.clearance(from.lerp(target, step / 100.0),
				FlightWorld.RADIUS, 0.0) > 100
		from = target
	check(clear_route, "spiral route leaves generous clearance around every inward turn")
	w.angle = (w.level.exit - w.position).angle()
	for frame in range(1200):
		w.step(DT, true, true)
		if w.state != FlightWorld.State.FLYING:
			break
	check(w.state == FlightWorld.State.DEAD,
		"spiral walls prevent a direct flight from the outer entrance to the central exit")

func _test_procedural_course() -> void:
	var levels := Campaign.all()
	if levels.size() < 23:
		check(false, "procedural room maze is available as flight twenty-three")
		return
	var largest_area := 0.0
	for level: Dictionary in levels.slice(0, 22):
		largest_area = maxf(largest_area, level.bounds.get_area())
	for seed_value in range(16):
		var w := FlightWorld.new()
		w.reset(levels[22], false, false, seed_value)
		check(w.level.bounds.get_area() > largest_area
			and w.level.bounds.has_point(w.level.start) and w.level.bounds.has_point(w.level.exit),
			"the compact expedition remains larger than authored flights with safe start and exit")
		var reached: Array[int] = [0]
		var cursor := 0
		while cursor < reached.size():
			for link: Vector2i in w.level.room_links:
				var next := link.y if link.x == reached[cursor] else link.x if link.y == reached[cursor] else -1
				if next >= 0 and not reached.has(next):
					reached.append(next)
			cursor += 1
		check(reached.size() == w.level.rooms.size(), "every generated room connects to the launch room")
		var waypoint := 0
		for frame in range(45000):
			var target: Vector2 = w.level.star_route[waypoint]
			var input := _pilot(w, target, 180.0, true)
			w.step(DT, bool(input.x), bool(input.y))
			if w.state != FlightWorld.State.FLYING:
				break
			if w.position.distance_to(target) < 20 and w.velocity.length() < 95:
				waypoint = mini(waypoint + 1, w.level.star_route.size() - 1)
		check(w.state == FlightWorld.State.COMPLETE and w.collected_count() == 3,
			"procedural seed %d completes its all-star route with real inputs (%s, %.1fs, %.1f%% fuel)" % [
				seed_value, FlightWorld.State.keys()[w.state], w.elapsed, w.fuel])
		check(w.medal() == "GOLD", "procedural seed %d has achievable layout-adjusted medal targets" % seed_value)
		var length := 0.0
		var previous: Vector2 = w.level.start
		for point: Vector2 in w.level.star_route:
			length += previous.distance_to(point)
			previous = point
		print("PROCEDURAL %d: %.2fs / %.0fm route / %d waypoints / %d rooms" % [
			seed_value, w.elapsed, length, w.level.star_route.size(), w.level.route.size()])

func _route_target(w: FlightWorld, waypoint: Vector2) -> Vector2:
	var index: int = w.level.stars.find(waypoint)
	return w.star_position(index) if index >= 0 else waypoint

func _pilot(w: FlightWorld, target: Vector2, cruise: float, stop: bool) -> Vector2i:
	var to_target := target - w.position
	var speed := minf(cruise, to_target.length() * 0.65) if stop else minf(cruise, sqrt(to_target.length() * FlightWorld.THRUST) * 0.65)
	var desired_velocity := to_target.normalized() * speed
	var acceleration := (desired_velocity - w.velocity) * 1.8
	for well: Dictionary in w.level.gravity:
		var to_well: Vector2 = well.position - w.position
		if to_well.length() < float(well.get("range", 600)):
			acceleration -= to_well.normalized() * float(well.strength) / maxf(to_well.length_squared(), 6400)
	if acceleration.length() < 13.0:
		return Vector2i.ZERO
	var difference := wrapf(acceleration.angle() - w.angle, -PI, PI)
	if absf(difference) <= 0.09:
		return Vector2i.ONE
	return Vector2i(1, 0) if difference < 0 else Vector2i(0, 1)

func _test_opening_routes() -> void:
	var levels := Campaign.all()
	var runway := FlightWorld.new()
	runway.reset(levels[0])
	for frame in range(900):
		runway.step(DT, frame < 132, frame < 132)
		if runway.state != FlightWorld.State.FLYING:
			break
	check(runway.state == FlightWorld.State.FLYING and runway.collected_count() == 2 and runway.coast_time > 2.0
		and runway.flow_awards.get("coast", false),
		"first lesson teaches a moving coast, but the offset third star now requires a turn")
	for direction: Vector2 in [Vector2.RIGHT, (levels[1].exit - levels[1].start).normalized()]:
		var shortcut := FlightWorld.new()
		shortcut.reset(levels[1])
		shortcut.angle = direction.angle()
		for frame in range(3600):
			shortcut.step(DT, frame < 132, frame < 132)
			if shortcut.state != FlightWorld.State.FLYING:
				break
		check(shortcut.state == FlightWorld.State.DEAD,
			"second lesson geometry blocks a straight burst along the runway or start-exit diagonal")
	var approach := FlightWorld.new()
	approach.reset(levels[2])
	var coach: Node = load("res://scripts/main.gd").new()
	coach.world = approach
	coach.level_index = 2
	coach.flight_started = true
	var waypoint := 0
	var braking := 0.0
	var longest_braking := 0.0
	var lost_speed := 0.0
	var most_lost := 0.0
	var brake_frames := 0
	for frame in range(18000):
		var route: Array = approach.level.route
		var target: Vector2 = route[waypoint]
		if waypoint < route.size() - 1 and approach.position.distance_to(target) < 105:
			waypoint += 1
			target = route[waypoint]
		var input := _pilot(approach, target, 300.0, waypoint == route.size() - 1)
		# A human-sized launch, coasting half-turn and brake before handing back to the route pilot.
		if frame < 168:
			input = Vector2i.ONE
		elif frame < 294:
			input = Vector2i(0, 1)
		elif approach.position.x < 1400 and brake_frames == 0:
			input = Vector2i.ZERO
		elif brake_frames < 96:
			input = Vector2i.ONE
			brake_frames += 1
		var before := approach.velocity.length()
		approach.step(DT, bool(input.x), bool(input.y))
		coach.left_down = bool(input.x)
		coach.right_down = bool(input.y)
		coach._update_tutorial(DT)
		if approach.thrusting and before > approach.velocity.length() and Vector2.from_angle(approach.angle).dot(approach.velocity.normalized()) < -0.75:
			braking += DT
			lost_speed += before - approach.velocity.length()
			longest_braking = maxf(longest_braking, braking)
			most_lost = maxf(most_lost, lost_speed)
		else:
			braking = 0.0
			lost_speed = 0.0
		if approach.state != FlightWorld.State.FLYING:
			break
	check(approach.state == FlightWorld.State.COMPLETE and longest_braking >= 0.35 and most_lost >= 60,
		"third authored approach supports completion with sustained powered counter-thrust: %s / %.2fs / %.1fm/s" % [
			FlightWorld.State.keys()[approach.state], longest_braking, most_lost])
	check(coach.tutorial_step == 6, "third lesson recognizes launch, moving coast, reversal and braking in real flight")
	coach.pilot.free()
	coach.free()

func _test_interface_and_focus() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var display := scene.instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	(display.get_node("Output") as TextureRect).position = Vector2(3124, -634)
	game.progress.save_path = temporary_save
	root.add_child(display)
	game.progress.data.all_levels_unlocked = true
	check(game.screens == ["title"] and game.ui.screen == "title",
		"launch reaches the main menu immediately without playing the campaign story")
	game._on_action("replay_intro", 0)
	game._key_changed(0, true)
	check(game.screens.back() == "startup" and game.ui.selected == 0,
		"story Shift presses cannot navigate the hidden main menu")
	game._key_changed(1, true)
	(game.ui.root.get_child(0) as FlightStartup)._process(0.9)
	check((game.ui.root.get_child(0) as FlightStartup).cutscene == 0,
		"game input routes both Shift keys to story skipping")
	game._lose_focus()
	var story := game.ui.root.get_child(0) as FlightStartup
	story._process(8.0)
	story._process(9.0)
	check(game.screens.back() == "startup" and story.stage == "terminal",
		"the restored installer runs after the cockpit transmission instead of opening the menu early")
	story._process(26.0)
	check(game.screens.back() == "title" and not game.left_down and not game.right_down,
		"story completion opens the main menu with cleared flight inputs")
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	check(display.output.get_rect() == Rect2(Vector2.ZERO, display.size),
		"CRT output fills the display even when moved accidentally in the editor")
	check(display.effects_enabled and game.ui.crt.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"CRT finish is enabled and the output does not consume GUI events")
	var title_labels: Array[Node] = game.ui.root.find_children("*", "Label", true, false)
	check(title_labels.size() == 1
		and (title_labels[0] as Label).text == "A SOAP (Space Opera and Parody)"
		and game.ui.buttons.size() == 7 and game.ui.buttons.back().text == "07    EXIT GAME",
		"the main menu offers seven actions and only the SOAP subtitle, with no text below Exit")
	var credits_option: Button
	for button: Button in game.ui.buttons:
		if button.text.ends_with("CREDITS"):
			credits_option = button
	check(credits_option != null, "the main menu includes a Credits option")
	if credits_option != null:
		game.ui.focus_option(game.ui.buttons.find(credits_option))
		game._key_changed(1, true)
		check(game.screens == ["title", "credits"] and game.ui.screen == "credits",
			"Right Shift opens credits without launching or exiting the game")
		game._key_changed(1, true)
		check(game.ui.screen == "credits", "a held opening Shift cannot dismiss credits")
		game._key_changed(1, false)
		await process_frame
		var credits := ""
		for label: Node in game.ui.root.find_children("*", "Label", true, false):
			credits += (label as Label).text + "\n"
		for line: String in ["Created for GitHub Game Off 2026", "Vibing: @leereilly",
			"Testing: @callumreilly", "Crafting: GitHub Copilot CLI, ChatGPT Sol 6.1"]:
			check(credits.contains(line), "credits include " + line)
		check(game.ui.buttons.size() == 1 and game.ui.buttons[0].has_focus(),
			"credits focus their return-to-menu action")
		game._advance_attract(20)
		check(game.ui.screen == "credits", "the idle carousel never interrupts credits")
		game._key_changed(1, true)
		game._key_changed(1, false)
		check(game.screens == ["title"] and game.ui.screen == "title",
			"Right Shift returns from credits to the main menu")
		for button: Button in game.ui.buttons:
			if button.text.ends_with("CREDITS"):
				button.pressed.emit()
				break
		var escape_credits := InputEventKey.new()
		escape_credits.physical_keycode = KEY_ESCAPE
		escape_credits.pressed = true
		game._input(escape_credits)
		check(game.screens == ["title"], "Escape returns from credits without opening the exit prompt")
	game.progress.data.campaign_intro_seen = true
	game._on_action("play", 0)
	game._finish_startup()
	check(game.screens.back() == "pilot" and game.ui.root.get_child(0) is CampaignPilotPrompt,
		"starting a campaign prompts for a username before launching")
	game._key_changed(0, true)
	game._key_changed(1, true)
	check(not game.left_down and not game.right_down and game.screens.back() == "pilot",
		"username-entry Shift keys cannot navigate menus or arm flight controls")
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._guest()
	check(game.screens.back() == "game" and not game.world.endless,
		"guest confirmation launches the selected campaign")
	game._on_action("title", 0)
	game._on_action("levels", 0)
	game._on_action("level", 0)
	game._finish_startup()
	check(game.screens.back() == "pilot", "selecting a campaign flight prompts again")
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._dismiss_security_notice()
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._cancel()
	check(game.screens.back() == "levels", "cancelling username entry returns to the flight selector")
	game._on_action("back", 0)
	game.pilot.login = "a".repeat(39)
	var portrait := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	portrait.fill(Color.WHITE)
	game.pilot.avatar = GitHubPilot.amber_avatar(portrait)
	game.ui.title(game.progress)
	check(game.ui.root.find_child("PilotBadge", true, false) == null,
		"the clean main menu omits the gameplay identity")
	game.ui.game_hud(game.levels[18], 18, false, false)
	check(game.ui.root.find_child("BuildVersion", true, false) == null,
		"the removed main-menu version does not appear in gameplay")
	await process_frame
	await process_frame
	var badge := game.ui.root.find_child("PilotBadge", true, false) as Control
	var handle := game.ui.root.find_child("PilotHandle", true, false) as Label
	var world_text := false
	var level_text := false
	for item: Node in game.ui.root.find_children("*", "Label", true, false):
		var caption := item as Label
		world_text = world_text or caption.text.begins_with("19 / ")
		level_text = level_text or caption.text == game.levels[18].name
	check(world_text and level_text and badge.get_global_rect().position.x < 100.0
		and badge.get_global_rect().position.y < 100.0
		and badge.get_global_rect().end.x < game.ui.hud.time.get_global_rect().position.x
		and badge.get_global_rect().end.y < game.ui.toast.get_global_rect().position.y
		and handle.size.x <= 330.0,
		"the longest GitHub handle fits the gameplay HUD without losing world, level or telemetry text (world=%s level=%s badge=%s handle=%s time=%s)" % [
			world_text, level_text, badge.get_global_rect(), handle.size, game.ui.hud.time.get_global_rect()])
	game.pilot.avatar = null
	game.pilot.avatar_updated.emit()
	check(not game.ui.pilot_avatar.visible and handle.text == "@" + game.pilot.login,
		"an unavailable avatar keeps the pilot handle readable")
	game.pilot.avatar = GitHubPilot.amber_avatar(portrait)
	game.pilot.avatar_updated.emit()
	check(game.ui.pilot_avatar.visible and game.ui.pilot_avatar.texture == game.pilot.avatar,
		"an avatar arriving during gameplay updates its existing top-left badge")
	game.ui.game_hud(Campaign.endless_level(), 0, true, false)
	check(game.ui.root.find_child("PilotBadge", true, false) != null,
		"endless gameplay also includes the pilot identity")
	game.pilot.guest()
	game.ui.game_hud(game.levels[0], 0, false, false)
	check(game.ui.root.find_child("PilotBadge", true, false) == null,
		"guest gameplay keeps the original flight header without an empty avatar slot")
	game.ui.touch_controls = true
	game.ui.game_hud(game.levels[0], 0, false, false)
	game._emit_hud()
	check(not game.ui.tutorial.text.contains("SHIFT") and game.ui.tutorial.text.contains("HALVES")
		and game.ui.thrust_left.text.contains("LEFT HALF") and game.ui.thrust_right.text.contains("RIGHT HALF"),
		"mobile gameplay explains touch halves instead of keyboard controls")
	game.ui.exit_view()
	check(game.ui.buttons[0].text == "YES" and game.ui.buttons[1].text == "NO",
		"mobile exit confirmation labels the tappable buttons without inactive half-screen shortcuts")
	var touch_story: FlightStartup = game.ui.startup_view()
	touch_story.cutscene = 2
	touch_story._show_cutscene()
	touch_story._elapsed = 8.0
	touch_story._update_installation()
	check(touch_story.touch_controls and not touch_story.skip_hint.text.contains("SHIFT")
		and not touch_story.output.text.contains("Shift-key"),
		"mobile story instructions and installer output use touch terminology")
	game.ui.touch_controls = false
	game.ui.title(game.progress)
	game._change_setting(5)
	check(not display.effects_enabled, "high contrast removes CRT shading for a clean display")
	game._change_setting(5)
	game.ui.title(game.progress)
	check(display.effects_enabled, "turning high contrast off restores the CRT finish outside settings")
	game._change_setting(10)
	check(is_equal_approx(float(game.ui.crt.material.get_shader_parameter("motion_blur")),
		float(game.progress.data.settings.motion_blur)), "CRT settings apply immediately")
	game._change_setting(3)
	check(is_zero_approx(float(game.ui.crt.material.get_shader_parameter("motion_blur"))),
		"reduced motion suppresses blur without changing the saved intensity")
	game._change_setting(3)
	game.progress.data.settings.scanlines = 1.0
	game._change_setting(9)
	check(is_zero_approx(float(game.progress.data.settings.scanlines))
		and is_zero_approx(float(game.ui.crt.material.get_shader_parameter("scanlines"))),
		"CRT intensity cycles from maximum to off")
	game.ui.title(game.progress)
	game.ui.buttons[3].pressed.emit()
	await process_frame
	check(game.ui.screen == "settings" and game.ui.buttons.size() == 16 and not display.effects_enabled,
		"settings includes advanced calibration and remains completely unfiltered")
	game.progress.data.settings.color_scheme = "defaultamber"
	game._apply_color_scheme()
	check(game.INK == Color("#120b08") and game.PHOSPHOR == Color("#ffe1a3")
		and game.ORANGE == Color("#ff8c24") and game.ui.TEXT == Color("#ffe1a3"),
		"Default Amber preserves original world and UI role values")
	game.ui.selected = 11
	game._key_changed(0, true)
	game._key_changed(0, false)
	game._key_changed(1, true)
	game._key_changed(1, false)
	check(game.progress.data.settings.color_scheme == "greenterminal" and game.ui.selected == 12
		and game.ui.buttons[12].text.contains("GREEN TERMINAL")
		and game.ui.buttons[12].has_focus(), "Shift navigation cycles and retains focus on the saved scheme")
	check(absf(wrapf(game.INK.h - game.PHOSPHOR.h, -0.5, 0.5)) < 0.01
		and game.INK.v < 0.06 and game.INK.a == 1.0 and game.PHOSPHOR == Color("#75ff85")
		and absf(wrapf(game.ORANGE.h - game.PHOSPHOR.h, -0.5, 0.5)) < 0.01
		and absf(wrapf(game.REWARD.h - game.PHOSPHOR.h, -0.5, 0.5)) < 0.01
		and game.ui.TEXT == game.PHOSPHOR
		and game.ui.buttons[12].get_theme_color("font_color") == game.ui.TEXT,
		"selection immediately applies one theme hue to gameplay roles and menu styling")
	var theme_save := FlightProgress.new()
	theme_save.save_path = temporary_save
	theme_save.load_save()
	check(theme_save.data.settings.color_scheme == "greenterminal", "the settings action persists the selected scheme")
	for i in range(10):
		game.ui.buttons[12].pressed.emit()
	check(game.progress.data.settings.color_scheme == "defaultamber"
		and game.INK == Color("#120b08") and game.ui.MUTED == Color("#c6945d"),
		"mouse activation reaches every scheme and wraps back to unchanged amber")
	await process_frame
	await process_frame
	_click_curved_button(game, game.ui.buttons[12])
	await process_frame
	check(game.progress.data.settings.color_scheme == "greenterminal"
		and game.ui.selected == 12, "a real mouse click cycles the visible theme option exactly once (%s / %s)" % [
			game.progress.data.settings.color_scheme, game.ui.buttons[12].get_global_rect()])
	for i in range(10):
		game.ui.buttons[12].pressed.emit()
	game._on_action("audio", 0)
	check(game.ui.screen == "audio" and not display.effects_enabled,
		"AUDIO controls open in an unfiltered settings page")
	game._on_action("audio_page", 3 + ArcadeAudioProfile.PATCHES.keys().find("star"))
	var sound_volume: float = game.progress.data.settings.sound_star_volume
	game._change_audio_setting("sound_star_volume")
	check(game.progress.data.settings.sound_star_volume != sound_volume and game.ui.screen == "audio",
		"individual sound controls save and retain their tuning page")
	game._on_action("audio_preset", 2)
	check(game.progress.data.settings.audio_preset == 2.0 and game.progress.data.settings.bitcrusher > 0.5,
		"Broken Speaker preset applies its distortion and bandwidth character")
	game._on_action("audio_preset", 1)
	game._on_action("back", 0)
	game._on_action("crt", 0)
	check(game.ui.screen == "crt" and not display.effects_enabled,
		"advanced calibration remains unfiltered for readable labels and reliable clicks")
	game._on_action("crt_page", 4)
	var persistence_index := CRTProfile.PARAMETERS.keys().find("persistence_enabled")
	var enabled_before: bool = game.progress.data.settings.persistence_enabled
	game._on_action("crt_setting", persistence_index)
	check(game.progress.data.settings.persistence_enabled != enabled_before and game.ui.crt_page == 4,
		"individual calibration effects toggle without leaving their page")
	game._on_action("crt_setting", persistence_index)
	game._on_action("back", 0)
	check(game.ui.screen == "settings", "leaving calibration returns to settings, not the title")
	game._on_action("back", 0)
	await process_frame
	await _test_curved_pointer(game)
	game._key_changed(0, true)
	game._key_changed(0, false)
	check(game.ui.selected == 1, "left Shift navigates the main menu")
	game._key_changed(1, true)
	game._key_changed(1, false)
	check(game.world.endless and game.screens.back() == "game", "right Shift confirms without a mouse")
	check(game.audio.music.stream is AudioStreamMP3, "launching endless selects its soundtrack")
	game._launch(0, false)
	check(game.audio.music.stream == game.audio.sounds.music_loop,
		"launching campaign after endless restores cabinet music")
	_test_crt_lifecycle(display)
	game._physics_process(DT)
	game._key_changed(0, true)
	game._key_changed(1, true)
	for i in range(60):
		game._physics_process(DT)
	check(game.world.velocity.length() > 140.0, "game input layer forwards both physical Shift states to thrust")
	game._process(DT)
	var motion: Vector2 = game.ui.crt.material.get_shader_parameter("motion_vector")
	check(motion.length() > 0.0, "flight movement drives directional screen blur")
	game._key_changed(1, false)
	game._physics_process(DT)
	check(game.world.turning == -1, "game input layer preserves remaining key on release")
	game._lose_focus()
	check(not game.left_down and not game.right_down and game.screens.back() == "pause", "focus loss clears both inputs and safely pauses")
	game._process(DT)
	motion = game.ui.crt.material.get_shader_parameter("motion_vector")
	check(motion == Vector2.ZERO, "pausing clears motion blur instead of smearing menus")
	var position_before: Vector2 = game.world.position
	game._physics_process(DT)
	check(game.world.position == position_before, "paused simulation does not move")
	game._on_action("resume", 0)
	game._physics_process(DT)
	check(game.screens.back() == "game" and not game.world.thrusting, "resume cannot inherit stuck thrust")
	_test_native_shift_release(game)
	_test_escape_navigation(game, display)
	game._on_action("settings", 0)
	game._on_action("back", 0)
	game._launch(0, true, 42)
	var course_geometry: Dictionary = game.world.level.duplicate(true)
	var course_seed: int = game.flight_seed
	game.world.step(DT, true, true)
	game._on_action("retry", 0)
	check(game.flight_seed == course_seed and game.world.level == course_geometry,
		"retry freezes the launched endless seed and every generated geometry array")
	game._on_action("new_course", 0)
	check(game.world.endless and game.flight_seed != course_seed,
		"new normal course generates a new endless seed")
	game._launch(2, false)
	game.flight_started = true
	for step: int in [4, 5, 6]:
		game.tutorial_step = step
		check(game._prompt().contains("BOTH SHIFTS") and not game._prompt().contains("opposite"),
			"stationary coaching requests thrust even after reversal or lesson completion")
	game.tutorial_step = 5
	game.brake_start_speed = 0
	game.world.velocity = Vector2(30, 0)
	game.world.angle = PI
	game.world.thrusting = true
	for i in range(60):
		game._update_tutorial(DT)
	check(game.tutorial_step == 5, "low speed alone cannot complete the braking lesson")
	game.brake_start_speed = 240
	for i in range(60):
		game.world.velocity = Vector2(240 - i * 2, 0)
		game._update_tutorial(DT)
	check(game.tutorial_step == 6, "sustained actual counter-thrust speed reduction completes the nonblocking lesson")
	game._restart_after_death()
	check(game.tutorial_step == 0 and game.tutorial_clock == 0 and game.brake_start_speed == 0
		and not game._prompt().contains("opposite"),
		"automatic retry clears braking evidence and coaches thrust at rest")
	game.world.practice = true
	game.world.position = game.world.level.checkpoints[0]
	game.world.step(DT, false, false)
	game.tutorial_step = 5
	game.tutorial_clock = 0.3
	game.brake_start_speed = 300
	game._restart_after_death()
	check(game.world.checkpoint >= 0 and game.tutorial_step == 0 and game.brake_start_speed == 0,
		"practice checkpoint retry resets lesson context as well as motion")
	game._launch(0, false)
	game.flight_started = true
	game.world.velocity = Vector2(180, 0)
	game.world.thrusting = true
	for i in range(24):
		game._update_tutorial(DT)
	game.world.thrusting = false
	game.left_down = false
	game.right_down = false
	for i in range(60):
		game._update_tutorial(DT)
	check(game.tutorial_step == 6, "runway lesson recognizes a burn and moving coast without arbitrary turns")
	game._launch(1, false)
	game.flight_started = true
	game.world.velocity = Vector2(180, 0)
	game.world.thrusting = true
	for i in range(24):
		game._update_tutorial(DT)
	game.world.thrusting = false
	game.right_down = true
	for i in range(48):
		game.world.angle += FlightWorld.TURN_SPEED * DT
		game._update_tutorial(DT)
	check(game.tutorial_step == 6, "dogleg lesson accepts meaningful right-only turning while moving")
	game._launch(2, false)
	game.flight_started = true
	game.tutorial_step = 5
	game.world.angle = PI
	game.world.thrusting = true
	for i in range(30):
		game.world.velocity = Vector2(260 - i, 0)
		game._update_tutorial(DT)
	game.world.thrusting = false
	game._update_tutorial(DT)
	check(game.tutorial_clock == 0 and game.brake_start_speed == 0,
		"interrupted counter-thrust discards accumulated slowing evidence")
	game.world.thrusting = true
	for i in range(50):
		game.world.velocity = Vector2(230 - i * 0.2, 0)
		game._update_tutorial(DT)
	check(game.tutorial_step == 5, "separate small braking pulses cannot borrow earlier slowing")
	game._launch(0, false)
	game._emit_hud()
	check(not game.ui.hud.has("score") and not game.ui.hud.has("streak") and not game.ui.hud.has("goals")
		and not game.ui.hud.speed.text.contains(" / "),
		"campaign live HUD keeps speed but omits score, streak, distance and mastery clutter")
	game._feedback({"type": "star", "position": game.world.position, "points": 200})
	check(not game.notice_text.contains("+"), "campaign star notice omits scoring spam")
	game._feedback({"type": "near", "position": game.world.position})
	check(not game.notice_text.contains("STREAK"), "campaign close-call notice omits multipliers")
	game._launch(0, true, 123)
	game._emit_hud()
	check(game.ui.hud.has("score") and game.ui.hud.has("streak") and game.ui.hud.speed.text.contains(" / "),
		"endless retains score, streak and distance telemetry")
	game._feedback({"type": "star", "position": game.world.position, "points": 200})
	check(game.notice_text.contains("+200"), "endless star notice retains points")
	game._launch(2, false)
	game.world.state = FlightWorld.State.DEAD
	game._feedback({"type": "death", "position": game.world.position, "reason": "HULL BREACH", "impact_speed": 300.0})
	for i in range(12):
		game._process(0.05)
	check(game.world.state == FlightWorld.State.FLYING and game.notice_timer > 3
		and game.notice_text == "Your emergency contact has unsubscribed.",
		"generic crash quip survives the half-second automatic retry")
	for reason: String in ["CARGO LOST", "OUT OF FUEL", "THE STORM CAUGHT UP"]:
		check(FlightWorld.failure_advice(reason, 0) != FlightWorld.failure_advice("HULL BREACH", 0),
			"failure coaching is contextual for " + reason)
	game._launch(3, false)
	game.world.position = game.world.level.exit - Vector2(200, 0)
	game.world.velocity = Vector2(160, 0)
	game.world.level.walls = [Rect2(game.world.position + Vector2(12, -30), Vector2(30, 60))]
	game.world.step(DT, false, false)
	check(game.world.state == FlightWorld.State.DEAD, "fast precision-bay approach produces a real collision")
	game._feedback(game.world.events.back())
	check(game.notice_text == "Whoah! Slow down there, cowboy!",
		"fast collision beside a speed-limited dock uses the requested message")
	for i in range(12):
		game._process(0.05)
	check(game.world.state == FlightWorld.State.FLYING and game.notice_timer > 3
		and game.notice_text == "Whoah! Slow down there, cowboy!",
		"docking crash message survives the existing automatic retry")
	for scenario: Dictionary in [
		{"flight": 0, "distance": 200, "speed": 300, "reason": "HULL BREACH", "cowboy": false},
		{"flight": 3, "distance": 351, "speed": 300, "reason": "HULL BREACH", "cowboy": false},
		{"flight": 3, "distance": 200, "speed": 95, "reason": "HULL BREACH", "cowboy": false},
		{"flight": 12, "distance": 200, "speed": 160, "reason": "CARGO LOST", "cowboy": true},
		{"flight": 3, "distance": 200, "speed": 300, "reason": "OUT OF FUEL", "cowboy": false}]:
		game._launch(int(scenario.flight), false)
		var dock: Vector2 = game.world.level.get("delivery", game.world.level.exit)
		game._feedback({"type": "death", "position": dock + Vector2(scenario.distance, 0),
			"reason": scenario.reason, "impact_speed": scenario.speed})
		check((game.notice_text == "Whoah! Slow down there, cowboy!") == scenario.cowboy,
			"docking feedback preserves normal-exit, distance, speed, cargo, and failure-reason distinctions: %s" % scenario)
	game._launch(0, false)
	var repeated_wall := Rect2(game.world.position + Vector2(12, -30), Vector2(30, 60))
	for attempt in range(2):
		game.world.level.walls = [repeated_wall]
		game.world.velocity = Vector2(300, 0)
		game.world.step(DT, false, false)
		game._feedback(game.world.events.back())
		check(game.notice_text == ("Closed casket. Open throttle." if attempt == 0
			else "Returning customer! The wall remembers you."),
			"real wall collision remembers the obstacle across automatic retry %d" % attempt)
		game._restart_after_death()
	game._launch(0, false)
	game.world.level.walls = [repeated_wall]
	game.world.velocity = Vector2(300, 0)
	game.world.step(DT, false, false)
	game._feedback(game.world.events.back())
	check(game.notice_text == "Closed casket. Open throttle.", "new launch forgets previous wall crashes")
	game._on_action("title", 0)
	await process_frame
	check(game.audio.music.stream == game.audio.sounds.music_loop,
		"returning from endless to the title restores cabinet music")
	check(game.ui.buttons.size() == 7 and game.ui.buttons.back().text == "07    EXIT GAME",
		"menu reconstruction preserves campaign, endless, flight log, settings, high scores, credits and exit")
	game.progress.data.settings.color_scheme = "greenterminal"
	game.progress.save()
	display.queue_free()
	await process_frame
	var restored_display := scene.instantiate() as CRTDisplay
	var restored_game := restored_display.get_node("Source/Game")
	restored_game.progress.save_path = temporary_save
	root.add_child(restored_display)
	check(restored_game.PHOSPHOR == Color("#75ff85")
		and restored_game.ui.TEXT == Color("#75ff85") and restored_game.ui.screen == "title"
		and restored_display.material_crt.get_shader_parameter("glass_color") == Vector3.ONE,
		"a newly launched scene restores the saved palette before startup, UI and CRT drawing")
	restored_game._launch(0, false)
	check(restored_game.ui.hud.time.get_theme_color("font_color") == Color("#75ff85"),
		"the restored palette follows startup through menus into the actual flight HUD")
	restored_display.queue_free()
	await process_frame

func _test_escape_navigation(game: Node, display: CRTDisplay) -> void:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	display._input(escape)
	check(game.screens == ["game", "pause"] and game.ui.screen == "pause",
		"Escape reaches the game viewport and opens the pause menu during flight")
	var position_before: Vector2 = game.world.position
	game._physics_process(DT)
	check(game.world.position == position_before, "Escape pauses the actual flight simulation")
	escape.echo = true
	display._input(escape)
	escape.echo = false
	escape.pressed = false
	display._input(escape)
	check(game.screens == ["game", "pause"], "Escape repeats and release cannot immediately resume")
	escape.pressed = true
	game._on_action("settings", 0)
	for submenu: String in ["audio", "crt"]:
		game._on_action(submenu, 0)
		display._input(escape)
		check(game.screens == ["game", "pause", "settings"] and game.ui.screen == "settings",
			"Escape returns from %s to its parent settings menu" % submenu)
	display._input(escape)
	check(game.screens == ["game", "pause"] and game.ui.screen == "pause",
		"Escape returns from settings to pause without resuming flight")
	display._input(escape)
	check(game.screens == ["game"] and game.ui.screen == "game" and not game.input_armed,
		"Escape resumes from pause with flight input safely disarmed")
	game._on_action("title", 0)
	game._on_action("levels", 0)
	game._on_action("level", 1)
	display._input(escape)
	check(game.ui.screen == "pilot"
		and not is_instance_valid((game.ui.root.get_child(0) as CampaignPilotPrompt).security_notice),
		"Escape dismisses the security notice without leaving username entry")
	display._input(escape)
	check(game.screens == ["title", "levels"] and game.ui.screen == "levels",
		"Escape cancels username entry and returns to the flight selector")
	display._input(escape)
	check(game.screens == ["title"] and game.ui.screen == "title",
		"Escape returns from the flight selector to the main menu")
	display._input(escape)
	check(game.screens == ["title", "exit"] and game.ui.screen == "exit",
		"Escape at the main menu prompts to exit")
	display._input(escape)
	check(game.screens == ["title"] and game.ui.screen == "title",
		"Escape cancels the exit prompt and returns to the main menu")
	game._launch(0, false)

func _test_exit_confirmation() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var display := scene.instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.pilot.free()
	game.set_script(StubExitGame)
	game.progress.save_path = temporary_save
	root.add_child(display)
	game._finish_startup()
	game.set_process(false)
	game.set_physics_process(false)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	display._input(escape)
	check(game.ui.screen == "exit" and game.ui.buttons[1].has_focus() and game.exit_requests == 0,
		"Escape opens the exit confirmation with No focused, without quitting")
	escape.echo = true
	display._input(escape)
	escape.echo = false
	escape.pressed = false
	display._input(escape)
	check(game.ui.screen == "exit", "Escape repeat and release leave the confirmation open")
	game._key_changed(1, true)
	game._key_changed(1, false)
	check(game.screens == ["title"] and game.exit_requests == 0,
		"Right Shift means No and returns to the main menu without quitting")
	game.ui.selected = game.ui.buttons.size() - 1
	game._key_changed(1, true)
	check(game.ui.screen == "exit" and game.exit_requests == 0,
		"Shift confirmation of Exit Game opens the prompt instead of immediately quitting")
	game._key_changed(1, true)
	check(game.ui.screen == "exit", "held opening Shift cannot answer the exit prompt")
	game._key_changed(1, false)
	game._key_changed(0, true)
	game._key_changed(0, true)
	game._key_changed(0, false)
	check(game.exit_requests == 1, "Left Shift means Yes and requests the existing save-and-shutdown path once")
	game._on_action("back", 0)
	game.ui.buttons.back().pressed.emit()
	game.ui.buttons[1].pressed.emit()
	check(game.screens == ["title"] and game.exit_requests == 1,
		"mouse activation opens Exit Game and No cancels")
	game.ui.buttons.back().pressed.emit()
	game.ui.buttons[0].pressed.emit()
	check(game.exit_requests == 2, "mouse Yes requests the same shutdown path as Left Shift")
	await process_frame
	game._on_action("back", 0)
	await process_frame
	for button: Button in game.ui.buttons:
		check(button.get_global_rect().end.y < 875,
			"main menu option remains above the footer: " + button.text)
	display.queue_free()
	await process_frame

func _test_campaign_story_flow() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var display := scene.instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.progress.save_path = temporary_save
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	check(game.screens == ["title"], "campaign story is not a startup gate")
	if game.screens != ["title"]:
		display.queue_free()
		await process_frame
		return
	game.progress.data.campaign_intro_seen = false
	game.progress.data.unlocked = 1
	game.ui.title(game.progress)
	check(game.ui.buttons[0].text.contains("PLAY CAMPAIGN"), "new campaigns offer Play Campaign")
	game.ui.buttons[0].pressed.emit()
	check(game.ui.screen == "startup", "first campaign play starts its introduction")
	var story := game.ui.root.get_child(0) as FlightStartup
	check(story.skip_hint.text.contains("ESC"), "story visibly explains Escape as well as the Shift skip shortcut")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	display._input(escape)
	check(game.ui.screen == "pilot" and game.progress.data.campaign_intro_seen,
		"Escape skips the introduction and continues to the existing optional campaign identity prompt")
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._guest()
	check(game.screens == ["game"] and game.level_index == 0 and not game.input_armed
		and game.tutorial_step == 0 and not game.world.endless,
		"skipping launches the first campaign flight safely with its tutorial intact")
	var reloaded := FlightProgress.new()
	reloaded.save_path = temporary_save
	reloaded.load_save()
	check(reloaded.data.campaign_intro_seen, "skipping is remembered across save reloads")
	game._on_action("title", 0)
	check(game.ui.buttons[0].text.contains("CONTINUE CAMPAIGN"), "returning players see Continue Campaign")
	game.ui.buttons[0].pressed.emit()
	check(game.ui.screen == "startup", "Continue Campaign at level one replays the introduction even after it was seen")
	game._finish_startup()
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._dismiss_security_notice()
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._cancel()
	game._on_action("levels", 0)
	game._on_action("level", 0)
	check(game.ui.screen == "startup", "selecting level one in an existing campaign always shows its cutscenes")
	if game.ui.screen == "startup":
		story = game.ui.root.get_child(0) as FlightStartup
		for duration: float in [8.0, 8.0, 9.0, 26.0]:
			story._process(duration)
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._guest()
	check(game.ui.screen == "game" and game.level_index == 0,
		"watching the cutscenes from the flight selector launches level one")
	game._on_action("retry", 0)
	check(game.ui.screen == "game", "retrying level one does not interrupt gameplay with cutscenes")
	game._on_action("title", 0)
	game.progress.data.unlocked = 2
	game.ui.title(game.progress)
	game.ui.buttons[0].pressed.emit()
	check(game.ui.screen == "pilot", "Continue Campaign at later levels still bypasses the already-seen introduction")
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._dismiss_security_notice()
	(game.ui.root.get_child(0) as CampaignPilotPrompt)._cancel()
	game._on_action("levels", 0)
	game.ui.buttons[-2].pressed.emit()
	check(game.ui.screen == "startup", "the campaign flight log offers Replay Introduction")
	story = game.ui.root.get_child(0) as FlightStartup
	for duration: float in [8.0, 8.0, 9.0, 26.0]:
		story._process(duration)
	check(game.screens == ["title", "levels"] and game.ui.screen == "levels",
		"replaying the complete introduction returns to its campaign menu without launching a flight")
	game._on_action("back", 0)
	game.progress.data.unlocked = 1
	game.progress.data.campaign_intro_seen = false
	game._on_action("endless", 0)
	check(game.ui.screen == "game" and game.world.endless and not game.progress.data.campaign_intro_seen,
		"endless bypasses both story and identity without consuming the campaign introduction")
	game._on_action("title", 0)
	game._on_action("play", 0)
	story = game.ui.root.get_child(0) as FlightStartup
	for i in range(4):
		game._key_changed(0, true)
		game._key_changed(1, true)
		story._process(0.9)
		game._key_changed(0, false)
		game._key_changed(1, false)
	check(game.ui.screen == "pilot" and game.progress.data.campaign_intro_seen
		and not game.left_down and not game.right_down,
		"holding both Shifts skips each story page and completes with cleared flight inputs")
	display.queue_free()
	await process_frame

func _test_crt_lifecycle(display: CRTDisplay) -> void:
	var values := FlightProgress.default_settings()
	display.apply_settings(values)
	display.set_screen("game")
	display._process(1.0 / 60.0)
	display._prepare_frame()
	check(not display._history_valid, "screen transitions wait for a fresh source before capturing history")
	display._process(1.0 / 60.0)
	display._prepare_frame()
	display._process(1.0 / 60.0)
	display._prepare_frame()
	check(display.history_enabled and display._history_valid, "flight enables real temporal history")
	var first_texture: Texture2D = display.material_crt.get_shader_parameter("history_texture")
	display._process(1.0 / 30.0)
	display._prepare_frame()
	check(display.material_crt.get_shader_parameter("history_texture") != first_texture,
		"phosphor feedback alternates render targets instead of sampling itself")
	var active_buffers := 0
	for buffer: SubViewport in display.buffers:
		if buffer.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			active_buffers += 1
	check(active_buffers == 1, "only one history buffer renders per frame")
	display.set_screen("pause")
	check(not display.history_enabled and not display._history_valid,
		"pausing disables feedback and invalidates lingering frames")
	check(is_equal_approx(float(display.material_crt.get_shader_parameter("burn_in")), float(values.burn_in)),
		"leaving gameplay restores the individual simulated burn-in preference")
	display.set_screen("title")
	check(float(display.material_crt.get_shader_parameter("burn_in")) == 0.0
		and display.settings.burn_in == values.burn_in,
		"the clean title suppresses ghost text without changing the saved burn-in setting")
	display.set_screen("game")
	check(float(display.material_crt.get_shader_parameter("burn_in")) == 0.0 and display.settings.burn_in == values.burn_in,
		"gameplay burn-in suppression preserves settings and the rest of the CRT profile")
	values.reduced_motion = true
	display.apply_settings(values)
	check(not display.history_enabled and not display.material_crt.get_shader_parameter("animated"),
		"reduced motion suppresses feedback and every animated signal effect")
	values.reduced_motion = false
	values.contrast = true
	display.apply_settings(values)
	check(not display.effects_enabled and not display.history_enabled,
		"high contrast bypasses all CRT processing and temporal buffers")
	display.apply_settings(FlightProgress.default_settings())
	var faults: Array[float] = []
	display.signal_glitch.connect(func(strength: float) -> void: faults.append(strength))
	display._tear_wait = 0.0
	display._process(0.01)
	check(faults.size() == 1 and float(display.material_crt.get_shader_parameter("tear_pulse")) > 0.0,
		"one controller event drives both a visible sync tear and its audio cue")
	display.set_screen("audio")
	display._process(1.0)
	check(faults.size() == 1 and not display.effects_enabled,
		"audio settings suppress fullscreen CRT faults and their crackle cues")
	display.set_screen("game")
	var old_size := display.size
	display.size = Vector2(1200, 800)
	display._resize_buffers()
	check(display.source.size == Vector2i(1200, 800) and display.buffers[0].size == Vector2i(600, 400)
		and not display._history_valid and display.output.get_rect() == Rect2(Vector2.ZERO, display.size),
		"resizing keeps the CRT output fullscreen and updates buffers without stale frames")
	display.size = old_size
	display._resize_buffers()
	check(display.display_to_content(display.size * 0.5).distance_to(Vector2(720, 450)) < 0.01,
		"resizing preserves the content-space center used by pointer input")

func _test_native_shift_release(game: Node) -> void:
	if OS.has_feature("web"):
		return
	for first_release in range(2):
		game._launch(0, false)
		game._physics_process(DT)
		_send_native_shift(game, 0, true)
		_send_native_shift(game, 1, true)
		game._physics_process(DT)
		check(game.world.thrusting and game.world.turning == 0,
			"native Shift events thrust while both keys are held")
		# macOS reports the aggregate Shift flag, even for a single-side release.
		_send_native_shift(game, first_release, OS.has_feature("macos"))
		game._physics_process(DT)
		check(not game.world.thrusting and game.world.turning == (1 if first_release == 0 else -1),
			"native release of side %d preserves only the other Shift" % first_release)
		_send_native_shift(game, 1 - first_release, false)
		var angle_before: float = game.world.angle
		for i in range(10):
			game._physics_process(DT)
		check(not game.left_down and not game.right_down and game.world.turning == 0
			and not game.world.thrusting and game.world.angle == angle_before,
			"releasing both native Shift keys stops rotation in release order %d" % first_release)
		_send_native_shift(game, first_release, true)
		game._physics_process(DT)
		check(game.world.turning == (-1 if first_release == 0 else 1),
			"native Shift can turn again after releasing both keys")
		_send_native_shift(game, first_release, false)
		game._physics_process(DT)
		check(game.world.turning == 0, "releasing a single native Shift stops rotation")

func _send_native_shift(game: Node, side: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SHIFT
	event.keycode = KEY_SHIFT
	event.location = KEY_LOCATION_LEFT if side == 0 else KEY_LOCATION_RIGHT
	event.pressed = pressed
	game.ui.display.get_viewport().push_input(event, true)

func _test_curved_pointer(game: Node) -> void:
	game.progress.data.settings.curvature = 1.0
	game.ui.apply_display_settings(game.progress.data.settings)
	var previous_volume := float(game.progress.data.settings.sfx)
	_click_curved_button(game, game.ui.buttons[3])
	await process_frame
	check(game.ui.screen == "settings" and is_equal_approx(float(game.progress.data.settings.sfx), previous_volume),
		"curved-screen clicks open settings without also activating a preference")
	if game.ui.screen == "settings":
		var previous_burn := float(game.progress.data.settings.burn_in)
		_click_curved_button(game, game.ui.buttons[8])
		await process_frame
		var expected := 0.0 if previous_burn >= 1.0 else previous_burn + 0.25
		check(is_equal_approx(float(game.progress.data.settings.burn_in), expected),
			"a curved-screen mouse click changes an intensity exactly once")
		game._on_action("back", 0)
	await process_frame

func _click_curved_button(game: Node, button: Button) -> void:
	var target := button.get_global_rect().position + Vector2(8, 8)
	var viewport_size: Vector2 = game.ui.root.size
	var display: CRTDisplay = game.ui.display
	var display_position := target / viewport_size * display.size
	for i in range(32):
		display_position += (target - display.display_to_content(display_position)) / viewport_size * display.size * 0.65
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = display_position
		click.global_position = display_position
		click.pressed = pressed
		root.push_input(click, true)
