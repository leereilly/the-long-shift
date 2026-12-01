extends SceneTree

const FPS := 20
const FRAMES := 72
const KINDS := ["player", "ghost", "asteroid", "drifting-asteroid", "sliding-asteroid",
	"debris", "patrol", "rival", "interceptor", "wall", "satellite", "rotating-bar",
	"shutter", "gravity-well", "storm", "star", "orbiting-star", "cargo",
	"launch", "checkpoint", "delivery", "exit"]

class ActorCanvas:
	extends "res://scripts/main.gd"

	var kind := ""
	var time := 0.0

	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)

	func _text(_p: Vector2, _text_value: String, _size: int, _color := Color.WHITE) -> void:
		pass

	func _visible(_rect: Rect2) -> bool:
		return true

	func _draw_exit() -> void:
		if kind == "exit":
			super._draw_exit()

	func prepare() -> void:
		var level := Campaign.endless_level()
		level.bounds = Rect2(-10000, -10000, 20000, 20000)
		level.start = Vector2(9000, 9000)
		level.exit = Vector2(9000, 9000)
		world.reset(level, true)
		world.state = FlightWorld.State.DEAD

	func _draw() -> void:
		var phase := time / 3.2
		visual_time = time
		var color := ORANGE.lerp(PHOSPHOR, 0.08 * (0.5 + 0.5 * sin(TAU * phase)))
		draw_set_transform(Vector2(160, 100), 0, Vector2.ONE * 2.2)
		match kind:
			"player":
				draw_set_transform(Vector2(196, 100), 0, Vector2.ONE * 1.6)
				_draw_rocket(Vector2(0, 3 * sin(TAU * phase)), 0.2 * sin(TAU * phase), 1.3, true,
					-1 if sin(TAU * phase) < 0 else 1, 1, VectorArt.MAX_BANK * sin(TAU * phase))
			"ghost":
				world.elapsed = 0
				var heading := 0.2 * sin(TAU * phase)
				_draw_ghost_run([[-1, 0, 0, heading], [1, 0, 0, heading]], 0)
			"asteroid":
				_draw_asteroid(Vector2.ZERO, 29, color)
			"drifting-asteroid":
				_draw_asteroid(Vector2(0, 16 * sin(TAU * phase)), 22, color)
				draw_dashed_line(Vector2(0, -36), Vector2(0, 36), Color(ORANGE, 0.25), 1, 5, true)
			"sliding-asteroid":
				world.level.movers = [{"position": Vector2.ZERO, "travel": Vector2(24, 0),
					"radius": 23.0, "speed": TAU / 3.2}]
				world.elapsed = time
				_draw_world()
			"debris", "patrol", "rival", "interceptor":
				var lane := Rect2(-32, -20, 64, 40)
				var actor := FlightHazards.reset([{"kind": kind, "lane": lane,
					"radius": 18.0, "speed": 65.0, "phase": 0.0}])[0]
				actor.time = time
				if kind == "patrol":
					actor.position = FlightHazards._periodic_position(actor)
				elif kind == "debris":
					actor.position = Vector2(22 * sin(TAU * phase), 5 * sin(TAU * phase))
					actor.time = phase * TAU / 0.9
				elif kind == "rival":
					actor.position = Vector2(lerpf(-30, 30, clampf((fposmod(phase, 1) - 0.2) / 0.5, 0, 1)), 0)
					actor.bonus_position = Vector2(30, 0)
					actor.bonus_owner = "rival" if fposmod(phase, 1) > 0.7 else ""
				else:
					var cycle := fposmod(phase, 1)
					actor.position = Vector2(lerpf(-30, 30, clampf((cycle - 0.34) / 0.12, 0, 1)), 0)
					actor.target = Vector2(30, 0)
					actor.state = "warning" if cycle < 0.34 else "charge" if cycle < 0.46 else "cooldown"
					actor.timer = maxf(0, 1.2 * (1 - cycle / 0.34))
				world.hazards = [actor]
				_draw_campaign_hazards(color)
			"wall":
				_draw_wall(Rect2(-15, -32, 30, 64), color)
			"satellite":
				_draw_satellite(Rect2(-16, -35, 32, 70), color)
			"rotating-bar":
				world.level.movers = [{"kind": "rotate", "position": Vector2.ZERO,
					"length": 72.0, "width": 8.0, "speed": TAU / 3.2}]
				world.elapsed = time
				_draw_world()
			"shutter":
				draw_set_transform(Vector2(160, 120), 0, Vector2.ONE * 1.45)
				world.level.shutters = [{"position": Vector2.ZERO, "gap": 64.0, "width": 22.0,
					"period": 3.2, "open_time": 1.1, "travel_time": 0.5, "warning": 0.3}]
				world.elapsed = time
				_draw_world()
			"gravity-well":
				draw_set_transform(Vector2(160, 100), 0, Vector2.ONE * 0.2)
				world.level.circles = [{"position": Vector2.ZERO, "radius": 200.0}]
				world.level.gravity = [{"position": Vector2.ZERO, "strength": 2300000.0, "range": 450.0}]
				_draw_world()
				draw_arc(Vector2.ZERO, 200, 0, TAU, 96, ORANGE, 6, true)
				for ring in range(4):
					var radius := 245.0 + ring * 67.0
					draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color(HONEY, 0.8), 5, true)
					var orbit := Vector2.from_angle(time * (0.16 + ring * 0.06) + ring * 1.4)
					draw_circle(orbit * radius, 5, HONEY)
			"storm":
				EMBER = Color("#ed701c").lerp(PHOSPHOR, 0.12 * (0.5 + 0.5 * sin(TAU * phase)))
				draw_set_transform(Vector2(160, 100), 0, Vector2.ONE * 0.14)
				world.endless = true
				world.elapsed = time
				var front := world.storm_front()
				draw_set_transform(Vector2(170, 30) - Vector2(front, 0) * 0.14, 0, Vector2.ONE * 0.14)
				_draw_world()
				draw_rect(Rect2(front - 300, 0, 300, 1000), Color(EMBER, 0.35))
				draw_line(Vector2(front, 0), Vector2(front, 1000), EMBER, 12, true)
				for y in range(0, 1000, 100):
					draw_polyline(PackedVector2Array([Vector2(front - 35, y),
						Vector2(front, y + 25), Vector2(front - 35, y + 50)]), EMBER, 5, true)
			"star":
				_draw_collectible(Vector2.ZERO, 14, time * 1.3, REWARD)
			"orbiting-star":
				draw_arc(Vector2.ZERO, 17, 0, TAU, 64, Color(REWARD, 0.3), 1, true)
				_draw_collectible(Vector2.from_angle(TAU * phase) * 17, 7, time * 1.3, REWARD)
			"cargo":
				world.level.cargo = Vector2.ZERO
				world.level.delivery = Vector2(9000, 9000)
				world.cargo_delivered = false
				world.cargo_attached = true
				world.position = Vector2(-28, 0)
				world.cargo_position = Vector2(22, 8 * sin(TAU * phase))
				_draw_world()
				_draw_rocket(world.position, 0, 1, false, 0, 1)
			"launch", "checkpoint", "delivery":
				_draw_pad(Vector2.ZERO, color if kind == "delivery" else AMBER.lerp(PHOSPHOR,
					0.1 * (0.5 + 0.5 * sin(TAU * phase))), 30, "", kind == "delivery")
			"exit":
				draw_set_transform(Vector2(160, 100))
				world.level.exit = Vector2.ZERO
				world.level.stars = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
				world.stars_taken = [true, true, true]
				_draw_exit()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		push_error("Actor capture requires a real renderer and one output directory.")
		quit(1)
		return
	var output := args[0]
	DirAccess.make_dir_recursive_absolute(output)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 200)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := ActorCanvas.new()
	canvas.set_process(false)
	canvas.set_physics_process(false)
	canvas.set_process_input(false)
	canvas.set_process_unhandled_input(false)
	viewport.add_child(canvas)
	for kind in KINDS:
		var directory := output.path_join(kind)
		DirAccess.make_dir_recursive_absolute(directory)
		canvas.kind = kind
		canvas.prepare()
		for frame in range(FRAMES):
			canvas.time = float(frame) / FPS
			canvas.queue_redraw()
			await process_frame
			RenderingServer.force_draw.call_deferred(false, 1.0 / FPS)
			await RenderingServer.frame_post_draw
			if viewport.get_texture().get_image().save_png(directory.path_join("%03d.png" % frame)) != OK:
				push_error("Actor frame could not be saved.")
				quit(1)
				return
		print("ACTOR_CAPTURE_OK " + kind)
	canvas.pilot.free()
	quit()
