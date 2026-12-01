extends SceneTree

const STEP := 1.0 / 120.0
const FPS := 30
const SEED := 1982
const OVERLAP := 12
const START := Vector2(220, 600)
const CENTER := Vector2(1300, 700)
const TAKES := [
	{"name": "slalom-near-misses", "period": 7.2, "speed": 290.0, "amplitude": 170.0},
	{"name": "drift-race", "period": 16.0, "speed": 0.0, "amplitude": 300.0, "minimum_speed": 140.0},
	{"name": "moving-gauntlet", "period": 6.4, "speed": 330.0, "amplitude": 195.0},
	{"name": "gravity-hairpin", "period": 8.0, "speed": 0.0, "amplitude": 0.0},
]

class CaptureGame:
	extends "res://scripts/main.gd"

	func _lose_focus() -> void:
		pass

	func _draw_navigation() -> void:
		pass

	func _draw_radar() -> void:
		pass

var output := ""

func _initialize() -> void:
	_run.call_deferred()

func _fail(message: String) -> void:
	push_error("ACTION CAPTURE: " + message)
	quit(1)

func _target(take: Dictionary, time: float) -> Dictionary:
	var omega := TAU / float(take.period)
	var phase := omega * time
	if take.name == "gravity-hairpin":
		return {"position": CENTER + Vector2(400 * cos(phase), 250 * sin(phase)),
			"velocity": Vector2(-400 * omega * sin(phase), 250 * omega * cos(phase)),
			"acceleration": Vector2(-400 * omega * omega * cos(phase), -250 * omega * omega * sin(phase))}
	if take.name == "drift-race":
		return {"position": CENTER + Vector2(650 * sin(phase), 300 * sin(2 * phase)),
			"velocity": Vector2(650 * omega * cos(phase), 600 * omega * cos(2 * phase)),
			"acceleration": Vector2(-650 * omega * omega * sin(phase), -1200 * omega * omega * sin(2 * phase))}
	if take.name == "slalom-near-misses":
		return {"position": Vector2(700 + float(take.amplitude) * sin(phase), 98000 - float(take.speed) * time),
			"velocity": Vector2(float(take.amplitude) * omega * cos(phase), -float(take.speed)),
			"acceleration": Vector2(-float(take.amplitude) * omega * omega * sin(phase), 0)}
	return {"position": START + Vector2(float(take.speed) * time, float(take.amplitude) * sin(phase)),
		"velocity": Vector2(float(take.speed), float(take.amplitude) * omega * cos(phase)),
		"acceleration": Vector2(0, -float(take.amplitude) * omega * omega * sin(phase))}

func _keys(w: FlightWorld, take: Dictionary) -> Vector2i:
	var target := _target(take, w.elapsed + STEP)
	var acceleration: Vector2 = target.acceleration + (target.position - w.position) * 2.4 \
		+ (target.velocity - w.velocity) * 2.8 + w.velocity * FlightWorld.DRAG
	for well: Dictionary in w.level.gravity:
		var delta: Vector2 = well.position - w.position
		if delta.length() < float(well.get("range", 600)):
			acceleration -= delta.normalized() * float(well.strength) / maxf(delta.length_squared(), 6400)
	if acceleration.length() < 13.0:
		return Vector2i.ZERO
	var difference := wrapf(acceleration.angle() - w.angle, -PI, PI)
	if absf(difference) <= 0.09:
		return Vector2i.ONE
	return Vector2i(1, 0) if difference < 0 else Vector2i(0, 1)

func _reset(w: FlightWorld, take: Dictionary, level: Dictionary) -> void:
	w.reset(level, true, false, SEED)
	var target := _target(take, 0)
	w.position = target.position
	w.previous_position = w.position
	w.velocity = target.velocity
	w.angle = PI if take.name == "gravity-hairpin" else 0.0

func _course(take: Dictionary) -> Dictionary:
	var level := Campaign.endless_level()
	level.name = str(take.name).replace("-", " ").capitalize() + " / showcase"
	level.bounds = Rect2(0, 0, 100000, 1200)
	level.start = START
	level.exit = Vector2(99000, 600)
	if take.name == "slalom-near-misses":
		level.bounds = Rect2(0, 0, 1400, 100000)
		level.start = _target(take, 0).position
		level.exit = Vector2(700, 100)
	elif take.name in ["drift-race", "gravity-hairpin"]:
		level.bounds = Rect2(0, 0, 2600, 1400)
		level.exit = Vector2(2500, 100)
	if take.name == "gravity-hairpin":
		for side in [-1, 1]:
			var core := CENTER + Vector2(side * 220, 0)
			level.gravity.append({"position": core, "range": 650.0, "strength": 1500000.0})
			level.circles.append({"position": core, "radius": 120.0})
		return level
	var ghost := FlightWorld.new()
	_reset(ghost, take, level)
	var period_ticks := roundi(float(take.period) / STEP)
	var samples: Array[Dictionary] = []
	for tick in range(period_ticks * 4):
		if tick >= period_ticks * 3 and (tick - period_ticks * 3) % (period_ticks / 8) == 0:
			samples.append({"position": ghost.position, "velocity": ghost.velocity})
		var keys := _keys(ghost, take)
		ghost.step(STEP, keys.x == 1, keys.y == 1)
	var wavelength := float(take.speed) * float(take.period)
	if take.name == "drift-race":
		for index in [1, 3, 5, 7]:
			var point: Vector2 = samples[index].position
			var normal: Vector2 = (samples[index].velocity as Vector2).orthogonal().normalized()
			level.circles.append({"position": point + normal * 78, "radius": 48.0})
			level.circles.append({"position": point - normal * 140, "radius": 32.0})
			level.stars.append(point)
		return level
	for repeat_index in range(-2, 20):
		for index in range(samples.size()):
			if take.name == "slalom-near-misses":
				var shaft_point: Vector2 = samples[index].position + Vector2(0, -repeat_index * wavelength)
				if index % 2 == 0:
					var offset := 33.0 * signf(shaft_point.x - 700) if index in [2, 6] else 0.0
					var center := shaft_point.x + offset
					level.walls.append(Rect2(0, shaft_point.y - 16, center - 65, 32))
					level.walls.append(Rect2(center + 65, shaft_point.y - 16, 1400 - center - 65, 32))
					level.stars.append(shaft_point)
				continue
			var point: Vector2 = samples[index].position + Vector2(repeat_index * wavelength, 0)
			var normal: Vector2 = (samples[index].velocity as Vector2).orthogonal().normalized()
			if index % 2 == 0:
				var offset := 34.0 * signf(point.y - START.y) if index in [2, 6] else 0.0
				var center := point.y + offset
				level.walls.append(Rect2(point.x - 12, 0, 24, center - 64))
				level.walls.append(Rect2(point.x - 12, center + 64, 24, 1200 - center - 64))
				level.stars.append(point)
			elif take.name == "moving-gauntlet":
				level.movers.append({"position": point + normal * 90,
					"travel": normal * 12, "radius": 40.0, "speed": TAU / float(take.period),
					"phase": -TAU * index / 8.0})
				level.movers.append({"kind": "rotate", "position": point - normal * 145,
					"length": 140.0, "width": 8.0, "speed": TAU / float(take.period), "phase": index * 0.6})
			else:
				level.circles.append({"position": point + normal * (76 if take.name == "drift-race" else 82),
					"radius": 40.0})
	return level

func _metrics() -> Dictionary:
	return {"minimum_clearance": INF, "minimum_speed": INF, "maximum_speed": 0.0,
		"min_y": INF, "max_y": -INF, "drift_ticks": 0, "turning_ticks": 0, "ticks": 0,
		"near_misses": 0}

func _stage(w: FlightWorld, take: Dictionary) -> Dictionary:
	var layout := {}
	for field in ["walls", "circles", "movers"]:
		layout[field] = w.level[field]
		w.level[field] = []
	return layout

func _restore(w: FlightWorld, layout: Dictionary) -> void:
	for field in layout:
		w.level[field] = layout[field]

func _sample(w: FlightWorld, metrics: Dictionary) -> void:
	metrics.minimum_clearance = minf(metrics.minimum_clearance, w.clearance(w.position, FlightWorld.RADIUS, w.elapsed))
	metrics.minimum_speed = minf(metrics.minimum_speed, w.velocity.length())
	metrics.maximum_speed = maxf(metrics.maximum_speed, w.velocity.length())
	metrics.min_y = minf(metrics.min_y, w.position.y)
	metrics.max_y = maxf(metrics.max_y, w.position.y)
	metrics.ticks += 1
	if absf(wrapf(w.angle - w.velocity.angle(), -PI, PI)) > 0.7:
		metrics.drift_ticks += 1
	if w.turning != 0:
		metrics.turning_ticks += 1
	for event: Dictionary in w.events:
		if event.type == "near":
			metrics.near_misses += 1

func _finish_metrics(metrics: Dictionary, error: float) -> Dictionary:
	metrics.merge({"vertical_travel": metrics.max_y - metrics.min_y,
		"drift_fraction": float(metrics.drift_ticks) / metrics.ticks,
		"turning_fraction": float(metrics.turning_ticks) / metrics.ticks,
		"loop_position_error": error})
	return metrics

func _displacement(take: Dictionary) -> Vector2:
	if take.name == "slalom-near-misses":
		return Vector2(0, -float(take.speed) * float(take.period))
	return Vector2(float(take.speed) * float(take.period), 0)

func _plan() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for take: Dictionary in TAKES:
		var level := _course(take)
		var w := FlightWorld.new()
		_reset(w, take, level)
		var layout := _stage(w, take)
		var period_ticks := roundi(float(take.period) / STEP)
		var start := Vector2.ZERO
		var metrics := _metrics()
		for tick in range(period_ticks * 4):
			if tick == period_ticks * 3:
				start = w.position
				_restore(w, layout)
			var keys := _keys(w, take)
			w.step(STEP, keys.x == 1, keys.y == 1)
			if w.state != FlightWorld.State.FLYING:
				_fail("%s collided at %.3fs: %s" % [take.name, w.elapsed, str(w.events)])
				return []
			if tick >= period_ticks * 3:
				_sample(w, metrics)
		var displacement := _displacement(take)
		_finish_metrics(metrics, (w.position - start - displacement).length())
		if metrics.near_misses < 2 or metrics.vertical_travel < 180 or metrics.drift_fraction < 0.3 \
				or metrics.turning_fraction < 0.1 or metrics.minimum_speed < float(take.get("minimum_speed", 180)) \
				or metrics.loop_position_error > 20:
			_fail("Not enough racing action in %s: %s" % [take.name, str(metrics)])
			return []
		var planned := take.duplicate()
		planned.merge({"metrics": metrics, "period_frames": roundi(float(take.period) * FPS),
			"overlap_frames": OVERLAP, "fps": FPS, "seed": SEED})
		result.append(planned)
	return result

func _camera(game: CaptureGame, take: Dictionary) -> void:
	var center := CENTER if take.name in ["gravity-hairpin", "drift-race"] \
		else Vector2(START.x + float(take.speed) * game.world.elapsed + 120, START.y)
	if take.name == "slalom-near-misses":
		center = Vector2(700, 98000 - float(take.speed) * game.world.elapsed - 100)
	game.camera_center = center
	game.camera_focus = center
	game.zoom = 0.9 if take.name == "drift-race" else (1.1 if take.name == "gravity-hairpin" else 1.05)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_fail("Pass one output directory, or --plan, after --.")
		return
	var plan := _plan()
	if plan.is_empty():
		return
	if args[0] == "--plan":
		print(JSON.stringify(plan, "\t"))
		quit()
		return
	if DisplayServer.get_name() == "headless":
		_fail("Gameplay frames require a real graphical renderer.")
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	var save_path := output.path_join("capture-save.json")
	if FileAccess.file_exists(save_path):
		_fail("Refusing to overwrite an existing capture save.")
		return
	ProjectSettings.set_setting("scores/environment", "offline")
	root.show()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 600)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var display := load("res://scenes/main.tscn").instantiate() as CRTDisplay
	var source := display.get_node("Source")
	var original := source.get_node("Game")
	source.remove_child(original)
	original.pilot.free()
	original.free()
	var game := CaptureGame.new()
	game.name = "Game"
	game.progress.save_path = save_path
	source.add_child(game)
	viewport.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	for setting in ["hdr_enabled", "noise_enabled", "tear_enabled", "hold_enabled", "jitter_enabled", "scan_instability_enabled"]:
		game.progress.data.settings[setting] = false
	game.progress.data.settings.color_scheme = "defaultamber"
	game._apply_color_scheme()
	game.ui.apply_display_settings(game.progress.data.settings)
	var reports: Array[Dictionary] = []
	for take: Dictionary in plan:
		var directory := output.path_join(str(take.name))
		DirAccess.make_dir_recursive_absolute(directory)
		game._launch(0, false, SEED)
		_reset(game.world, take, _course(take))
		var layout := _stage(game.world, take)
		game.flight_started = true
		game.input_armed = true
		game.tutorial_step = 6
		game.ui.root.hide()
		for tick in range(roundi(float(take.period) * 3 / STEP)):
			var keys := _keys(game.world, take)
			game.left_down = keys.x == 1
			game.right_down = keys.y == 1
			game._physics_process(STEP)
			game._process(STEP)
			if game.world.state != FlightWorld.State.FLYING:
				_fail("Rendered warmup collided.")
				return
		var start := game.world.position
		_restore(game.world, layout)
		var metrics := _metrics()
		var closure := 0.0
		for frame in range(int(take.period_frames) + OVERLAP):
			for substep in range(4):
				var keys := _keys(game.world, take)
				game.left_down = keys.x == 1
				game.right_down = keys.y == 1
				game._physics_process(STEP)
				if game.world.state != FlightWorld.State.FLYING:
					_fail("Rendered racing line collided.")
					return
				if frame < int(take.period_frames):
					_sample(game.world, metrics)
			if frame + 1 == int(take.period_frames):
				closure = (game.world.position - start - _displacement(take)).length()
			game._process(1.0 / FPS)
			_camera(game, take)
			await process_frame
			RenderingServer.force_draw.call_deferred(false, 1.0 / FPS)
			await RenderingServer.frame_post_draw
			if viewport.get_texture().get_image().save_png(directory.path_join("%04d.png" % frame)) != OK:
				_fail("Could not save a racing frame.")
				return
		_finish_metrics(metrics, closure)
		if metrics.near_misses != take.metrics.near_misses \
				or absf(metrics.vertical_travel - float(take.metrics.vertical_travel)) > 0.1:
			_fail("Rendered racing motion diverged from its fixed-step plan.")
			return
		take.metrics = metrics
		take.renderer = RenderingServer.get_current_rendering_method()
		reports.append(take)
		print("ACTION_CAPTURE_OK " + str(take.name))
	var file := FileAccess.open(output.path_join("captures.json"), FileAccess.WRITE)
	if file == null:
		_fail("Could not write the action capture report.")
		return
	file.store_string(JSON.stringify(reports, "\t") + "\n")
	file.close()
	game.audio.set_process(false)
	for child: Node in game.audio.get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	await process_frame
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	quit()
