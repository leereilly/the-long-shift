extends SceneTree

var passed := 0
var failed := 0
var save_path := "user://crt-render-test-%d.json" % Time.get_ticks_usec()

class RenderGame extends "res://scripts/main.gd":
	var presentation_draw := ""
	var test_beams := true

	func _draw() -> void:
		if presentation_draw.is_empty():
			super._draw()
			return
		draw_rect(Rect2(0, 0, 1440, 900), INK)
		match presentation_draw:
			"stars": _draw_stars()
			"world": _draw_world()
			"popups": _draw_popups()
			"marks": _draw_ground_marks()
			"roadster":
				VectorArt.roadster(self, Vector2(300, 300), 0.0, 1.0, _art_colors(),
					{"beams": test_beams})

	func _lose_focus() -> void:
		# Desktop focus must not replace a scene staged by the rendering harness.
		pass

	func _close_cabinet() -> void:
		push_error("CRT rendering window closed before checks finished.")
		get_tree().quit(1)

class FakeBreathMicrophone extends Node:
	var starts := 0
	var stops := 0
	var live := false
	var blowing := false

	func start() -> void:
		starts += 1

	func stop() -> void:
		stops += 1

	func poll(_dt: float, _timeout: float) -> Dictionary:
		return {"status": "live", "rms": 0.15 if blowing else 0.005,
			"tonality": 0.1, "low_ratio": 0.3} if live else {"status": "requesting"}

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)

func _display_defaults() -> Dictionary:
	var values := FlightProgress.default_settings()
	values.color_scheme = "defaultamber"
	# Legacy visual checks compare reference-white output; tests/hdr.gd covers HDR headroom.
	values.hdr_enabled = false
	return values

func _is_linear_image(image: Image) -> bool:
	return image.get_format() in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH,
		Image.FORMAT_RGBF, Image.FORMAT_RGBAF]

func _frames(display: CRTDisplay, count: int, dt := 1.0 / 60.0) -> void:
	for i in range(count):
		display._process(dt)
		await process_frame
		RenderingServer.force_draw(false, dt)

func _check_story_layout(display: CRTDisplay, screen: Control, stage: String) -> void:
	var original_size := root.size
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 2)
		var fits := true
		for label: Node in screen.find_children("*", "Label", true, false):
			if (label as Label).is_visible_in_tree():
				fits = fits and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(
					(label as Label).get_global_rect())
		check(fits, "%s story text stays inside the viewport at %s" % [stage, viewport_size])
	root.size = original_size
	await _frames(display, 2)

func _sample(texture: Texture2D, content_position: Vector2) -> Color:
	var image := texture.get_image()
	var p := Vector2i(content_position / CRTDisplay.CONTENT_SIZE * Vector2(image.get_size()))
	var pixel := image.get_pixel(p.x, p.y)
	return pixel.linear_to_srgb() if _is_linear_image(image) else pixel

func _has_color(texture: Texture2D, area: Rect2, expected: Color, tolerance := 0.06) -> bool:
	var image := texture.get_image()
	var scale := Vector2(image.get_size()) / CRTDisplay.CONTENT_SIZE
	var region := Rect2i(Vector2i(area.position * scale), Vector2i(area.size * scale))
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var pixel := image.get_pixel(x, y)
			if _is_linear_image(image):
				pixel = pixel.linear_to_srgb()
			if maxf(absf(pixel.r - expected.r), maxf(absf(pixel.g - expected.g),
				absf(pixel.b - expected.b))) < tolerance:
				return true
	return false

func _test_crash_messages(display: CRTDisplay, game: Node) -> void:
	game._launch(0, false)
	var original_size := root.size
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		for reason: String in ["CARGO LOST", "OUT OF FUEL"]:
			game.world.state = FlightWorld.State.DEAD
			game._feedback({"type": "death", "reason": reason, "impact_speed": 0.0,
				"position": game.world.position})
			game._process(0.01)
			await _frames(display, 2)
			var toast: Label = game.ui.toast
			check(toast.text == game.notice_text and not toast.text.is_empty()
				and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(toast.get_global_rect())
				and toast.get_minimum_size().x <= CRTDisplay.CONTENT_SIZE.x - 320,
				"long crash quip fits and reaches HUD at %s: %s" % [viewport_size, reason])
			check(_has_color(display.source.get_texture(),
				Rect2(toast.global_position, Vector2(toast.size.x, 35)), game.AMBER),
				"crash quip renders visible text at %s" % viewport_size)
	root.size = original_size
	game._launch(0, false)

func _test_all_stars_ghost(display: CRTDisplay, game: Node) -> void:
	game.progress.data.records["0"] = {
		"layout_revision": Campaign.LAYOUT_REVISION,
		"ghost": [[0.0, 400.0, 450.0, 0.0], [1.0, 500.0, 450.0, 0.0], [2.0, 600.0, 450.0, 0.0]],
		"all_stars_ghost": [[0.0, 800.0, 450.0, 0.0], [1.0, 900.0, 450.0, 0.0], [2.0, 1000.0, 450.0, 0.0]]
	}
	game.progress.data.settings.ghost = false
	game._launch(0, false)
	check(game.best_ghost == game.progress.data.records["0"].all_stars_ghost,
		"only the all-stars replay loads even when initially hidden by settings")
	var level: Dictionary = game.levels[0].duplicate(true)
	level.bounds = Rect2(0, 0, 1440, 900)
	level.start = Vector2(720, 600)
	level.exit = Vector2(1300, 600)
	for key: String in ["walls", "stars", "circles", "gravity", "movers", "hazards", "markers"]:
		level[key] = []
	game.world.reset(level)
	game.camera_center = Vector2(720, 450)
	game.zoom = 1.0
	game.transition = 0.0
	game.starfield.clear()
	game.world.elapsed = 0.5
	game.queue_redraw()
	await _frames(display, 3)
	var blank := display.source.get_texture().get_image()
	game.progress.data.settings.ghost = true
	game.queue_redraw()
	await _frames(display, 3)
	var texture := display.source.get_texture()
	check(texture.get_image().get_region(Rect2i(390, 405, 240, 100)).get_data()
		== blank.get_region(Rect2i(390, 405, 240, 100)).get_data(),
		"obsolete fastest-only ghost is not rendered")
	check(_has_color(texture, Rect2(820, 482, 120, 18), game.INK.lerp(game.REWARD, 0.7), 0.04)
		and _has_color(texture, Rect2(870, 435, 60, 30), game.INK.lerp(game.REWARD, 0.45), 0.04),
		"all-stars ghost renders a reward-colored label below its larger ship")
	check(root.get_texture().get_image().save_png("res://build/qa/all-stars-ghost.png") == OK,
		"capture the single all-stars ghost ship through the CRT")
	game.world.elapsed = 1.5
	game.queue_redraw()
	await _frames(display, 2)
	check(game.ghost_cursor == 1,
		"all-stars replay advances its cursor against flight time")
	game._restart_after_death()
	check(game.ghost_cursor == 0, "retry resets the all-stars ghost cursor")
	game.world.reset(level)
	game.camera_center = Vector2(720, 450)
	game.zoom = 1.0
	game.transition = 0.0
	game.world.elapsed = 2.1
	game.queue_redraw()
	await _frames(display, 3)
	var region := Rect2i(390, 405, 640, 100)
	check(texture.get_image().get_region(region).get_data() == blank.get_region(region).get_data(),
		"all-stars ghost disappears after its recorded path finishes")
	game._launch(0, true, 42)
	check(game.best_ghost.is_empty(),
		"endless never loads campaign ghosts")
	game.progress.data.records.erase("0")

func _test_no_minimap(display: CRTDisplay, game: Node) -> void:
	for endless: bool in [false, true]:
		game._launch(0, endless, 42)
		var level: Dictionary = Campaign.endless_level() if endless else game.levels[0].duplicate(true)
		level.bounds = Rect2(0, 0, 1440, 900)
		level.start = Vector2(720, 450)
		level.exit = Vector2(250, 450)
		for key: String in ["walls", "stars", "circles", "gravity", "movers", "hazards",
			"markers", "star_values", "safe_route"]:
			level[key] = []
		game.world.reset(level, false, endless, 42)
		for key: String in ["walls", "stars", "circles", "gravity", "movers", "hazards",
			"markers", "star_values", "safe_route", "sections", "guides"]:
			game.world.level[key] = []
		game.world.hazards.clear()
		game.camera_center = Vector2(720, 450)
		game.zoom = 1.0
		game.transition = 0.0
		game.starfield.clear()
		game.best_ghost.clear()
		game.queue_redraw()
		await _frames(display, 3)
		check(not _has_color(display.source.get_texture(), Rect2(1175, 665, 220, 110),
			game.PHOSPHOR),
			"%s gameplay leaves the former minimap area free of its player dot" % [
				"endless" if endless else "campaign"])

func _test_clean_flight(display: CRTDisplay, game: Node) -> void:
	game.progress.data.settings.color_scheme = "solarflare"
	game._apply_color_scheme()
	game._launch(2, false)
	game.transition = 0.0
	game.visual_time = 5.0
	game.camera_center = game.world.position
	await _frames(display, 3)
	check(root.get_texture().get_image().save_png("res://build/qa/clean-solar-flare-flight.png") == OK,
		"capture brighter Solar Flare with the simplified flight presentation")
	game.ui.clear("game")
	game.presentation_draw = "stars"
	game.world.velocity = Vector2.ZERO
	game.queue_redraw()
	await _frames(display, 2)
	var calm := display.source.get_texture().get_image().get_data()
	game.world.velocity = Vector2(440, 0)
	game.queue_redraw()
	await _frames(display, 2)
	check(display.source.get_texture().get_image().get_data() == calm,
		"boost-speed travel never turns background stars into lines")
	game.level_index = 7
	game.queue_redraw()
	await _frames(display, 2)
	check(display.source.get_texture().get_image().get_data() == calm,
		"flight selection adds no decorative background planet")

	game.presentation_draw = "world"
	game.world.level.guides = []
	game.world.level.sections = []
	game.queue_redraw()
	await _frames(display, 2)
	var bare := display.source.get_texture().get_image().get_data()
	game.world.level.guides = [{"position": Vector2(700, 500), "direction": Vector2.LEFT,
		"kind": "brake", "label": "TURN BACK / THEN BURN"}]
	game.world.level.sections = [{"position": Vector2(700, 500), "label": "COAST / BACK UP"}]
	game.queue_redraw()
	await _frames(display, 2)
	check(display.source.get_texture().get_image().get_data() == bare,
		"course instructions and braking bars are not painted into the background")
	game.presentation_draw = "popups"
	game.popups.clear()
	game.style.drifting = false
	game.queue_redraw()
	await _frames(display, 2)
	var empty := display.source.get_texture().get_image().get_data()
	game.style.drifting = true
	game.style.drift_time = 3.0
	game.queue_redraw()
	await _frames(display, 2)
	check(display.source.get_texture().get_image().get_data() == empty,
		"sideways flight adds no live drift text")
	for text: String in ["DRIFT", "LONG DRIFT", "SCENIC DRIFT", "POWERSLIDE", "LONG POWERSLIDE",
		"THAT IS JUST FLYING SIDEWAYS"]:
		game.style.callouts.append({"text": text, "detail": "3.0s"})
	game.rings.clear()
	game._flair_tick(0.01)
	check(game.popups.is_empty() and game.rings.is_empty(),
		"banking a drift adds neither text nor a circle around the car")

	game.presentation_draw = "roadster"
	game.queue_redraw()
	await _frames(display, 2)
	var near := _sample(display.source.get_texture(), Vector2(335, 307)).r
	var far := _sample(display.source.get_texture(), Vector2(365, 307)).r
	game.test_beams = false
	game.queue_redraw()
	await _frames(display, 2)
	var unlit := _sample(display.source.get_texture(), Vector2(365, 307)).r
	check(near > far and far > unlit,
		"headlamps retain visible light near the car and fade with distance")
	game.presentation_draw = "marks"
	game.skids.clear()
	game.wrecks.clear()
	game.skids.append({"a": Vector2(300, 300), "b": Vector2(400, 300), "life": 2.4})
	game.queue_redraw()
	await _frames(display, 2)
	var fresh := _sample(display.source.get_texture(), Vector2(350, 300)).r
	game.skids[0].life = 1.2
	game.queue_redraw()
	await _frames(display, 2)
	var faded := _sample(display.source.get_texture(), Vector2(350, 300)).r
	check(fresh > faded and fresh - game.INK.r < 0.1,
		"skid marks start faint and fade quickly (fresh %.4f, faded %.4f, ink %.4f)" % [
			fresh, faded, game.INK.r])
	game.presentation_draw = ""
	game.progress.data.settings.color_scheme = "defaultamber"
	game._apply_color_scheme()
	game._launch(0, false)
	game._on_action("title", 0)

func _off_palette_pixels(image: Image, foreground: Color) -> int:
	var count := 0
	for y in range(8, image.get_height() - 8, 4):
		for x in range(8, image.get_width() - 8, 4):
			var color := image.get_pixel(x, y)
			if _is_linear_image(image):
				color = color.linear_to_srgb()
			if color.v > 0.12 and color.s > 0.15 \
				and absf(wrapf(color.h - foreground.h, -0.5, 0.5)) > 0.025:
				count += 1
	return count

func _check_palette_frame(display: CRTDisplay, game: Node, surface: String) -> void:
	var mixed := _off_palette_pixels(display.source.get_texture().get_image(), game.palette.primary)
	check(mixed == 0, "%s %s contains no off-theme colors (%d sampled pixels)" % [game.palette.id, surface, mixed])
	var final_mixed := _off_palette_pixels(root.get_texture().get_image(), game.palette.primary)
	check(final_mixed == 0, "%s %s CRT output contains no off-theme colors (%d sampled pixels)" % [game.palette.id, surface, final_mixed])

func _test_monochrome_title(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	game.screens.assign(["title"])
	game.progress.data.settings = _display_defaults()
	game._apply_color_scheme()
	game.ui.apply_display_settings(game.progress.data.settings)
	game.ui.title(game.progress)
	game.queue_redraw()
	await _frames(display, 3)
	var original := display.source.get_texture().get_image()
	var saved_tables: Dictionary = game.scores.tables.duplicate(true)
	var portrait := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	portrait.fill(Color("#ffb32e"))
	var avatar := ImageTexture.create_from_image(portrait)
	game.scores.avatars["palettepilot"] = avatar
	game.scores.tables[0] = [{"position": 1, "username": "PalettePilot", "score": 200000}]
	for id: String in FlightPalette.SCHEMES:
		if id == "defaultamber":
			continue
		game.progress.data.settings.color_scheme = id
		game.screens.assign(["title"])
		game._apply_color_scheme()
		game.ui.apply_display_settings(game.progress.data.settings)
		game.ui.title(game.progress)
		game.queue_redraw()
		await _frames(display, 3)
		_check_palette_frame(display, game, "title artwork, logo and menus")
		check(root.get_texture().get_image().save_png("res://build/qa/title-%s.png" % id) == OK,
			"capture the actual %s title through the CRT" % id)
		game.screens.assign(["title", "credits"])
		game.ui.credits_view()
		game.queue_redraw()
		await _frames(display, 3)
		_check_palette_frame(display, game, "credits")
		game.screens.assign(["title", "attract"])
		game.ui.attract_scores_view(0)
		game.queue_redraw()
		await _frames(display, 3)
		_check_palette_frame(display, game, "leaderboard and cached avatar")
		game.screens.assign(["title", "startup"])
		var startup: FlightStartup = game.ui.startup_view()
		startup.set_process(false)
		game.queue_redraw()
		for stage: int in [-1, 0, 1]:
			startup.cutscene = stage
			startup._show_cutscene()
			await _frames(display, 3)
			_check_palette_frame(display, game, "story cutscene %d" % stage)
		game.screens.assign(["title", "pilot"])
		var prompt: CampaignPilotPrompt = game.ui.pilot_view()
		prompt._dismiss_security_notice()
		game.queue_redraw()
		await _frames(display, 3)
		_check_palette_frame(display, game, "pilot prompt")
	game.scores.tables = saved_tables
	game.scores.avatars.erase("palettepilot")
	game.screens.assign(["title"])
	game.progress.data.settings = _display_defaults()
	game._apply_color_scheme()
	game.ui.apply_display_settings(game.progress.data.settings)
	game.ui.title(game.progress)
	game.queue_redraw()
	await _frames(display, 3)
	var restored := display.source.get_texture().get_image()
	original.save_png("res://build/qa/title-defaultamber-source.png")
	restored.save_png("res://build/qa/title-defaultamber-restored.png")
	check(game.palette.id == "defaultamber" and restored.get_data() == original.get_data(),
		"returning to default restores the original yellow title artwork and menu pixel-for-pixel")

func _test_palettes(display: CRTDisplay, game: Node, final_texture: Texture2D) -> void:
	game._launch(0, false)
	var level: Dictionary = game.levels[0].duplicate(true)
	level.bounds = Rect2(0, 0, 1440, 900)
	level.start = Vector2(250, 450)
	level.exit = Vector2(1100, 450)
	level.walls = [Rect2(420, 340, 120, 180)]
	level.stars = [Vector2(850, 430)]
	level.circles = []
	level.gravity = []
	level.movers = []
	game.world.reset(level)
	game.camera_center = Vector2(720, 450)
	game.zoom = 1.0
	game.transition = 0.0
	game.starfield.clear()
	game.best_ghost.clear()
	for id: String in FlightPalette.SCHEMES:
		game.progress.data.settings = _display_defaults()
		game.progress.data.settings.color_scheme = id
		game._apply_color_scheme()
		game.ui.apply_display_settings(game.progress.data.settings)
		game.ui.settings_view(game.progress.data.settings)
		await _frames(display, 2)
		if game.ui.buttons.size() <= 12:
			check(false, "palette settings were interrupted by %s / %s" % [game.ui.screen, game.screens])
			return
		game.ui.selected = 12
		game.ui.buttons[12].grab_focus()
		await _frames(display, 2)
		var palette := FlightPalette.new(id)
		check(not display.effects_enabled and not display._history_valid
			and game.ui.buttons[12].text.contains(str(FlightPalette.SCHEMES[id][0]).to_upper())
			and _has_color(display.source.get_texture(), Rect2(125, 96, 800, 60), game.ui.TEXT),
			"%s renders the selected theme in the actual unfiltered menu" % id)
		game.ui.game_hud(level, 0, false, false)
		game.queue_redraw()
		await _frames(display, 4)
		if id != "defaultamber":
			var consistent := true
			for color: Color in [game.ORANGE, game.REWARD, game.STARLIGHT, game.EMBER,
				game.HONEY, game.MUTED, game.ui.ORANGE, game.ui.MUTED]:
				consistent = consistent and absf(wrapf(color.h - palette.primary.h, -0.5, 0.5)) < 0.04
			check(consistent, "%s keeps hazards, rewards, effects, guides and UI in its theme color family" % id)
			check(_off_palette_pixels(display.source.get_texture().get_image(), palette.primary) == 0,
				"%s gameplay pixels stay within one theme hue" % id)
		var background := _sample(display.source.get_texture(), Vector2(23, 300))
		check(absf(background.r - palette.background.r) < 0.004
			and absf(background.g - palette.background.g) < 0.004
			and absf(background.b - palette.background.b) < 0.004,
			"%s paints its actual world background" % id)
		check(_has_color(display.source.get_texture(), Rect2(248, 446, 12, 8), palette.primary)
			and _has_color(display.source.get_texture(), Rect2(840, 420, 20, 20), game.STARLIGHT)
			and _has_color(display.source.get_texture(), Rect2(1090, 440, 28, 20), game.MUTED),
			"%s renders independent ship, collectible and star-locked portal colors without changing shapes" % id)
		var fill := palette.color("#27180f")
		check(_has_color(display.source.get_texture(), Rect2(430, 370, 40, 40), fill)
			and _has_color(display.source.get_texture(), Rect2(418, 360, 5, 100),
				fill.lerp(palette.hazard, 0.724), 0.12),
			"%s renders themed hazard fill and hatching/outline" % id)
		check(display.effects_enabled and display.history_enabled and display._history_valid
			and _has_color(final_texture, Rect2(230, 425, 50, 50), palette.primary, 0.18)
			and final_texture.get_image().get_data() != display.source.get_texture().get_image().get_data(),
			"%s survives the actual CRT glow, glass and temporal-history passes" % id)
		check(final_texture.get_image().save_png("res://build/qa/theme-%s.png" % id) == OK,
			"capture %s with live HUD, hazard, reward, portal and CRT effects" % id)
	game.progress.data.settings = _display_defaults()
	game._apply_color_scheme()
	game.ui.apply_display_settings(game.progress.data.settings)

func _test_hazards(display: CRTDisplay, game: Node) -> void:
	var level := Campaign.endless_level()
	Campaign.set_medal_times(level, 60.0)
	level.bounds = Rect2(0, 0, 1440, 900)
	level.start = Vector2(100, 500)
	level.exit = Vector2(1350, 500)
	var configurations: Array[Dictionary] = []
	var index := 0
	for kind: String in FlightHazards.INTRODUCTIONS:
		configurations.append({"kind": kind, "lane": Rect2(200 + index * 230, 360, 160, 80),
			"radius": 22.0 if kind == "asteroid" else 18.0,
			"speed": FlightHazards.SPEEDS[kind], "phase": 0.0})
		index += 1
	level.hazards = configurations
	game._launch(17, false)
	game.world.reset(level)
	game.camera_center = Vector2(720, 450)
	game.zoom = 1.0
	game.transition = 0.0
	game.best_ghost.clear()
	game.ui.game_hud(level, 17, false, false)
	game.world.hazards[4].state = "warning"
	game.world.hazards[4].timer = 1.0
	game.world.hazards[4].target = Vector2(1260, 400)
	game.queue_redraw()
	await _frames(display, 4)
	for actor: Dictionary in game.world.hazards:
		check(_has_color(display.source.get_texture(), Rect2(actor.position - Vector2(24, 24),
			Vector2(48, 48)), game.ORANGE, 0.3),
			"%s has a visible lethal silhouette at its simulated collision position" % actor.kind)
	var before := display.source.get_texture().get_image().get_region(Rect2i(412, 373, 40, 50)).get_data()
	game.world.hazards[1].time = 0.8
	game.queue_redraw()
	await _frames(display, 2)
	check(before != display.source.get_texture().get_image().get_region(Rect2i(412, 373, 40, 50)).get_data(),
		"debris visibly tumbles instead of sharing the asteroid silhouette")
	check(_has_color(display.source.get_texture(), Rect2(1145, 397, 50, 6), game.ORANGE, 0.3),
		"interceptor locked-charge warning renders along its attack line")
	check(_has_color(display.source.get_texture(), Rect2(1035, 387, 25, 27), game.REWARD, 0.3),
		"optional salvage uses reward coloring distinct from the lethal rival")
	check(root.get_texture().get_image().save_png("res://build/qa/campaign-hazards.png") == OK,
		"capture all five new campaign hazards and the charge telegraph")
	game._launch(14, false)
	game.queue_redraw()
	await _frames(display, 3)
	check(game.ui.tutorial.text.contains("INTERCEPTOR")
		and game.ui.tutorial.get_global_rect().end.y <= CRTDisplay.CONTENT_SIZE.y - 25,
		"milestone briefing is visible before flight and fits within the HUD: %s / %s" % [
			game.ui.tutorial.text, game.ui.tutorial.get_global_rect()])
	check(root.get_texture().get_image().save_png("res://build/qa/campaign-interceptor.png") == OK,
		"capture the real level-15 introduction and its safe encounter placement")

func _test_progression(display: CRTDisplay, game: Node) -> void:
	game._launch(8, false)
	game.starfield.clear()
	game.camera_focus = Vector2(1250, 450)
	game.zoom = 1.0
	game._snap_camera()
	game.transition = 0.0
	var first_position: Vector2 = game.world.star_position(1, 0.0)
	game.world.elapsed = 20.0
	var moved_position: Vector2 = game.world.star_position(1)
	var screen_point: Vector2 = moved_position - game.camera_center + Vector2(720, 450)
	var old_screen_point: Vector2 = first_position - game.camera_center + Vector2(720, 450)
	game.queue_redraw()
	await _frames(display, 3)
	check(_has_color(display.source.get_texture(), Rect2(screen_point - Vector2(16, 16), Vector2(32, 32)), game.REWARD)
		and not _has_color(display.source.get_texture(), Rect2(old_screen_point - Vector2(12, 12), Vector2(24, 24)), game.REWARD),
		"gravity collectibles render at their current orbital pickup position, not their launch position")
	check(root.get_texture().get_image().save_png("res://build/qa/orbiting-stars.png") == OK,
		"capture slowly orbiting gravity stars")
	game._launch(6, false)
	var shutter: Dictionary = game.world.level.shutters[0]
	game.camera_center = shutter.position
	game.zoom = 1.0
	game.transition = 0.0
	game.world.position = shutter.position - Vector2(280, 0)
	game.world.elapsed = 1.0
	game.queue_redraw()
	await _frames(display, 3)
	var aperture := Rect2i(712, 390, 16, 120)
	var open_pixels := display.source.get_texture().get_image().get_region(aperture).get_data()
	check(game.world.clearance(shutter.position, FlightWorld.RADIUS, game.world.elapsed) > 0
		and _has_color(display.source.get_texture(), Rect2(610, 210, 230, 30), game.PHOSPHOR),
		"the real shortcut renders its open aperture and countdown above the staging lane")
	check(root.get_texture().get_image().save_png("res://build/qa/progression-shutter-open.png") == OK,
		"capture the optional fast shutter with its all-star lower bypass")
	game.world.elapsed = float(shutter.open_time) - 0.5
	game.queue_redraw()
	await _frames(display, 2)
	check(_has_color(display.source.get_texture(), Rect2(610, 210, 230, 30), game.ORANGE),
		"the shutter warning countdown visibly switches to the lethal hazard color before closing")
	game.world.elapsed = float(shutter.open_time) + 1.0
	game.queue_redraw()
	await _frames(display, 2)
	check(game.world.clearance(shutter.position, FlightWorld.RADIUS, game.world.elapsed) <= 0
		and open_pixels != display.source.get_texture().get_image().get_region(aperture).get_data(),
		"closed shutter panels visibly fill the same aperture blocked by simulation")
	check(root.get_texture().get_image().save_png("res://build/qa/progression-shutter-closed.png") == OK,
		"capture the closed shutter and its visible countdown")

func _test_hdr_effects(display: CRTDisplay, game: Node, probe: SubViewport) -> void:
	if not display.source.use_hdr_2d:
		return
	game._launch(0, false)
	var level: Dictionary = game.levels[0].duplicate(true)
	level.bounds = Rect2(0, 0, 1440, 900)
	level.start = Vector2(720, 450)
	level.exit = Vector2(1300, 450)
	for key: String in ["walls", "stars", "circles", "gravity", "movers", "hazards", "markers"]:
		level[key] = []
	game.world.reset(level)
	game.camera_center = Vector2(720, 450)
	game.zoom = 1.0
	game.transition = 0.0
	game.starfield.clear()
	game.particles.clear()
	game.rings.clear()
	var values := _display_defaults()
	values.hdr_enabled = true
	values.reduced_motion = true
	game.progress.data.settings = values
	display.apply_settings(values)
	display.set_screen("game")
	game.world.thrusting = true
	game.queue_redraw()
	await _frames(display, 3)
	display.material_crt.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	check(_sample(display.effects_source.get_texture(), Vector2(686, 450)).a > 0.8
		and _sample(display.effects_source.get_texture(), Vector2(724, 450)).a < 0.01,
		"live thrust mask follows the flame core without covering the rocket hull")
	check(_sample(probe.get_texture(), Vector2(686, 450)).r > 1.1
		and _sample(probe.get_texture(), Vector2(724, 450)).r <= 1.01,
		"actual rendered thrusters exceed SDR white while the ship stays at its old brightness")
	var source := display.source.get_texture().get_image().get_data()
	values.hdr_thrusters = false
	display.apply_settings(values)
	game.queue_redraw()
	await _frames(display, 3)
	display.material_crt.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	check(_sample(probe.get_texture(), Vector2(686, 450)).r <= 1.01
		and source == display.source.get_texture().get_image().get_data(),
		"disabling HDR thrusters removes only their HDR energy, not their original drawing")
	game.world.state = FlightWorld.State.DEAD
	game._feedback({"type": "death", "reason": "HULL BREACH",
		"impact_speed": 260.0, "position": Vector2(600, 450)})
	game._burst(Vector2(850, 450), game.REWARD, 6, 100.0)
	game.queue_redraw()
	await _frames(display, 3)
	display.material_crt.set_shader_parameter("output_max_linear_value", 4.0)
	RenderingServer.force_draw(false)
	check(_sample(display.effects_source.get_texture(), Vector2(600, 450)).a > 0.8
		and _sample(display.effects_source.get_texture(), Vector2(850, 450)).a < 0.01,
		"collision feedback marks impact sparks, but reward particles remain unmarked")
	check(_sample(probe.get_texture(), Vector2(600, 450)).r > 1.1
		and _sample(probe.get_texture(), Vector2(850, 450)).r <= 1.01,
		"actual collision sparks are HDR while pickup celebrations keep their old style")
	check(probe.get_texture().get_image().save_exr("res://build/qa/hdr-collision.exr") == OK,
		"capture floating-point collision energy and unchanged reward particles")
	values.hdr_collisions = false
	values.hdr_thrusters = true
	display.apply_settings(values)
	game.queue_redraw()
	await _frames(display, 3)
	check(_sample(display.effects_source.get_texture(), Vector2(600, 450)).a < 0.01,
		"collision HDR has its own independent off switch")
	game.particles.clear()
	game.rings.clear()
	values.hdr_collisions = true
	display.apply_settings(values)
	game._feedback({"type": "death", "reason": "FUEL EXHAUSTED",
		"impact_speed": 0.0, "position": Vector2(600, 450)})
	game.queue_redraw()
	await _frames(display, 3)
	check(_sample(display.effects_source.get_texture(), Vector2(600, 450)).a < 0.01,
		"non-collision failures do not accidentally become HDR explosions")
	display.set_screen("title")
	check(not display.material_crt.get_shader_parameter("hdr_effects_enabled")
		and display.effects_source.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"leaving flight disables the mask and prevents stale collision HDR on title artwork")
	game.progress.data.settings = _display_defaults()
	display.apply_settings(game.progress.data.settings)
	game.particles.clear()
	game.rings.clear()
	game.death_timer = 0.0

func _test_menu_information(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	var original_size := root.size
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var bounds := Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE)
		var previous := Rect2()
		check(game.ui.buttons.size() == 7, "the rendered main menu contains seven options")
		for button: Button in game.ui.buttons:
			check(bounds.encloses(button.get_global_rect())
				and not previous.intersects(button.get_global_rect()),
				"menu option fits without overlap at %s: %s" % [viewport_size, button.text])
			previous = button.get_global_rect()
		check(root.get_texture().get_image().save_png(
			"res://build/qa/menu-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture the seven-option main menu at %s" % viewport_size)
		for button: Button in game.ui.buttons:
			if button.text.ends_with("CREDITS"):
				button.pressed.emit()
				break
		await _frames(display, 3)
		check(game.ui.screen == "credits", "the menu Credits button opens its own screen")
		var disclaimer: Label
		for label: Node in game.ui.root.find_children("*", "Label", true, false):
			var credit := label as Label
			if credit.text.begins_with("All characters and companies"):
				disclaimer = credit
			check(bounds.encloses(credit.get_global_rect()),
				"credits text fits at %s: %s" % [viewport_size, credit.text])
			if credit.text.begins_with("Crafting:"):
				check(_has_color(display.source.get_texture(), credit.get_global_rect(), game.ui.TEXT),
					"the crafting credit renders visible themed text")
		check(disclaimer != null, "credits end with the fictional characters and companies disclaimer")
		if disclaimer != null:
			check(disclaimer.get_global_rect().end.y <= game.ui.buttons[0].global_position.y,
				"the wrapped disclaimer stays above the Back button at %s" % viewport_size)
		check(game.ui.buttons[0].has_focus() and bounds.encloses(game.ui.buttons[0].get_global_rect()),
			"credits provide a visible focused Back button")
		check(root.get_texture().get_image().save_png(
			"res://build/qa/credits-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture all credits at %s" % viewport_size)
		var escape := InputEventKey.new()
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape, true)
		check(game.screens == ["title"], "native Escape returns from Credits to the menu")
		await _frames(display, 2)
	var scores_selection := -1
	for index in range(game.ui.buttons.size()):
		if game.ui.buttons[index].text.ends_with("HIGH SCORES"):
			scores_selection = index
	check(scores_selection >= 0, "the rendered menu includes High Scores")
	if scores_selection >= 0:
		game.ui.focus_option(scores_selection)
		var shift := InputEventKey.new()
		shift.physical_keycode = KEY_SHIFT
		shift.keycode = KEY_SHIFT
		shift.location = KEY_LOCATION_RIGHT
		shift.pressed = true
		root.push_input(shift, true)
		check(game.ui.screen == "attract" and game._attract_track == 0,
			"native Right Shift opens the selected High Scores menu option")
		shift.pressed = false
		root.push_input(shift, true)
		var escape := InputEventKey.new()
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape, true)
		check(game.screens == ["title"] and game.ui.selected == scores_selection,
			"native Escape restores the High Scores menu selection")
	root.size = original_size
	await _frames(display, 2)

func _test_record_results(display: CRTDisplay, game: Node) -> void:
	var original_size := root.size
	var settings := display.settings.duplicate()
	game.screens.assign(["title"])
	game.ui.title(game.progress)
	game.queue_redraw()
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var subtitle := game.ui.root.find_child("TitleSubtitle", true, false) as Label
		var wordmark := game.ui.root.find_child("TitleWordmark", true, false) as Control
		check(subtitle != null, "title includes the SOAP subtitle at %s" % viewport_size)
		if subtitle != null:
			check(subtitle.text == "A SOAP (Space Opera and Parody)"
				and subtitle.get_global_rect().position.y >= wordmark.get_global_rect().end.y
				and is_equal_approx(subtitle.get_global_rect().get_center().x, wordmark.get_global_rect().get_center().x)
				and subtitle.size.y < wordmark.size.y * 0.2
				and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(subtitle.get_global_rect()),
				"the small SOAP subtitle fits centered below the title at %s" % viewport_size)
	check(root.get_texture().get_image().save_png("res://build/qa/title-soap-subtitle.png") == OK,
		"capture the subtitle beneath The Long Shift")
	root.size = Vector2i(1280, 800)
	game._launch(0, false)
	game.world.state = FlightWorld.State.COMPLETE
	game.world.stars_taken.fill(true)
	game.world.ticks = 720
	game.world.points = FlightWorld.campaign_score(game.world.ticks)
	game.screens.assign(["game", "results"])
	var record := {"new_best": true, "new_all_stars_best": true, "next_unlocked": true,
		"previous_time": 12.0, "style": {"letter": "A"}}
	game.ui.results(game.world, record, false, 0)
	game.queue_redraw()
	var effect := game.ui.root.find_child("HighScoreCelebration", true, false) as RecordCelebration
	check(effect != null, "a real results screen owns the high-score celebration")
	if effect == null:
		return
	effect.set_process(false)
	effect._process(0.55)
	await _frames(display, 3)
	var with_confetti := display.source.get_texture().get_image()
	effect.hide()
	await _frames(display, 2)
	var without_confetti := display.source.get_texture().get_image()
	for region: Rect2 in [Rect2(100, 30, 230, 650), Rect2(1110, 30, 230, 650)]:
		var scale := Vector2(with_confetti.get_size()) / CRTDisplay.CONTENT_SIZE
		var pixels := Rect2i(Vector2i(region.position * scale), Vector2i(region.size * scale))
		check(with_confetti.get_region(pixels).get_data() != without_confetti.get_region(pixels).get_data(),
			"confetti is visible above the results overlay on both sides: %s" % region)
	effect.show()
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var fits := true
		for control: Node in game.ui.root.find_children("*", "Control", true, false):
			if (control is Label or control is Button) and (control as Control).is_visible_in_tree():
				fits = fits and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(
					(control as Control).get_global_rect())
		check(fits and Rect2(Vector2(24, 24), CRTDisplay.CONTENT_SIZE - Vector2(48, 48)).encloses(
			effect.banner.get_global_rect())
			and game.ui.buttons.back().get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 55,
			"celebration, results and immediate navigation fit at %s" % viewport_size)
	check(root.get_texture().get_image().save_png("res://build/qa/record-celebration.png") == OK,
		"capture the glowing high-score banner and twin confetti bursts")
	root.size = Vector2i(960, 600)
	effect.elapsed = 0.0
	for frame in range(30):
		effect._process(0.1)
		await _frames(display, 1)
		check(root.get_texture().get_image().save_png(
			"res://build/qa/record-celebration-%02d.png" % frame) == OK,
			"capture record celebration animation frame %02d" % frame)
	effect._process(10.0)
	await _frames(display, 2)
	check(effect.particles.is_empty() and not effect.is_processing() and effect.banner.modulate == Color.WHITE,
		"the live celebration settles without a lingering flash or confetti")
	var quiet_settings := settings.duplicate()
	quiet_settings.reduced_motion = true
	display.apply_settings(quiet_settings)
	game.ui.results(game.world, record, false, 0)
	await _frames(display, 5)
	var quiet := game.ui.root.find_child("HighScoreCelebration", true, false) as RecordCelebration
	check(quiet != null and not quiet.is_processing() and quiet.particles.is_empty(),
		"reduced motion presents the record without animation")
	check(root.get_texture().get_image().save_png("res://build/qa/record-celebration-reduced-motion.png") == OK,
		"capture the static accessible high-score banner")
	var with_border := display.source.get_texture().get_image()
	var border_area := Rect2(quiet.banner.get_global_rect().position.x - 20,
		quiet.banner.get_global_rect().end.y + 6, quiet.banner.size.x + 40, 5)
	var border_scale := Vector2(with_border.get_size()) / CRTDisplay.CONTENT_SIZE
	var border_pixels := Rect2i(Vector2i(border_area.position * border_scale),
		Vector2i(border_area.size * border_scale))
	quiet.hide()
	await _frames(display, 2)
	check(with_border.get_region(border_pixels).get_data()
		!= display.source.get_texture().get_image().get_region(border_pixels).get_data(),
		"the static record border follows the laid-out banner rather than the top of the screen")
	game._on_action("retry", 0)
	check(game.ui.screen == "game" and game.ui.root.find_child("HighScoreCelebration", true, false) == null,
		"retry starts immediately and removes every result effect")
	display.apply_settings(settings)
	root.size = original_size
	await _frames(display, 2)

func _test_pilot_entry(display: CRTDisplay, game: Node) -> void:
	var original_size := root.size
	game.screens.assign(["title"])
	game._prompt_campaign(0)
	game.queue_redraw()
	var prompt := game.ui.root.get_child(0) as CampaignPilotPrompt
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var fits := true
		if not is_instance_valid(prompt.security_notice):
			check(false, "security notice remains open until acknowledged")
			return
		for control: Node in prompt.security_notice.find_children("*", "Control", true, false):
			if (control is Label or control is Button) and (control as Control).is_visible_in_tree():
				fits = fits and Rect2(Vector2(32, 32),
					CRTDisplay.CONTENT_SIZE - Vector2(64, 64)).encloses((control as Control).get_global_rect())
		check(fits, "security notice text and OK button fit at %s" % viewport_size)
	check(prompt.security_notice.is_ancestor_of(prompt.get_viewport().gui_get_focus_owner()),
		"the security notice owns keyboard focus before name entry")
	for code: Key in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
		check(prompt.security_notice.is_ancestor_of(prompt.get_viewport().gui_get_focus_owner()),
			"keyboard navigation keeps focus inside the security notice: %s" % OS.get_keycode_string(code))
	check(root.get_texture().get_image().save_png("res://build/qa/pilot-security-notice.png") == OK,
		"capture the security notice over the simplified pilot form")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter, true)
	enter.pressed = false
	root.push_input(enter, true)
	await _frames(display, 2)
	check(not is_instance_valid(prompt.security_notice) and prompt.username.has_focus()
		and game.ui.screen == "pilot",
		"Enter dismisses the notice and focuses the name field without starting the game")
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var fits := true
		for control: Node in prompt.find_children("*", "Control", true, false):
			if (control is Label or control is Button or control is LineEdit) and (control as Control).is_visible_in_tree():
				fits = fits and Rect2(Vector2(32, 32),
					CRTDisplay.CONTENT_SIZE - Vector2(64, 64)).encloses((control as Control).get_global_rect())
		var buttons := prompt.find_children("*", "Button", true, false)
		check(fits and buttons.size() == 1 and (buttons[0] as Button).text == "PLAY AS GUEST",
			"only username entry and Play as Guest are visible and fit at %s" % viewport_size)
	check(root.get_texture().get_image().save_png("res://build/qa/pilot-entry-simple.png") == OK,
		"capture username entry and the single guest-play control")
	prompt.username.text = ""
	for character: String in "Pilot-7":
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = character.unicode_at(0)
		root.push_input(key, true)
	check(prompt.username.text == "Pilot-7", "native typing reaches name entry after dismissing the notice")
	enter.pressed = true
	root.push_input(enter, true)
	enter.pressed = false
	root.push_input(enter, true)
	await _frames(display, 2)
	check(game.ui.screen == "game" and game.pilot.login == "Pilot-7",
		"Enter starts a named campaign without a separate lookup or confirmation step")
	root.size = original_size
	await _frames(display, 2)

func _test_attract_scores(display: CRTDisplay, game: Node) -> void:
	var original_settings := display.settings.duplicate()
	var rows: Array = []
	var portrait := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	portrait.fill(Color.WHITE)
	for index in range(10):
		var username := "ArcadePilot%02d" % index
		rows.append({"position": index + 1, "username": username, "score": 428425 - index * 257})
		if index < 9:
			game.scores.avatars[username.to_lower()] = GitHubPilot.amber_avatar(portrait)
	game.scores.tables[0] = rows
	game._advance_attract(10.0)
	game.queue_redraw()
	await _frames(display, 4)
	check(game.ui.screen == "attract", "menu idle transition renders a dedicated high-score screen")
	var avatars: Array[Node] = game.ui.root.find_children("ScoreAvatar*", "TextureRect", true, false)
	check(avatars.size() == 10 and (avatars[0] as TextureRect).texture != null
		and (avatars[9] as TextureRect).texture == null,
		"score rows render amber avatars or initials without losing the tenth rank")
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var fits := true
		for label: Node in game.ui.root.find_children("*", "Label", true, false):
			fits = fits and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses((label as Label).get_global_rect())
		check(fits, "all ten scores, flight title and controls fit at %dx%d" % [viewport_size.x, viewport_size.y])
		var browse := game.ui.root.find_child("ScoreBrowseKeys", true, false) as Control
		check(browse != null and is_equal_approx(browse.get_global_rect().get_center().x,
			CRTDisplay.CONTENT_SIZE.x * 0.5)
			and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(browse.get_global_rect()),
			"bordered score browsing keys stay centered and fit at %s" % viewport_size)
		if browse != null:
			var last_row := avatars[9].get_parent().get_parent() as Control
			check(browse.get_global_rect().position.y >= last_row.get_global_rect().end.y + 16,
				"score browsing keys stay below the tenth rank at %s" % viewport_size)
			for rotation: float in [-3.0, 0.0, 3.0]:
				var calibrated := original_settings.duplicate()
				if not is_zero_approx(rotation):
					calibrated.merge({"overscan": 0.1, "scale_y": 1.05,
						"offset_y": 0.025, "image_rotation": rotation}, true)
				display.apply_settings(calibrated)
				await _frames(display, 2)
				for keycap: Node in browse.find_children("*", "PanelContainer", true, false):
					var area := (keycap as Control).get_global_rect()
					var visible := true
					for corner: Vector2 in [area.position, area.end,
						Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
						var point := corner / CRTDisplay.CONTENT_SIZE * display.size
						for step in range(32):
							point += (corner - display.display_to_content(point)) \
								/ CRTDisplay.CONTENT_SIZE * display.size * 0.65
						visible = visible and Rect2(Vector2(4, 4), display.size - Vector2(8, 8)).has_point(point)
					check(visible, "%s keycap stays fully on the CRT at %s with rotation %.1f" % [
						(keycap.get_child(0) as Label).text, viewport_size, rotation])
			if viewport_size == Vector2i(1280, 800):
				check(root.get_texture().get_image().save_png(
					"res://build/qa/attract-scores-calibrated.png") == OK,
					"capture score keycaps with overscan, vertical offset and rotation")
			display.apply_settings(original_settings)
			await _frames(display, 2)
	check(root.get_texture().get_image().save_png("res://build/qa/attract-scores.png") == OK,
		"capture full ten-rank CRT leaderboard with avatars and fallback initials")
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	root.push_input(right, true)
	check(game._attract_track == 1, "forwarded native arrow input browses the score carousel")
	var shift := InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	shift.keycode = KEY_SHIFT
	shift.location = KEY_LOCATION_LEFT
	shift.pressed = true
	root.push_input(shift, true)
	check(game._attract_track == 0, "forwarded native left Shift browses backward")
	shift.pressed = false
	root.push_input(shift, true)
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter, true)
	await _frames(display, 2)
	check(game.screens == ["title"] and game.ui.screen == "title",
		"forwarded Enter dismisses scores without starting the selected campaign")
	game.scores.tables.erase(0)

func _test_map_overviews(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/maps")
	var html := "<!doctype html><meta charset=\"utf-8\"><title>THE LONG SHIFT / flow map review</title>"
	html += "<style>body{background:#120b08;color:#ffe1a3;font:16px monospace;margin:2em}figure{margin:2em 0}img{width:100%;max-width:1440px}a{color:#ffb32e}figcaption{max-width:90em}</style>"
	html += "<h1>THE LONG SHIFT / FLOW-1 MAP REVIEW</h1><p>Seed 0. Normal game renderer, overview zoom. Play the flights to judge movement and timing.</p>"
	game.ui.root.hide()
	for index in range(game.levels.size()):
		game._launch(index, false, 0)
		var level: Dictionary = game.world.level
		game.world.elapsed = 1.0
		game.camera_center = level.bounds.get_center()
		game.zoom = minf(1360.0 / level.bounds.size.x, 800.0 / level.bounds.size.y)
		game.transition = 0.0
		game.best_ghost.clear()
		game.queue_redraw()
		await _frames(display, 3)
		var name := "%02d-%s.png" % [index + 1, str(level.name).to_lower().replace(" ", "-").replace(",", "")]
		var image := display.source.get_texture().get_image()
		check(not image.is_empty() and _has_color(display.source.get_texture(),
			Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE), game.ORANGE, 0.15),
			"flight %02d renders its map geometry at overview scale" % (index + 1))
		check(image.save_png("res://build/maps/" + name) == OK,
			"save flight %02d overview" % (index + 1))
		html += "<figure><a href=\"%s\"><img loading=\"lazy\" src=\"%s\" alt=\"%s\"></a><figcaption>%02d / %s<br>%s</figcaption></figure>" % [
			name, name, str(level.name).xml_escape(), index + 1, str(level.name).xml_escape(),
			str(level.get("flow_goal", "ROLE-BASED ROOMS / THREE LOOPS / SAME-SEED RETRY")).xml_escape()]
	var file := FileAccess.open("res://build/maps/index.html", FileAccess.WRITE)
	check(file != null, "create the map-review gallery")
	if file != null:
		file.store_string(html)
		file.close()
	game.ui.root.show()

func _test_breath_overlay(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	game.breath_microphone.free()
	var mic := FakeBreathMicrophone.new()
	game.add_child(mic)
	game.breath_microphone = mic
	game._launch(0, false, 1982)
	var level := Campaign.endless_level()
	level.bounds = Rect2(0, 0, 1440, 900)
	level.start = Vector2(690, 450)
	level.exit = Vector2(760, 450)
	level.stars = [Vector2(100, 100), Vector2(200, 100), Vector2(300, 100)]
	level.medal_times = {"gold": 25.0, "silver": 30.0, "bronze": 40.0}
	game.world.reset(level)
	game.world.stars_taken.fill(true)
	game.world.fuel = 0
	game.world.angle = 0
	game.camera_center = Vector2(720, 450)
	game.zoom = 1
	game.flight_started = true
	game.input_armed = true
	game._emit_hud()
	game._physics_process(1.0 / 120)
	await _frames(display, 3)
	var overlay: BreathOverlay = game.breath_overlay
	check(is_instance_valid(overlay) and overlay.is_visible_in_tree(),
		"eligible fuel exhaustion opens the microphone offer in the real HUD")
	check(Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(overlay.get_global_rect()),
		"emergency instructions and buttons fit inside the game viewport")
	check(overlay.get_global_rect().position.y > 500,
		"the emergency panel leaves the staged ship and exit unobscured")
	check(display.source.get_texture().get_image().save_png("res://build/qa/breath-offer.png") == OK,
		"capture the real microphone offer")
	game._on_action("breath_enable", 0)
	game._on_action("breath_enable", 0)
	for frame in range(120):
		game._poll_breath(1.0 / 60)
		game._physics_process(1.0 / 120)
	check(mic.starts == 1 and game.world.breath.remaining == 0 and game.world.ticks == 0,
		"one opt-in request waits without consuming countdown or simulation time")
	mic.live = true
	for frame in range(45):
		game._poll_breath(1.0 / 60)
	check(game.world.breath.state == BreathRescue.State.ACTIVE and game.world.breath.remaining == 10,
		"ambient calibration makes the full countdown available")
	mic.blowing = true
	for frame in range(40):
		game._poll_breath(1.0 / 60)
	overlay._process(0.1)
	check(overlay.meter.value > 0.9 and overlay.status.text.contains("10.0s"),
		"the live amber meter and countdown respond to sustained simulated wind")
	for tick in range(8):
		game._physics_process(1.0 / 120)
	check(not game.particles.is_empty() and game.world.velocity.x > 0 and game.world.fuel == 0,
		"breath creates real motion and exhaust without replenishing fuel")
	game.queue_redraw()
	await _frames(display, 3)
	check(display.source.get_texture().get_image().save_png("res://build/qa/breath-active.png") == OK,
		"capture active breath feedback")
	var stops_before := mic.stops
	for tick in range(150):
		game._physics_process(1.0 / 120)
	check(game.world.state == FlightWorld.State.COMPLETE and game.world.breath.state == BreathRescue.State.WON,
		"simulated breath crosses the ordinary unlocked exit")
	check(game.ui.screen == "results" and mic.stops > stops_before and game.breath_overlay == null,
		"normal results release microphone resources and remove the emergency panel")
	var titles: Array[String] = []
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		titles.append((label as Label).text)
	check("YOU BLEW IT!" in titles and "And somehow, that's a good thing." in titles,
		"normal results include both secret-achievement messages")
	await _frames(display, 3)
	check(display.source.get_texture().get_image().save_png("res://build/qa/breath-win.png") == OK,
		"capture the breath victory results")
	game.world.breath.state = BreathRescue.State.ACTIVE
	game._show_breath()
	stops_before = mic.stops
	game._on_action("pause", 0)
	check(game.world.breath.state == BreathRescue.State.FAILED and mic.stops > stops_before \
		and game.breath_overlay == null, "pause cancels emergency input without leaving an orphaned panel")

func _test_title_logos(display: CRTDisplay, game: Node) -> void:
	var original_size := root.size
	game.screens.assign(["title"])
	game.ui.title(game.progress)
	game.queue_redraw()
	var logos := game.ui.root.find_child("ParodyLogos", true, false) as HBoxContainer
	check(logos != null, "title includes the three secondary parody logos")
	if logos == null:
		return
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		if not is_instance_valid(logos):
			check(false, "title logo layout was unexpectedly replaced by " + game.ui.screen)
			return
		var area := logos.get_global_rect()
		check(Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(area)
			and area.position.x > CRTDisplay.CONTENT_SIZE.x * 0.37
			and area.position.y > CRTDisplay.CONTENT_SIZE.y * 0.75,
			"parody logos sit safely in the bottom-right at %s" % viewport_size)
		check(logos.get_child_count() == 3, "all three parody logos appear at %s" % viewport_size)
		for logo: TextureRect in logos.get_children():
			check(logo.texture != null and logo.texture is AtlasTexture
				and logo.texture.region.size.x > 0 and logo.texture.region.size.y > 0
				and logo.mouse_filter == Control.MOUSE_FILTER_IGNORE
				and logo.focus_mode == Control.FOCUS_NONE,
				"%s has tightly cropped artwork and never intercepts menu input" % logo.name)
			var expected_width: float = {"TESLOP": 152.0, "SPACEFLEX": 360.0, "STARLEAK": 256.0}[str(logo.name)]
			check(logo.size.is_equal_approx(Vector2(expected_width, 128)),
				"%s renders at twice its original dimensions" % logo.name)
			check(logo.texture.atlas.get_image().has_mipmaps(),
				"%s uses mipmaps to smooth downscaled edges" % logo.name)
			check(logo.self_modulate.a < 0.8 and logo.size.y < 150,
				"%s stays visually secondary to the title" % logo.name)
			for button: Button in game.ui.buttons:
				check(not button.get_global_rect().intersects(logo.get_global_rect()),
					"%s never overlaps a menu button at %s" % [logo.name, viewport_size])
		check(root.get_texture().get_image().save_png(
			"res://build/qa/title-logos-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture title logo layout at %s" % viewport_size)
	root.size = original_size
	game._launch(0, false)
	check(game.ui.root.find_child("ParodyLogos", true, false) == null,
		"title branding is removed during gameplay")

func _run() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	if DisplayServer.get_name() == "headless":
		push_error("CRT rendering checks require a graphical renderer, not --headless.")
		quit(1)
		return
	var watchdog := Timer.new()
	watchdog.one_shot = true
	root.add_child(watchdog)
	watchdog.start(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("CRT rendering checks timed out waiting for a rendered frame.")
		quit(1))
	var display := load("res://scenes/main.tscn").instantiate() as CRTDisplay
	var game := display.get_node("Source/Game")
	game.pilot.free()
	game.set_script(RenderGame)
	game.progress.save_path = save_path
	root.add_child(display)
	game.progress.data.all_levels_unlocked = true
	game.progress.data.settings.hdr_enabled = false
	game.progress.data.settings.color_scheme = "defaultamber"
	game._apply_color_scheme()
	display.apply_settings(game.progress.data.settings)
	display.set_process(false)
	game.set_process(false)
	game.set_physics_process(false)
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	if "--records-only" in OS.get_cmdline_user_args():
		await _test_record_results(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Record celebration render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--pilot-only" in OS.get_cmdline_user_args():
		await _test_pilot_entry(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Pilot entry render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--scores-only" in OS.get_cmdline_user_args():
		await _test_attract_scores(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Score menu render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	await _test_title_logos(display, game)
	if "--title-logos-only" in OS.get_cmdline_user_args():
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Title logo render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	await _test_clean_flight(display, game)
	if "--presentation-only" in OS.get_cmdline_user_args():
		game._launch(0, false)
		game.progress.data.settings.color_scheme = "solarflare"
		game._apply_color_scheme()
		game.ui.results(game.world, {"next_unlocked": true, "style": {"letter": "B"}}, false, 0)
		await _frames(display, 3)
		check(root.get_texture().get_image().save_png("res://build/qa/clean-results.png") == OK,
			"capture compact flight results")
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Presentation render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--palette-title-only" in OS.get_cmdline_user_args():
		await _test_monochrome_title(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Palette title checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--menus-only" in OS.get_cmdline_user_args():
		await _test_menu_information(display, game)
		await _test_attract_scores(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Menu render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--breath-only" in OS.get_cmdline_user_args():
		await _test_breath_overlay(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Breath render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--maps-only" in OS.get_cmdline_user_args():
		await _test_map_overviews(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Map render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	game._on_action("replay_intro", 0)
	var startup := game.ui.root.get_child(0) as FlightStartup
	startup.set_process(false)
	await _frames(display, 4)
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	var space := startup.find_child("SpaceDrift", true, false) as FlightStartup.SpaceDrift
	space.set_process(false)
	check(root.get_texture().get_image().save_png("res://build/qa/story-space.png") == OK,
		"capture screen zero with the transparent car over the native starfield")
	check(startup.adrift_label.is_visible_in_tree()
		and startup.adrift_label.get_global_rect().end.y < startup.skip_hint.get_global_rect().position.y,
		"the native live adrift counter fits above the opening screen's skip instructions")
	var launch_story := startup.find_child("LaunchStory", true, false) as Label
	check(launch_story.get_global_rect().end.y <= space.get_global_rect().position.y,
		"the launch setup fits above the floating car without overlapping it")
	await _check_story_layout(display, startup, "launch")
	var before_counter := startup.adrift_label.text
	OS.delay_msec(1100)
	startup._process(0.0)
	check(startup.adrift_label.text != before_counter,
		"the opening adrift counter advances after a real elapsed second")
	var before_stars := display.source.get_texture().get_image().get_region(Rect2i(100, 100, 200, 100)).get_data()
	space._process(3.0)
	await _frames(display, 2)
	var after_stars := display.source.get_texture().get_image().get_region(Rect2i(100, 100, 200, 100)).get_data()
	check(before_stars != after_stars, "the starfield visibly drifts and twinkles behind the car")
	startup._process(8.0)
	await _frames(display, 2)
	var reaction := startup.find_child("NewsReaction", true, false) as Label
	check(reaction.is_visible_in_tree()
		and reaction.get_global_rect().end.y < startup.skip_hint.get_global_rect().position.y,
		"Starman's news reaction remains readable above the skip hint")
	await _check_story_layout(display, startup, "news")
	check(root.get_texture().get_image().save_png("res://build/qa/story-bubble.png") == OK,
		"capture the flying-bubble broadcast as the first screen")
	startup._process(8.0)
	startup._process(5.5)
	await _frames(display, 2)
	check(startup.skip_hint.get_global_rect().end.y <= CRTDisplay.CONTENT_SIZE.y
		and startup.skip_hint.is_visible_in_tree(),
		"terminal skip instructions remain visible within the game viewport")
	await _check_story_layout(display, startup, "awakening")
	check(root.get_texture().get_image().save_png("res://build/qa/startup-terminal.png") == OK,
		"capture Starman's update as the second screen with native Godot text")
	startup._process(4.0)
	startup._process(3.0)
	await _frames(display, 2)
	check(root.get_texture().get_image().save_png("res://build/qa/story-download.png") == OK,
		"capture the third screen downloading at 50 percent")
	startup._process(9.0)
	await _frames(display, 2)
	var mission := startup.find_child("HomeMessage", true, false) as Label
	var instructions := startup.find_child("FlightInstructions", true, false) as Label
	check(instructions.is_visible_in_tree()
		and instructions.get_global_rect().end.y <= startup.output.get_global_rect().position.y,
		"the installer instructions do not overlap the staged installation log")
	check(mission.is_visible_in_tree() and mission.get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 32,
		"the complete mission message fits within the installation screen")
	await _check_story_layout(display, startup, "installed")
	check(root.get_texture().get_image().save_png("res://build/qa/story-installed.png") == OK,
		"capture installed thrusters and the native Godot mission message")
	startup._process(14.0)
	game.queue_redraw()
	await _frames(display, 4)
	check(game.ui.root.find_children("*", "Label", true, false).is_empty()
		and game.ui.root.find_child("TitleWordmark", true, false).is_visible_in_tree(),
		"the rendered title retains its logo without header, slogans, status, or footer labels")
	check(not _has_color(display.source.get_texture(), Rect2(365, 416, 180, 24), game.MUTED)
		and not _has_color(display.source.get_texture(), Rect2(1205, 430, 135, 23), game.HONEY)
		and float(display.material_crt.get_shader_parameter("burn_in")) == 0.0,
		"Earth/Pilot captions and CRT ghost text are absent from the clean main menu")
	check(root.get_texture().get_image().save_png("res://build/qa/crt-title.png") == OK,
		"capture the GL-rendered title")
	await _test_menu_information(display, game)
	await _test_attract_scores(display, game)
	game._on_action("play", 0)
	if game.ui.screen == "startup":
		game._finish_startup()
	var pilot_prompt := game.ui.root.get_child(0) as CampaignPilotPrompt
	pilot_prompt._dismiss_security_notice()
	pilot_prompt.reduced_motion = true
	pilot_prompt.username.text = "@ELONMUSK"
	pilot_prompt.username.text_changed.emit(pilot_prompt.username.text)
	await _frames(display, 3)
	pilot_prompt.username.text = ""
	pilot_prompt.username.grab_focus()
	for character: String in "@El_on./ Musk-7":
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = character.unicode_at(0)
		root.push_input(key, true)
		await _frames(display, 1)
	check(pilot_prompt.username.text == "ElonMusk-7",
		"native text events reject unsupported characters without blocking valid input (got %s)" % [
			pilot_prompt.username.text])
	pilot_prompt.username.text = "ELONMUSK"
	pilot_prompt.username.text_changed.emit(pilot_prompt.username.text)
	await _frames(display, 2)
	check(pilot_prompt.fan.is_visible_in_tree()
		and pilot_prompt.fan.get_global_rect().end.x < CRTDisplay.CONTENT_SIZE.x - 32,
		"the Elon greeting is visible and fits inside the campaign identity prompt")
	await _check_story_layout(display, pilot_prompt, "pilot identity")
	check(root.get_texture().get_image().save_png("res://build/qa/campaign-pilot.png") == OK,
		"capture native username entry and the case-insensitive Elon greeting")
	pilot_prompt._guest()
	game.transition = 0.0
	game.queue_redraw()
	await _frames(display, 3)
	var flight_history: Texture2D = display.material_crt.get_shader_parameter("history_texture")
	var title_ghost := _sample(flight_history, Vector2(160, 190)).r
	check(title_ghost < 0.2,
		"launching a flight cannot capture bright title lettering into temporal history (%0.4f)" % title_ghost)
	check(root.get_texture().get_image().save_png("res://build/qa/crt-flight.png") == OK,
		"capture gameplay and HUD through the same final shader")
	check(not game.ui.hud.has("goals") and not game.ui.hud.has("score") and not game.ui.hud.has("streak")
		and game.ui.hud.time.is_visible_in_tree() and game.ui.hud.stars.is_visible_in_tree(),
		"campaign instruments retain time and stars without center mastery or score clutter")
	check(game.ui.tutorial.get_global_rect().end.y <= CRTDisplay.CONTENT_SIZE.y - 25
		and game.ui.thrust_left.get_global_rect().position.x > game.ui.tutorial.get_global_rect().end.x,
		"coaching and compact Shift keys fit in separate readable bottom groups")
	check(float(display.material_crt.get_shader_parameter("burn_in")) == 0.0
		and float(game.progress.data.settings.burn_in) > 0.0,
		"flight suppresses simulated title burn-in without altering saved CRT preferences")
	var rocket: Vector2 = (game.world.position - game.camera_center) * game.zoom + CRTDisplay.CONTENT_SIZE * 0.5
	var sample_rect := Rect2i(Vector2i(rocket + Vector2(-35, -35)), Vector2i(180, 170))
	var source_scale := Vector2(display.source.get_texture().get_size()) / CRTDisplay.CONTENT_SIZE
	sample_rect = Rect2i(Vector2i(Vector2(sample_rect.position) * source_scale), Vector2i(Vector2(sample_rect.size) * source_scale))
	var stopped_ship := display.source.get_texture().get_image().get_region(sample_rect).get_data()
	game.world.velocity = Vector2(0, 260)
	game.queue_redraw()
	await _frames(display, 3)
	check(stopped_ship == display.source.get_texture().get_image().get_region(sample_rect).get_data()
		and game.world.angle == 0.0, "changing velocity adds no arrow, rest indicator, label or drift tick around the ship")
	game._launch(0, true, 42)
	await _frames(display, 3)
	var seed_caption := false
	for item: Node in game.ui.root.find_children("*", "Label", true, false):
		seed_caption = seed_caption or (item as Label).text == "SEED 42"
	check(seed_caption, "the launched course seed renders in the endless HUD")
	check(game.ui.hud.score.is_visible_in_tree() and game.ui.hud.streak.is_visible_in_tree()
		and game.ui.hud.score.get_global_rect().end.x < game.ui.hud.streak.get_global_rect().position.x
		and game.ui.buttons[0].get_global_rect().end.x <= CRTDisplay.CONTENT_SIZE.x - 25,
		"endless score and streak remain readable beside stars and pause")
	game._launch(0, false)
	game.world.state = FlightWorld.State.COMPLETE
	game.world.fuel = 95
	game.ui.results(game.world, {"new_best": true, "previous_time": 12.0,
		"mastery": game.world.goals(), "next_unlocked": true}, false, 0)
	await _frames(display, 3)
	check(game.ui.buttons.back().get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 55,
		"compact campaign results keep navigation above the footer")
	var result_text := ""
	for item: Node in game.ui.root.find_children("*", "Label", true, false):
		result_text += (item as Label).text + "\n"
	check(result_text.contains("FLIGHT TIME") and result_text.contains("STARS")
		and not result_text.contains("PAR") and not result_text.contains("BURNS")
		and not result_text.contains("SAVED") and not result_text.contains("NEAR MISSES"),
		"results retain core stats without mastery, targets or detailed telemetry")
	check(root.get_texture().get_image().save_png("res://build/qa/gameplay-goals-results.png") == OK,
		"capture independent current-run and saved mastery results")
	game.screens.assign(["title", "levels"])
	game.progress.data.all_levels_unlocked = false
	game.progress.data.unlocked = 1
	game.ui.level_select(game.levels, game.progress)
	await _frames(display, 3)
	var locked_cards: bool = not game.ui.buttons[0].disabled
	for index in range(1, game.levels.size()):
		locked_cards = locked_cards and game.ui.buttons[index].disabled and game.ui.buttons[index].text.contains("LOCKED")
	check(locked_cards, "fresh campaign renders one ready flight and 22 visibly locked cards")
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var all_visible := true
		var safe_area := Rect2(65, 155, 1310, 620)
		for index in range(game.levels.size() + 1):
			all_visible = all_visible and safe_area.encloses(game.ui.buttons[index].get_global_rect())
		check(all_visible and game.ui.root.find_children("*", "ScrollContainer", true, false).is_empty()
			and game.ui.buttons.back().get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 55,
			"all missions and Endless fit without scrolling at %s" % viewport_size)
		check(root.get_texture().get_image().save_png("res://build/qa/flight-grid-%dx%d.png" % [
			viewport_size.x, viewport_size.y]) == OK,
			"capture the complete mission grid and glowing Endless option at %s" % viewport_size)
	var endless: Button = game.ui.buttons[game.levels.size()]
	var glow := endless.get_theme_stylebox("normal") as StyleBoxFlat
	check(endless.text == "ENDLESS MODE" and glow.shadow_size > 0 and glow.shadow_color.a > 0,
		"the final grid tile has a persistent glow even without focus")
	root.size = Vector2i(1280, 800)
	await _frames(display, 3)
	check(game.ui.buttons[0].text.split("\n").size() == 2
		and not game.ui.buttons[0].text.contains("T≤") and not game.ui.buttons[0].text.contains("B≤"),
		"flight-log entries render only flight identity and ready/record status, without mastery rows")
	check(root.get_texture().get_image().save_png("res://build/qa/gameplay-flight-log.png") == OK,
		"capture the uncluttered flight selector without mastery rows")
	game.progress.data.all_levels_unlocked = true
	game._launch(20, false)
	game.ui.results(game.world, {"next_unlocked": true}, false, 19)
	check(game.ui.buttons[0].text == "NEXT FLIGHT",
		"flight twenty results continue to the appended exploration flight")
	game.ui.results(game.world, {"next_unlocked": true}, false, 20)
	check(game.ui.buttons[0].text == "NEXT FLIGHT",
		"the vertical exploration flight continues to the spiral maze")
	game.ui.results(game.world, {"next_unlocked": true}, false, 21)
	check(game.ui.buttons[0].text == "NEXT FLIGHT",
		"the spiral maze continues to the procedural expedition")
	game.ui.results(game.world, {}, false, 22)
	check(game.ui.buttons[0].text != "NEXT FLIGHT",
		"the new final flight has no nonexistent next flight")
	game.ui.game_hud(game.world.level, 20, false, false)
	game.transition = 0.0
	for stage: Dictionary in [
		{"name": "descent", "position": Vector2(450, 3000), "velocity": Vector2(0, 300)},
		{"name": "ascent", "position": Vector2(3350, 3000), "velocity": Vector2(0, -300)},
		{"name": "rooms", "position": Vector2(1350, 2800), "velocity": Vector2.ZERO}]:
		game.world.position = stage.position
		game.world.previous_position = stage.position
		game.world.velocity = stage.velocity
		game.world.angle = stage.velocity.angle() if stage.velocity != Vector2.ZERO else 0.0
		game.camera_focus = stage.position
		game.zoom = 0.9
		game._snap_camera()
		check(absf(game.camera_center.y - game.world.position.y) < 1,
			"vertical exploration camera follows the %s stage" % stage.name)
		game.queue_redraw()
		await _frames(display, 3)
		check(root.get_texture().get_image().save_png("res://build/qa/vertical-%s.png" % stage.name) == OK,
			"capture the vertical flight %s with actual room geometry and HUD" % stage.name)
	game._launch(21, false)
	game.world.position = Vector2(2575, 2200)
	game.world.previous_position = game.world.position
	game.world.angle = PI * 0.5
	game.camera_focus = game.world.position
	game.zoom = 0.9
	game._snap_camera()
	game.transition = 0.0
	game.queue_redraw()
	await _frames(display, 3)
	check(root.get_texture().get_image().save_png("res://build/qa/spiral-inner-coil.png") == OK,
		"capture the nested spiral corridors, ship, and flight identity")
	game._launch(22, false, 42)
	game.world.position = game.world.level.route[3]
	game.world.previous_position = game.world.position
	game.camera_focus = game.world.position
	game._snap_camera()
	game.transition = 0.0
	game.queue_redraw()
	await _frames(display, 3)
	var seed_visible := false
	for item: Node in game.ui.root.find_children("*", "Label", true, false):
		seed_visible = seed_visible or (item as Label).text.contains("SEED 42 / RETRY KEEPS THIS MAZE")
	check(seed_visible and root.get_texture().get_image().save_png("res://build/qa/procedural-rooms.png") == OK,
		"procedural rooms render with room exits, flight identity, and reproducible seed")
	game.ui.results(game.world, {"new_all_stars_best": true, "previous_time": 20.0}, false, 22)
	await _frames(display, 3)
	var result_labels := ""
	for item: Node in game.ui.root.find_children("*", "Label", true, false):
		result_labels += (item as Label).text + "\n"
	check(result_labels.contains("NEW ALL-STARS BEST / THIS SEED") and not result_labels.contains("GHOST RECORDED"),
		"maze records identify a seed-specific best without promising an unsupported ghost")
	check(game.ui.buttons.any(func(button: Button) -> bool: return button.text == "RETRY THIS MAZE")
		and game.ui.buttons.any(func(button: Button) -> bool: return button.text == "NEW MAZE / NEW SEED")
		and game.ui.buttons.back().get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 55,
		"procedural results separate retry from rerolling and keep navigation above the footer")
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800)]:
		root.size = viewport_size
		await _frames(display, 3)
		for index in range(3):
			game._launch(index, false)
			game.transition = 0.0
			game.queue_redraw()
			await _frames(display, 3)
			check(game.ui.hud.time.get_global_rect().end.x < game.ui.hud.stars.get_global_rect().position.x
				and game.ui.buttons[0].get_global_rect().end.x <= CRTDisplay.CONTENT_SIZE.x - 25
				and game.ui.tutorial.get_global_rect().end.y <= CRTDisplay.CONTENT_SIZE.y - 25
				and game.ui.thrust_left.get_global_rect().position.x > game.ui.tutorial.get_global_rect().end.x,
				"opening flight %d instruments, pause, coaching and keys fit at %s" % [index + 1, viewport_size])
			check(root.get_texture().get_image().save_png("res://build/qa/opening-%d-%dx%d.png" % [
				index + 1, viewport_size.x, viewport_size.y]) == OK,
				"capture opening flight %d at %s" % [index + 1, viewport_size])
	game._launch(0, true)
	game.world.reset(Campaign.endless_level(), false, true, 1982)
	game.camera_focus = Vector2(1050, 500)
	game.zoom = 0.85
	game._snap_camera()
	game.transition = 0.0
	game.queue_redraw()
	await _frames(display, 3)
	check(root.get_texture().get_image().save_png("res://build/qa/endless-satellites.png") == OK,
		"capture endless pillars as solar-array satellites at gameplay scale")
	var walls: Array = game.world.level.walls.duplicate()
	var pillar: Rect2 = walls[1]
	var center: Vector2 = (pillar.get_center() - game.camera_center) * game.zoom + CRTDisplay.CONTENT_SIZE * 0.5
	var source_image := display.source.get_texture().get_image()
	var pixel_scale := Vector2(source_image.get_size()) / CRTDisplay.CONTENT_SIZE
	var body_region := Rect2i(Vector2i((center - Vector2(12, 20)) * pixel_scale),
		Vector2i(Vector2(24, 40) * pixel_scale))
	var satellite_pixels := source_image.get_region(body_region).get_data()
	var markers: Array = game.world.level.markers
	game.world.level.markers = []
	game.queue_redraw()
	await _frames(display, 2)
	check(source_image.get_data() == display.source.get_texture().get_image().get_data(),
		"endless encounter and bonus-route metadata add no on-screen text notes")
	game.world.level.markers = markers
	var clearance: float = game.world.clearance(pillar.get_center(), 0, game.world.elapsed)
	game.world.endless = false
	game.queue_redraw()
	await _frames(display, 2)
	check(satellite_pixels != display.source.get_texture().get_image().get_region(body_region).get_data(),
		"endless pillars use distinct satellite artwork while campaign pillars retain their wall rendering")
	check(game.world.level.walls == walls
		and game.world.clearance(pillar.get_center(), 0, game.world.elapsed) == clearance,
		"satellite rendering preserves obstacle geometry and collision clearance")
	# Read a retained target, not the platform's potentially double-buffered window.
	var probe := SubViewport.new()
	probe.size = Vector2i(CRTDisplay.CONTENT_SIZE)
	probe.disable_3d = true
	probe.use_hdr_2d = display.source.use_hdr_2d
	probe.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(probe)
	var final_plate := TextureRect.new()
	final_plate.size = CRTDisplay.CONTENT_SIZE
	final_plate.texture = display.source.get_texture()
	final_plate.material = display.material_crt
	probe.add_child(final_plate)
	await _test_no_minimap(display, game)
	await _test_crash_messages(display, game)
	await _test_all_stars_ghost(display, game)
	await _test_monochrome_title(display, game)
	await _test_palettes(display, game, probe.get_texture())
	await _test_hazards(display, game)
	await _test_progression(display, game)
	await _test_hdr_effects(display, game, probe)
	game.hide()
	game.ui.hide()
	var black := ColorRect.new()
	black.size = CRTDisplay.CONTENT_SIZE
	black.color = Color.BLACK
	display.source.add_child(black)
	var marker := ColorRect.new()
	marker.position = Vector2(240, 400)
	marker.size = Vector2(64, 48)
	marker.color = Color(1.0, 0.65, 0.25)
	display.source.add_child(marker)
	var values := _display_defaults()
	for key: String in ["curvature_enabled", "alignment_enabled", "rounded_corners",
		"vignette_enabled", "reflection_enabled", "glow_enabled", "burn_enabled",
		"scanlines_enabled", "roll_enabled", "jitter_enabled", "tear_enabled",
		"hold_enabled", "ghost_enabled", "noise_enabled"]:
		values[key] = false
	for key: String in ["corner_darkness", "edge_shadow", "bezel_shadow", "glass_tint", "motion_blur"]:
		values[key] = 0.0
	values.trail_intensity = 0.8
	values.persistence_duration = 0.5
	values.persistence_cap = 0.7
	display.apply_settings(values)
	display.set_screen("game")
	await _frames(display, 3)
	var old_position := marker.position + marker.size * 0.5
	var history: Texture2D = display.material_crt.get_shader_parameter("history_texture")
	check(_sample(history, old_position).r > 0.6 and _sample(history, old_position).r <= 0.71,
		"feedback captures bright source highlights and enforces the brightness cap")
	marker.position.x += 320
	await _frames(display, 1)
	history = display.material_crt.get_shader_parameter("history_texture")
	var after_move := _sample(history, old_position).r
	check(_sample(display.source.get_texture(), old_position).r < 0.01 and after_move > 0.3,
		"previous-frame information leaves a trail where the current source is black")
	check(_sample(probe.get_texture(), old_position).r > 0.1,
		"the final GL pass displays temporal phosphor afterglow")
	await _frames(display, 30)
	history = display.material_crt.get_shader_parameter("history_texture")
	var faded := _sample(history, old_position).r
	check(faded < after_move * 0.05,
		"history fades instead of accumulating stale frames (%0.4f -> %0.4f)" % [after_move, faded])
	values.persistence_duration = 2.0
	values.decay_rate = 0.25
	display.apply_settings(values)
	await _frames(display, 4)
	var slow_trail_position := marker.position + marker.size * 0.5
	marker.position.x += 180
	await _frames(display, 128, 1.0 / 15.0)
	history = display.material_crt.get_shader_parameter("history_texture")
	check(_sample(history, slow_trail_position).r < 0.025,
		"slow-decay 8-bit feedback does not get stuck at a quantization floor")
	values.persistence_enabled = false
	display.apply_settings(values)
	await _frames(display, 2)
	check(_sample(probe.get_texture(), old_position).r < 0.01,
		"disabling persistence removes previous-frame imagery immediately")
	values.warm_highlights = 0.0
	display.apply_settings(values)
	await _frames(display, 2)
	var highlight_position := marker.position + marker.size * 0.5
	var original_highlight := _sample(probe.get_texture(), highlight_position)
	values.warm_highlights = 0.85
	display.apply_settings(values)
	await _frames(display, 2)
	var bright_highlight := _sample(probe.get_texture(), highlight_position)
	check(bright_highlight.g > original_highlight.g + 0.15
		and bright_highlight.r > bright_highlight.g and bright_highlight.g > bright_highlight.b,
		"warm highlight boost visibly brightens orange without losing its hue")
	marker.color = Color("#120b08")
	await _frames(display, 2)
	var dark_pixel := _sample(probe.get_texture(), highlight_position)
	check(absf(dark_pixel.r - marker.color.r) < 0.01,
		"warm highlight boost leaves deep amber shadows unchanged")
	marker.color = Color(0.2, 0.6, 1.0)
	await _frames(display, 2)
	check(absf(_sample(probe.get_texture(), highlight_position).g - marker.color.g) < 0.01,
		"warm highlight boost preserves non-warm palette colors")
	marker.color = Color(1.0, 0.65, 0.25)
	values.glow_enabled = true
	display.apply_settings(values)
	await _frames(display, 2)
	var halo_position := marker.position + Vector2(-4, marker.size.y * 0.5)
	var bright_halo := _sample(probe.get_texture(), halo_position)
	var bloomed_highlight := _sample(probe.get_texture(), highlight_position)
	check(bloomed_highlight.r > bloomed_highlight.g and bloomed_highlight.g < 0.97
		and bloomed_highlight.g > bloomed_highlight.b + 0.15,
		"SDR bloom preserves orange highlight detail instead of clipping to pale white: %s" % bloomed_highlight)
	values.warm_highlights = 0.0
	display.apply_settings(values)
	await _frames(display, 2)
	check(bright_halo.g > _sample(probe.get_texture(), halo_position).g + 0.015,
		"warm highlights emit a wider, brighter halo through the actual GL bloom pass")
	values.warm_highlights = 0.85
	display.apply_settings(values)
	await _frames(display, 2)
	check(probe.get_texture().get_image().save_png("res://build/qa/warm-highlights.png") == OK,
		"capture bright orange phosphor and its bloom against black")
	values.glow_enabled = false
	values.warm_highlights = 0.0
	marker.color = Color("#ffb32e")
	display.apply_settings(values)
	await _frames(display, 2)
	var original_yellow := _sample(probe.get_texture(), highlight_position)
	values.warm_highlights = 0.85
	display.apply_settings(values)
	await _frames(display, 2)
	var bright_yellow := _sample(probe.get_texture(), highlight_position)
	check(bright_yellow.g > original_yellow.g + 0.12
		and bright_yellow.g > bright_yellow.b + 0.3,
		"SDR yellow highlights gain brightness while retaining their golden saturation")
	marker.color = Color(1.0, 0.65, 0.25)
	values.glow_enabled = false
	values.curvature_enabled = true
	values.curvature = 1.0
	values.curvature_x = 0.12
	values.curvature_y = 0.06
	values.edge_stretch = 0.02
	values.overscan = 0.01
	values.alignment_enabled = true
	values.offset_x = 0.02
	values.offset_y = -0.01
	values.scale_x = 1.025
	values.scale_y = 0.975
	values.image_rotation = 1.5
	display.apply_settings(values)
	await _frames(display, 2)
	var target := marker.position + marker.size * 0.5
	var pointer := target / CRTDisplay.CONTENT_SIZE * display.size
	for i in range(32):
		pointer += (target - display.display_to_content(pointer)) / CRTDisplay.CONTENT_SIZE * display.size * 0.65
	check(_sample(probe.get_texture(), pointer / display.size * CRTDisplay.CONTENT_SIZE).r > 0.95,
		"CPU pointer remapping matches GL curvature, stretching, overscan, offsets, scaling and rotation")
	values.persistence_enabled = true
	display.apply_settings(values)
	await _frames(display, 2)
	display.set_screen("settings")
	await _frames(display, 1)
	check(not display._history_valid and not display.history_enabled,
		"settings bypass temporal rendering and invalidate history")
	check(_sample(probe.get_texture(), marker.position + marker.size * 0.5).r > 0.95,
		"unfiltered settings bypass phosphor brightness and glass processing")
	root.size = Vector2i(960, 600)
	await _frames(display, 3)
	check(display.source.size == Vector2i(display.size)
		and display.buffers[0].size == Vector2i(display.size) / 2,
		"GL render targets follow a resized window")
	marker.queue_free()
	black.queue_free()
	game.show()
	game.ui.show()
	values = _display_defaults()
	display.apply_settings(values)
	game.ui.crt_settings_view(values, 3)
	await _frames(display, 3)
	check(root.get_texture().get_image().save_png("res://build/qa/crt-settings.png") == OK,
		"capture readable, unfiltered calibration controls")
	game.ui.settings_view(values)
	await _frames(display, 3)
	check(game.ui.buttons.back().get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 50.0,
		"basic settings keeps its Back button above the footer after resizing")
	check(root.get_texture().get_image().save_png("res://build/qa/crt-preferences.png") == OK,
		"capture the scrollable preferences screen")
	game.ui.audio_settings_view(FlightProgress.default_settings(), 0)
	await _frames(display, 3)
	check(not display.effects_enabled and root.get_texture().get_image().save_png("res://build/qa/arcade-audio.png") == OK,
		"audio calibration renders as a readable, unfiltered menu")
	history = null
	flight_history = null
	probe.queue_free()
	display.queue_free()
	watchdog.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	print("CRT render results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
