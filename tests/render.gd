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
		if is_instance_valid(_title_art):
			_title_art.hide()
		draw_rect(Rect2(0, 0, 1440, 900), INK)
		match presentation_draw:
			"depth-background":
				FlightDepth.draw_background(self, camera_center, progress.data.settings, AMBER, true)
			"depth-obstacles":
				_draw_wall(Rect2(300, 260, 70, 340), ORANGE)
				_draw_asteroid(Vector2(950, 420), 90.0, ORANGE, 17)
			"depth-baseline":
				var colors := _art_colors(ORANGE)
				colors.ink = palette.color("#27180f")
				VectorArt.girder(self, Rect2(300, 260, 70, 340), colors)
				VectorArt.asteroid(self, Vector2(950, 420), 90.0, _art_colors(ORANGE), 17, visual_time)
			"stars": _draw_stars()
			"world": _draw_world()
			"popups": _draw_popups()
			"marks": _draw_ground_marks()
			"roadster":
				VectorArt.roadster(self, Vector2(300, 300), 0.0, 1.0, _art_colors(),
					{"beams": test_beams})
			"roadster-bank":
				draw_set_transform(Vector2(0, -98000))
				for index in range(48):
					var bank := lerpf(0.0151, VectorArt.MAX_BANK, float(index) / 47.0)
					for side: int in [-1, 1]:
						VectorArt.roadster(self, Vector2(90 + (index % 12) * 110,
							98110 + floori(index / 12.0) * 200 + side * 40),
							index * 0.13, 1.45, _art_colors(), {"bank": bank * side})

	func _lose_focus() -> void:
		# Desktop focus must not replace a scene staged by the rendering harness.
		pass

	func _close_cabinet() -> void:
		push_error("CRT rendering window closed before checks finished.")
		get_tree().quit(1)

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
			if (label as Label).is_visible_in_tree() and not str(label.name).begins_with("NewsTicker"):
				fits = fits and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(
					(label as Label).get_global_rect())
		check(fits, "%s story text stays inside the viewport at %s" % [stage, viewport_size])
	root.size = original_size
	await _frames(display, 2)

func _story_frame(display: CRTDisplay, startup: FlightStartup, until: float, name: String, stage: String) -> void:
	startup._process(maxf(0.0, until - startup._elapsed))
	await _frames(display, 3)
	await _check_story_layout(display, startup, stage)
	check(root.get_texture().get_image().save_png("res://build/qa/opening/%s.png" % name) == OK,
		"capture the opening: " + stage)

func _space_region(display: CRTDisplay) -> PackedByteArray:
	# Empty sky between the counter, the roadster, and Earth.
	return display.source.get_texture().get_image().get_region(Rect2i(400, 180, 400, 260)).get_data()

func _test_opening_story(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa/opening")
	game._on_action("replay_intro", 0)
	var startup := game.ui.root.get_child(0) as FlightStartup
	startup.set_process(false)
	await _frames(display, 4)
	check(startup.cutscene == FlightStartup.Scene.LAUNCH_NEWS and startup.skip_hint.visible
		and startup.skip_hint.text.contains("HOLD ESC"),
		"the opening renders straight into the launch broadcast with its controls")
	await _story_frame(display, startup, FlightStartup.LAUNCH_CAPTION_TIMES[1] + 0.6, "01-launch-broadcast", "launch broadcast")
	var anchor := startup.find_child("NewsAnchor", true, false) as TextureRect
	var inset := startup.find_child("NewsInset", true, false) as PanelContainer
	var strip := startup.find_child("NewsLowerThird", true, false) as PanelContainer
	var logo := startup.find_child("NewsLogo", true, false) as TextureRect
	var ticker_window := startup.find_child("TickerWindow", true, false) as Control
	var badge := startup.find_child("NewsBadge", true, false) as Control
	check(anchor.get_global_rect().encloses(inset.get_global_rect())
		and inset.position.x > anchor.size.x * 0.5 and inset.position.y < anchor.size.y * 0.15,
		"the roadster is inset in the right side of the broadcast")
	check(strip.get_global_rect().encloses(logo.get_global_rect())
		and strip.get_global_rect().encloses(ticker_window.get_global_rect())
		and logo.get_global_rect().end.x < ticker_window.get_global_rect().position.x,
		"the logo sits to the left of the clipped ticker along the bottom of the broadcast")
	check(anchor.get_global_rect().encloses(badge.get_global_rect())
		and not badge.get_global_rect().intersects(inset.get_global_rect()),
		"the 2018 broadcast label sits inside the picture, clear of the inset")
	var picture_bottom := strip.get_global_rect().end.y
	for caption: Control in startup.captions:
		check(caption.get_global_rect().position.y >= picture_bottom
			and _has_color(display.source.get_texture(), caption.get_global_rect(), startup.TEXT),
			"the broadcast caption reads below the picture: " + (caption as RichTextLabel).get_parsed_text())
	_play_until(startup, FlightStartup.Scene.ADRIFT)
	await _story_frame(display, startup, 0.4, "02-adrift-cut", "cut to the roadster")
	var sky := _space_region(display)
	var car_rect := startup.adrift_car.get_global_rect()
	check(startup.adrift_car.flip_h, "the drifting roadster faces away from Earth")
	check(car_rect.size.x <= 240.0 and car_rect.get_area() < CRTDisplay.CONTENT_SIZE.x * CRTDisplay.CONTENT_SIZE.y * 0.05
		and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(car_rect),
		"the roadster is small against substantial empty space")
	check(_has_color(display.source.get_texture(), Rect2(40, 520, 460, 360), startup.INK.lerp(startup.AMBER, 0.55), 0.1),
		"Earth's limb glows in the lower left")
	check(_has_color(display.source.get_texture(), Rect2(105, 630, 90, 100), startup.AMBER * Color(0.52, 0.52, 0.52), 0.08),
		"Earth has visible continental detail inside its limb")
	await _story_frame(display, startup, FlightStartup.STATIC_END + 0.4, "03-adrift-quiet", "quiet before the counter")
	check(sky != _space_region(display), "the starfield drifts with parallax")
	await _story_frame(display, startup, FlightStartup.COUNTER_TIME + FlightStartup.COUNTER_ROLL + 0.4, "04-adrift-counter", "years adrift")
	var counter := startup.find_child("AdriftCounter", true, false) as Control
	check(not counter.get_global_rect().intersects(car_rect)
		and _has_color(display.source.get_texture(), startup.adrift_label.get_global_rect(), startup.TEXT),
		"the time-adrift counter reads clearly away from the roadster")
	await _story_frame(display, startup, FlightStartup.DASHBOARD_TIMES[1] + 1.5, "05-adrift-dashboard", "destination not set")
	var dashboard_rect := startup.dashboard.get_global_rect()
	check(not dashboard_rect.intersects(startup.adrift_car.get_global_rect())
		and not dashboard_rect.intersects(counter.get_global_rect())
		and _has_color(display.source.get_texture(), startup.dashboard_lines[1].get_global_rect(), startup.TEXT),
		"the dim dashboard is readable without covering the roadster")
	startup.reduced_motion = true
	startup._process(0.1)
	await _frames(display, 2)
	var frozen := _space_region(display)
	startup._process(1.0)
	check(startup.cutscene == FlightStartup.Scene.ADRIFT, "the reduced-motion probe stays within the shot")
	await _frames(display, 2)
	check(frozen == _space_region(display), "Reduced Motion freezes the drifting shot")
	startup.reduced_motion = false
	_play_until(startup, FlightStartup.Scene.RETURN_NEWS)
	await _story_frame(display, startup, 0.45, "06-signal", "incoming signal")
	check(startup.find_child("SignalStatic", true, false).visible, "static covers the picture before it resolves")
	await _story_frame(display, startup, FlightStartup.RETURN_CAPTION_TIMES[1] + 0.4, "07-existing-owners", "existing owners")
	await _story_frame(display, startup, FlightStartup.RETURN_CAPTION_TIMES[1] + FlightStartup.OWNERS_BEAT + 1.0, "08-years-later", "years later broadcast")
	var label := startup.find_child("NewsBadgeText", true, false) as Label
	check(label.text == "YEARS LATER" and label.is_visible_in_tree(), "the second report is labelled YEARS LATER")
	_play_until(startup, FlightStartup.Scene.ELIGIBLE)
	await _story_frame(display, startup, 0.6, "09-nothing-yet", "nothing has changed")
	var dim := display.source.get_texture().get_image().get_region(Rect2i(dashboard_rect)).get_data()
	await _story_frame(display, startup, FlightStartup.ELIGIBLE_TIME + 1.0, "10-eligible", "vehicle eligible")
	check(dim != display.source.get_texture().get_image().get_region(Rect2i(dashboard_rect)).get_data()
		and _has_color(display.source.get_texture(), startup.dashboard_lines[0].get_global_rect(), startup.AMBER),
		"the dashboard illuminates warmly for the eligibility notice")
	_play_until(startup, FlightStartup.Scene.UPDATE)
	await _story_frame(display, startup, 2.4, "11-update", "rocket upgrade installing")
	await _story_frame(display, startup, FlightStartup.THRUSTERS_TIME + 0.6, "12-thrusters", "thrusters online")
	await _story_frame(display, startup, FlightStartup.BRAKES_TIME + 1.2, "13-brakes", "brakes not supported")
	_play_until(startup, FlightStartup.Scene.TERMINAL)
	await _story_frame(display, startup, FlightStartup.MISSION_TIMES[1] + 0.8, "14-come-home", "come home")
	check((startup.find_child("HomeMessage", true, false) as Label).modulate.a == 0.0,
		"Come home holds the screen before the obligation")
	await _story_frame(display, startup, FlightStartup.MISSION_READY - 0.05, "15-mission", "the mission")
	startup._process(0.1)
	await _frames(display, 3)
	check(startup.editing_identity() and not startup.skip_hint.visible
		and startup.identity_prompt.inline_entry and is_instance_valid(startup.identity_prompt.security_notice),
		"the mission hands over to inline username entry with its explanation")
	await _check_story_layout(display, startup, "username explanation dialog")
	check(root.get_texture().get_image().save_png("res://build/qa/opening/16-avatar-notice.png") == OK,
		"capture the username explanation")
	startup.identity_prompt._dismiss_security_notice()
	await _frames(display, 3)
	check(startup.identity_prompt.username.has_focus(), "the username field receives keyboard focus")
	check(root.get_texture().get_image().save_png("res://build/qa/opening/17-username.png") == OK,
		"capture username entry below the mission")
	startup.identity_prompt._guest()
	await _story_frame(display, startup, startup._elapsed + 4.0, "18-reply", "Starman's reply")
	check(startup.skip_hint.visible and startup.cutscene == FlightStartup.Scene.TERMINAL,
		"the reply holds before the story hands over")
	startup._process(FlightStartup.REPLY_HOLD)
	await _frames(display, 3)
	check(game.screens.back() == "title", "story replay returns to its menu on its own")

func _play_until(startup: FlightStartup, scene: int) -> void:
	for i in range(1000):
		if startup.cutscene == scene:
			return
		startup._process(0.05)

func _test_inline_installer(display: CRTDisplay, game: Node) -> void:
	game._on_action("replay_intro", 0)
	var startup := game.ui.root.get_child(0) as FlightStartup
	startup.set_process(false)
	startup.cutscene = FlightStartup.Scene.TERMINAL
	startup._show_cutscene()
	startup._process(FlightStartup.MISSION_TIMES[2] + 0.5)
	await _frames(display, 3)
	check(not startup.editing_identity()
		and (startup.find_child("HomeMessage", true, false) as Label).modulate.a == 1.0,
		"the whole mission is readable before a reply is requested")
	startup._process(FlightStartup.MISSION_READY - startup._elapsed)
	await _frames(display, 3)
	var prompt := startup.identity_prompt
	check(prompt != null and prompt.inline_entry and is_instance_valid(prompt.security_notice),
		"the mission message opens an inline reply field with its explanation dialog")
	var slot := startup.find_child("InstallationIdentity", true, false) as VBoxContainer
	check(slot.is_ancestor_of(prompt) and prompt.security_notice.get_parent() == startup,
		"reply entry belongs to the terminal while the explanation dialog covers the whole screen")
	check(root.get_texture().get_image().save_png("res://build/qa/installer-reply-notice.png") == OK,
		"capture the explanation dialog above the reply field")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	escape.pressed = false
	root.push_input(escape, true)
	await _frames(display, 3)
	check(prompt.username.has_focus() and not is_instance_valid(prompt.security_notice),
		"Escape dismisses only the dialog and focuses inline reply entry")
	var mission_body := startup.find_child("HomeMessage", true, false) as Label
	check(mission_body.get_global_rect().end.y < prompt.username.get_global_rect().position.y,
		"the username field sits below the last paragraph of the mission")
	await _check_story_layout(display, startup, "inline username below the mission")
	check(root.get_texture().get_image().save_png("res://build/qa/installer-inline-empty.png") == OK,
		"capture the inline reply field below the mission")
	for character: String in "@OrbitPilot":
		var key := InputEventKey.new()
		key.keycode = KEY_AT if character == "@" else character.to_upper().unicode_at(0)
		key.unicode = character.unicode_at(0)
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
	await _frames(display, 2)
	check(prompt.username.text == "OrbitPilot" and startup.editing_identity(),
		"native GUI text events normalize a redundant @ without skipping the story")
	prompt.username.caret_column = 5
	var arrow := InputEventKey.new()
	arrow.physical_keycode = KEY_LEFT
	arrow.keycode = KEY_LEFT
	arrow.pressed = true
	root.push_input(arrow, true)
	arrow.pressed = false
	root.push_input(arrow, true)
	check(prompt.username.caret_column == 4 and startup.editing_identity(),
		"left arrow edits the username caret instead of navigating the story")
	check(root.get_texture().get_image().save_png("res://build/qa/installer-inline-entered.png") == OK,
		"capture the typed GitHub username within the terminal")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter, true)
	enter.echo = true
	root.push_input(enter, true)
	enter.echo = false
	enter.pressed = false
	root.push_input(enter, true)
	await _frames(display, 3)
	check(startup.identity_confirmed and startup.terminal_prompt.text == "OrbitPilot@roadsterv1:~$"
		and startup.cutscene == FlightStartup.Scene.TERMINAL,
		"Enter updates the shell prompt once without advancing the completed installation")
	startup._process(1.0)
	await _frames(display, 2)
	check(startup.reply_sender.text == "Message from @OrbitPilot:" and startup.reply_text.visible_characters > 0
		and startup.reply_text.visible_characters < startup.reply_text.text.length(),
		"the entered user's reply types progressively into the terminal")
	check(root.get_texture().get_image().save_png("res://build/qa/installer-reply-typing.png") == OK,
		"capture the partially typed user reply")
	startup._process(5.0)
	await _frames(display, 2)
	check(startup.reply_text.visible_characters == FlightStartup.PILOT_REPLY.length(),
		"the requested user reply finishes typing")
	await _check_story_layout(display, startup, "accepted username and completed reply")
	check(root.get_texture().get_image().save_png("res://build/qa/installer-inline-saved.png") == OK,
		"capture the updated username shell prompt")
	game._on_action("title", 0)

func _test_ending_anchors(display: CRTDisplay, game: Node) -> void:
	for state: int in [ReentryDescent.State.CAUGHT, ReentryDescent.State.WRECKED]:
		game._finale_from_title = true
		game._start_finale()
		var view: FlightReentry = game.finale
		view.set_process(false)
		view.set_physics_process(false)
		view.stage = "outcome"
		view.sim.state = state as ReentryDescent.State
		view._continue_outcome()
		await _frames(display, 3)
		var anchor := view.find_child("NewsAnchor", true, false) as TextureRect
		var landed := state == ReentryDescent.State.CAUGHT
		var name := "happy" if landed else "sad"
		check(anchor.texture.resource_path.ends_with("good-news.png" if landed else "bad-news.png"),
			"the rendered ending uses the %s newscaster" % name)
		var inset := view.find_child("NewsInset", true, false) as PanelContainer
		var strip := view.find_child("NewsLowerThird", true, false) as Control
		var cabinet := view.find_child("BroadcastCabinet", true, false) as PanelContainer
		check(cabinet.get_global_rect() == Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE)
			and (cabinet.get_theme_stylebox("panel") as StyleBoxFlat).border_width_left > 0,
			"the final newsroom fills the screen while retaining the faux TV border")
		check(view.find_children("*", "Button", true, false).is_empty(),
			"the final newsroom has no controls footer")
		check(anchor.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			and not anchor.get_global_rect().intersects(strip.get_global_rect()),
			"the full news image is shown above the ticker without cropping or overlap")
		check(inset.get_global_rect().end.x < anchor.get_global_rect().get_center().x,
			"the finale inset stays on the left so the newscaster's expression is visible")
		check(view._broadcast.headline == (FlightReentry.RETURN_HEADLINE if landed else FlightReentry.CRASH_HEADLINE),
			"the rendered news headline matches the landing outcome")
		await _check_story_layout(display, view, "ending anchor " + name)
		check(root.get_texture().get_image().save_png("res://build/qa/ending-anchor-%s.png" % name) == OK,
			"capture the %s ending newscaster in context" % name)
		var ticker := view.find_child("NewsTicker", true, false) as Label
		var window := ticker.get_parent() as Control
		var face := ticker.get_theme_font("font")
		var font_size := ticker.get_theme_font_size("font_size")
		var prefix := view._broadcast.headline + "   |   "
		var prefix_width := face.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var stocks_width := face.get_string_size(view._broadcast.ticker_followup, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var seconds := (prefix_width - maxf(0.0, (window.size.x - stocks_width) / 2.0)) / FlightBroadcast.TICKER_SPEED
		view.advance(seconds)
		await _frames(display, 2)
		check(seconds > 0.0 and seconds < FlightReentry.BROADCAST_SECONDS
			and stocks_width <= window.size.x and ticker.position.x + prefix_width >= -1.0
			and ticker.position.x + prefix_width + stocks_width <= window.size.x + 1.0,
			"all three stock prices appear together before the ending broadcast finishes")
		check(root.get_texture().get_image().save_png("res://build/qa/ending-stocks-%s.png" % name) == OK,
			"capture the %s outcome stock ticker" % name)
		view.space_changed(true)
		await _frames(display, 2)
		check(game.screens == ["title"], "either ending news can return safely to the title")
	for state: int in [ReentryDescent.State.CAUGHT, ReentryDescent.State.WRECKED]:
		game._finale_from_title = true
		game._start_finale()
		var view: FlightReentry = game.finale
		view.set_process(false)
		view.set_physics_process(false)
		view.reduced_motion = true
		view.stage = "outcome"
		view.sim.state = state as ReentryDescent.State
		view._continue_outcome()
		view.advance(FlightReentry.BROADCAST_SECONDS / 2.0)
		await _frames(display, 3)
		var ticker := view.find_child("NewsTicker", true, false) as Label
		var window := ticker.get_parent() as Control
		var width := ticker.get_theme_font("font").get_string_size(ticker.text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, ticker.get_theme_font_size("font_size")).x
		check(ticker.text == view._broadcast.ticker_followup and ticker.position.x == 0.0 and width <= window.size.x,
			"reduced-motion ending shows all stock prices without scrolling or clipping")
		var name := "happy" if state == ReentryDescent.State.CAUGHT else "sad"
		check(root.get_texture().get_image().save_png("res://build/qa/ending-stocks-static-%s.png" % name) == OK,
			"capture the stationary %s stock ticker" % name)
		view.space_changed(true)
		await _frames(display, 2)
	game._on_action("credits", 0)
	await _frames(display, 3)
	await _check_story_layout(display, game.ui.root, "credits with newscaster attribution")
	check(root.get_texture().get_image().save_png("res://build/qa/credits-newscaster.png") == OK,
		"capture the modeling credit")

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

func _test_satellite_support(display: CRTDisplay, game: Node) -> void:
	game._launch(1, false)
	game.transition = 0.0
	var satellite: Vector2 = game.world.level.support_satellite
	game.camera_center = satellite
	game.world.position = satellite + Vector2(110, 0)
	game.world.previous_position = game.world.position
	game.queue_redraw()
	await _frames(display, 3)
	var with_satellite := display.source.get_texture().get_image().get_data()
	game.world.level.erase("support_satellite")
	game.queue_redraw()
	await _frames(display, 2)
	check(with_satellite != display.source.get_texture().get_image().get_data(),
		"the orbitable campaign satellite is visible in the world")
	game.world.level.support_satellite = satellite
	game._feedback({"type": "satellite_support", "position": satellite})
	game._process(0.01)
	await _frames(display, 3)
	var toast: Label = game.ui.toast
	check(toast.text == "STARLEAK SUPPORT / ESTIMATED WAIT: 14 LIGHT-YEARS"
		and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(toast.get_global_rect())
		and toast.get_minimum_size().x <= CRTDisplay.CONTENT_SIZE.x - 320,
		"satellite support reaches the HUD without overflowing")
	check(_has_color(display.source.get_texture(), Rect2(toast.global_position, Vector2(toast.size.x, 35)), game.AMBER),
		"satellite support text is visibly rendered")
	check(root.get_texture().get_image().save_png("res://build/qa/satellite-support.png") == OK,
		"capture satellite support in context")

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

func _test_finale_cutscene_controls(display: CRTDisplay, game: Node) -> void:
	game._finale_from_title = true
	game._start_finale(true)
	var view: FlightReentry = game.finale
	view.set_process(false)
	view.set_physics_process(false)
	view.queue_redraw()
	await _frames(display, 2)
	check(root.get_texture().get_image().save_png("res://build/qa/finale-dock-immediate-hint.png") == OK,
		"capture the finale next/skip hint before playback advances")
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	Input.parse_input_event(space.duplicate())
	await _frames(display, 2)
	check(view.stage == "orbit" and view.clock == 0.0,
		"native engine Space events advance a cinematic immediately")
	space.echo = true
	Input.parse_input_event(space.duplicate())
	await _frames(display, 1)
	check(view.stage == "orbit", "native Space repeats cannot skip another cinematic")
	space.echo = false
	space.pressed = false
	Input.parse_input_event(space.duplicate())
	space.pressed = true
	Input.parse_input_event(space.duplicate())
	await _frames(display, 1)
	view.stage = "outcome"
	view.sim.state = ReentryDescent.State.CAUGHT
	space.pressed = false
	Input.parse_input_event(space.duplicate())
	space.pressed = true
	Input.parse_input_event(space.duplicate())
	await _frames(display, 2)
	check(view.stage == "broadcast" and view.find_children("*", "Button", true, false).is_empty(),
		"closing broadcast renders without control buttons")
	await _check_story_layout(display, view, "full-screen return broadcast")
	check(root.get_texture().get_image().save_png("res://build/qa/return-broadcast-fullscreen.png") == OK,
		"capture the return broadcast without controls")
	view.advance(FlightReentry.BROADCAST_SECONDS)
	await _frames(display, 2)
	check(view.stage == "theme_notice" and view.find_child("ThemeNoticeOK", true, false).is_visible_in_tree(),
		"new themes are announced only after the broadcast")
	await _check_story_layout(display, view, "finale theme notice")
	check(root.get_texture().get_image().save_png("res://build/qa/finale-theme-notice.png") == OK,
		"capture the post-news theme notice")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape.duplicate())
	await _frames(display, 1)
	view.advance(0.3)
	escape.pressed = false
	Input.parse_input_event(escape.duplicate())
	await _frames(display, 1)
	view.advance(0.7)
	check(game.screens.back() == "finale", "native Escape release cancels a partial skip")
	escape.pressed = true
	Input.parse_input_event(escape.duplicate())
	await _frames(display, 1)
	view.advance(FlightReentry.SKIP_HOLD)
	escape.pressed = false
	Input.parse_input_event(escape.duplicate())
	await _frames(display, 2)
	check(game.screens == ["title"], "native Escape hold safely finishes the cutscene sequence")
	game._finale_from_title = true
	game._start_finale(true)
	view = game.finale
	view.set_process(false)
	view.set_physics_process(false)
	view.stage = "outcome"
	view.sim.state = ReentryDescent.State.WRECKED
	view._continue_outcome()
	await _frames(display, 3)
	check(view.stage == "broadcast" and view._broadcast.palette.id == game.progress.data.settings.color_scheme,
		"the crash broadcast precedes its unlock notice in the selected theme")
	view.advance(FlightReentry.BROADCAST_SECONDS)
	await _frames(display, 2)
	var ok := view.find_child("ThemeNoticeOK", true, false) as Button
	_click_menu_point(display, ok.get_global_rect().get_center())
	await _frames(display, 2)
	check(game.screens == ["title"] and display.settings.color_scheme == game.progress.data.settings.color_scheme,
		"a GUI click on the post-news notice returns to the title in the selected theme")

func _test_loader_percentage(display: CRTDisplay) -> void:
	var loader := (load("res://scenes/loader.tscn") as PackedScene).instantiate() as BootLoader
	loader.switch_scene = false
	root.add_child(loader)
	loader.set_process(false)
	loader.loaded_scene = load(BootLoader.TARGET) as PackedScene
	loader.shown = 0.5
	loader._process(0.0)
	await _frames(display, 2)
	var percentage := loader.get_node("LoadingPercentage") as Label
	var bounds := percentage.get_global_rect()
	check(percentage.is_visible_in_tree() and percentage.text == "50%"
		and bounds.position.y > BootLoader.TRACK_Y
		and absf(bounds.get_center().x - loader.get_viewport_rect().size.x * 0.5) <= 1.0,
		"loading percentage is centered below the roadster")
	check(root.get_texture().get_image().save_png("res://build/qa/loading-percent.png") == OK,
		"capture the loading roadster and percentage")
	loader.shown = 1.0
	loader._process(0.0)
	check(percentage.text == "100%", "the completed loader visibly displays 100%")
	loader.free()

func _test_gameplay_hints(display: CRTDisplay, game: Node) -> void:
	game._launch(0, false)
	game.transition = 0.0
	game.queue_redraw()
	await _frames(display, 3)
	var instructions := game.ui.root.find_child("FirstFlightInstructions", true, false) as Label
	check(instructions != null and instructions.is_visible_in_tree()
		and instructions.get_global_rect().get_center().distance_to(Vector2(CRTDisplay.CONTENT_SIZE) * 0.5) <= 1.0,
		"first flight centers a short controls note over the action")
	check(game.ui.tutorial == null and game.ui.controls_skip == null
		and game.ui.thrust_left == null and game.ui.thrust_right == null,
		"flight intro omits long coaching copy and bottom key prompts")
	check(root.get_texture().get_image().save_png("res://build/qa/first-flight-instructions.png") == OK,
		"capture the brief centered first-flight instruction")

func _test_all_stars_ghost(display: CRTDisplay, game: Node) -> void:
	game.progress.data.records["0"] = {
		"layout_revision": Campaign.LAYOUT_REVISION,
		"ghost": [[0.0, 400.0, 450.0, 0.0], [1.0, 500.0, 450.0, 0.0], [2.0, 600.0, 450.0, 0.0]],
	}
	game.progress.data.pilot_bests = {game.progress.pilot_key(): {"0": {"time": 2.0, "all_stars_time": 2.0,
		"layout_revision": Campaign.LAYOUT_REVISION,
		"all_stars_ghost": [[0.0, 800.0, 450.0, 0.0], [1.0, 900.0, 450.0, 0.0], [2.0, 1000.0, 450.0, 0.0]]}}}
	game.progress.data.settings.ghost = false
	game._launch(0, false)
	check(game.best_ghost == game.progress.pilot_record(0).all_stars_ghost,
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

func _test_roadster_bank_render(display: CRTDisplay, game: Node) -> void:
	game._launch(0, false)
	game.transition = 0.0
	game.ui.root.hide()
	game.presentation_draw = "roadster-bank"
	game.queue_redraw()
	await _frames(display, 3)
	check(_has_color(display.source.get_texture(), Rect2(40, 30, 1320, 830), game.PHOSPHOR),
		"both banking directions render at large flight coordinates")
	check(root.get_texture().get_image().save_png("res://build/qa/roadster-bank.png") == OK,
		"capture the banking sweep without polygon triangulation errors")
	game.presentation_draw = ""
	game.ui.root.show()

func _test_depth_render(display: CRTDisplay, game: Node) -> void:
	game._launch(0, false, 7)
	game.transition = 0.0
	game.visual_time = 5.0
	game.camera_center = Vector2(720, 450)
	game.progress.data.settings = _display_defaults()
	game.ui.root.hide()
	game.presentation_draw = "depth-baseline"
	game.queue_redraw()
	await _frames(display, 2)
	var original := display.source.get_texture().get_image().get_data()
	game.presentation_draw = "depth-obstacles"
	game.queue_redraw()
	await _frames(display, 2)
	check(display.source.get_texture().get_image().get_data() == original,
		"all depth switches off preserve the existing obstacle pixels exactly")
	check(display.source.get_texture().get_image().save_png("res://build/qa/depth-obstacles-off.png") == OK,
		"capture baseline obstacle depth")
	var boundary := _sample(display.source.get_texture(), Vector2(300, 400))
	for key: String in ["extruded_girders", "obstacle_relief"]:
		game.progress.data.settings[key] = true
		game.queue_redraw()
		await _frames(display, 2)
		check(display.source.get_texture().get_image().get_data() != original,
			key + " produces visible obstacle depth")
		check(_sample(display.source.get_texture(), Vector2(300, 400)).is_equal_approx(boundary),
			key + " preserves the bright front collision edge")
		check(display.source.get_texture().get_image().save_png("res://build/qa/depth-%s.png" % key) == OK,
			"capture " + key)
		game.progress.data.settings[key] = false
		game.queue_redraw()
		await _frames(display, 2)
		check(display.source.get_texture().get_image().get_data() == original,
			"disabling " + key + " restores original pixels")
	game.presentation_draw = "depth-background"
	game.queue_redraw()
	await _frames(display, 2)
	var empty := display.source.get_texture().get_image().get_data()
	for key: String in ["distant_structures", "space_haze"]:
		game.progress.data.settings[key] = true
		game.queue_redraw()
		await _frames(display, 2)
		var moving := display.source.get_texture().get_image().get_data()
		check(moving != empty, key + " adds visible background layers")
		check(display.source.get_texture().get_image().save_png("res://build/qa/depth-%s.png" % key) == OK,
			"capture " + key)
		game.camera_center += Vector2(300, 200)
		game.queue_redraw()
		await _frames(display, 2)
		check(display.source.get_texture().get_image().get_data() != moving,
			key + " moves with camera parallax")
		game.progress.data.settings.reduced_motion = true
		game.queue_redraw()
		await _frames(display, 2)
		var still := display.source.get_texture().get_image().get_data()
		game.camera_center += Vector2(300, 200)
		game.queue_redraw()
		await _frames(display, 2)
		check(display.source.get_texture().get_image().get_data() == still,
			key + " stays static under Reduced Motion")
		game.progress.data.settings.contrast = true
		game.queue_redraw()
		await _frames(display, 2)
		check(display.source.get_texture().get_image().get_data() == empty,
			"High Contrast hides " + key)
		game.progress.data.settings[key] = false
		game.progress.data.settings.reduced_motion = false
		game.progress.data.settings.contrast = false
	game.presentation_draw = ""
	game.progress.data.settings = _display_defaults()
	for key: String in FlightDepth.OPTIONS:
		game.progress.data.settings[key] = true
	game._launch(2, false, 7)
	game.transition = 0.0
	game.world.position = Vector2(1300, 1000)
	game.world.previous_position = game.world.position
	game.world.angle = 0.4
	game.world.turning = 1
	game.world.thrusting = true
	game.camera_focus = game.world.position
	game.depth.ignition(game.world.angle, game.progress.data.settings)
	game._update_camera(0.03)
	game.ui.root.show()
	game.queue_redraw()
	await _frames(display, 3)
	check(root.get_texture().get_image().save_png("res://build/qa/depth-all-effects.png") == OK,
		"capture all six effects with the upright flight HUD")
	var room: Dictionary = game.world.level.duplicate(true)
	room.bounds = Rect2(0, 0, 7000, 5000)
	room.start = Vector2(3200, 2500)
	room.exit = Vector2(6500, 4600)
	for key: String in ["walls", "circles", "movers", "gravity", "hazards", "shutters"]:
		room[key] = []
	room.stars = [Vector2(6000, 4000), Vector2(6200, 4200), Vector2(6400, 4400)]
	game.world.reset(room, false, false, 7)
	game.camera_focus = game.world.position
	game._snap_camera()
	game._show_flight_hud()
	game._physics_process(1.0 / 120.0)
	var plain := FlightWorld.new()
	plain.reset(room, false, false, 7)
	for phase: Array in [[60, true, true], [24, false, true], [24, false, false], [12, true, false], [12, true, true]]:
		game._key_changed(0, phase[1])
		game._key_changed(1, phase[2])
		for frame in range(phase[0]):
			for tick in range(2):
				game._physics_process(1.0 / 120.0)
				plain.step(1.0 / 120.0, phase[1], phase[2])
			game._process(1.0 / 60.0)
			await _frames(display, 1)
		check(game.world.position == plain.position and game.world.velocity == plain.velocity
			and game.world.angle == plain.angle and game.world.fuel == plain.fuel,
			"rendered two-key replay preserves the baseline flight during each input phase")
		if phase[1] != phase[2]:
			check(signf(game.depth.roll) == (-1.0 if phase[1] else 1.0),
				"rendered camera lean follows the steering direction")
		elif not phase[1]:
			check(absf(game.depth.roll) < 0.0002, "rendered camera settles upright while coasting")
	check(root.get_texture().get_image().save_png("res://build/qa/depth-movement-replay.png") == OK,
		"capture the completed real-time movement replay")
	game._on_action("pause", 0)
	game._on_action("settings", 0)
	game._on_action("settings_category", FlightInterface.SettingsCategory.CAMERA)
	var original_size := root.size
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		for i in range(FlightDepth.OPTIONS.size()):
			game.ui.focus_setting("depth_setting", i)
			await _frames(display, 3)
			var button: Button = game.ui.buttons[game.ui.selected]
			var scroll := button.get_parent().get_parent() as ScrollContainer
			check(scroll.get_global_rect().encloses(button.get_global_rect()) and button.has_focus(),
				"camera/depth option %d scrolls into keyboard focus at %s" % [i, viewport_size])
		game.ui.focus_option(game.ui.buttons.size() - 1)
		await _frames(display, 2)
		check(Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(game.ui.buttons[-1].get_global_rect()),
			"Settings Back stays visible at %s" % viewport_size)
	check(root.get_texture().get_image().save_png("res://build/qa/depth-settings.png") == OK,
		"capture the six independent settings")
	root.size = original_size
	game.progress.data.settings = _display_defaults()
	game._on_action("title", 0)
	await _frames(display, 2)
	check(not _has_color(display.source.get_texture(), Rect2(64, 26, 180, 20), game.AMBER),
		"title no longer draws the top-left SH / FLIGHT SYSTEMS mark")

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
		for stage: FlightStartup.Scene in [FlightStartup.Scene.LAUNCH_NEWS, FlightStartup.Scene.ADRIFT,
				FlightStartup.Scene.RETURN_NEWS, FlightStartup.Scene.ELIGIBLE, FlightStartup.Scene.UPDATE]:
			startup.cutscene = stage
			startup._show_cutscene()
			startup._process(2.5)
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
		"returning to Default Amber restores its title artwork and menu pixel-for-pixel")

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
		game.ui.settings_view(game.progress.data.settings, FlightInterface.SettingsCategory.DISPLAY)
		await _frames(display, 2)
		game.ui.focus_setting("setting", FlightInterface.SETTING_KEYS.find("color_scheme"))
		await _frames(display, 2)
		var palette := FlightPalette.new(id)
		var scheme_button: Button = game.ui.buttons[game.ui.selected]
		check(not display.effects_enabled and not display._history_valid
			and scheme_button.accessibility_name.contains(str(FlightPalette.SCHEMES[id][0]).to_upper())
			and _has_color(display.source.get_texture(), scheme_button.get_global_rect(), game.ui.TEXT),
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
	Campaign.set_par_time(level, 60.0)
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
	check(game.ui.tutorial == null and game.ui.controls_skip == null,
		"campaign encounter briefings do not cover the flight view")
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

func _test_settings_layout(display: CRTDisplay, game: Node, tabs_only := false) -> void:
	var original_size := root.size
	game._on_action("settings", 0)
	for viewport_size: Vector2i in [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1280, 800),
			Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		root.size = viewport_size
		for category in range(FlightInterface.SETTINGS_CATEGORIES.size()):
			game._on_action("settings_category", category)
			await _check_settings_rows(display, game, "category %d at %s" % [category, viewport_size])
			if viewport_size == Vector2i(1280, 800):
				check(root.get_texture().get_image().save_png("res://build/qa/settings-category-%d.png" % category) == OK,
					"capture settings category %d" % category)
			if category == FlightInterface.SettingsCategory.CONTROLS:
				await _check_controls_alert(display, game, viewport_size)
		game._on_action("settings_category", FlightInterface.SettingsCategory.AUDIO)
		game._on_action("audio", 0)
		for page: int in [0, 1, 2, 3]:
			game._on_action("audio_page", page)
			await _check_settings_rows(display, game, "audio page %d at %s" % [page, viewport_size])
			if viewport_size == Vector2i(1280, 800):
				check(root.get_texture().get_image().save_png("res://build/qa/settings-audio-%d.png" % page) == OK,
					"capture audio page %d" % page)
		game._on_action("settings_category", FlightInterface.SettingsCategory.DISPLAY)
		game._on_action("crt", 0)
		for page in range(CRTProfile.PAGES.size()):
			game._on_action("crt_page", page)
			await _check_settings_rows(display, game, "CRT page %d at %s" % [page, viewport_size])
			if viewport_size == Vector2i(1280, 800) and page == 0:
				check(root.get_texture().get_image().save_png("res://build/qa/settings-crt.png") == OK,
					"capture named CRT calibration tabs")
		game._on_action("settings_category", FlightInterface.SettingsCategory.AUDIO)
	game._on_action("back", 0)
	if tabs_only:
		root.size = original_size
		await _frames(display, 2)
		return
	root.size = Vector2i(1280, 800)
	await _frames(display, 3)
	game._on_action("exit", 0)
	await _frames(display, 3)
	var checkbox: CheckBox = game.ui.skip_exit_confirmation
	check(checkbox != null and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(checkbox.get_global_rect()),
		"the exit checkbox fits in the rendered confirmation")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = checkbox.get_global_rect().get_center() / CRTDisplay.CONTENT_SIZE * display.size
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await _frames(display, 2)
	check(checkbox.button_pressed and game.ui.screen == "exit", "a real GUI mouse click checks Do not ask again without exiting")
	check(root.get_texture().get_image().save_png("res://build/qa/exit-confirmation.png") == OK,
		"capture simple exit choices and the checked preference")
	game._on_action("back", 0)
	await _test_menu_information(display, game)
	root.size = original_size

func _click_menu_point(display: CRTDisplay, point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point / Vector2(CRTDisplay.CONTENT_SIZE) * display.size
	click.global_position = click.position
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)

func _check_controls_alert(display: CRTDisplay, game: Node, viewport_size: Vector2i) -> void:
	var side := 1 if viewport_size in [Vector2i(1280, 720), Vector2i(1920, 1080)] else 0
	var row: Button
	for button: Button in game.ui.buttons:
		if button.get_meta("action", "") == "control_rebind" and button.get_meta("action_value", -1) == side:
			row = button
	check(row != null, "boost %d is clickable at %s" % [side, viewport_size])
	if row == null:
		return
	var audio_tab: Button = game.ui.buttons[FlightInterface.SettingsCategory.AUDIO]
	var audio_position := audio_tab.get_global_rect().get_center()
	_click_menu_point(display, row.get_global_rect().get_center())
	await _frames(display, 2)
	var alert: Control = game.ui.root.find_child("ControlsAlert", true, false)
	check(alert != null and game.screens.back() == "controls_alert",
		"clicking a boost opens the alert at %s" % viewport_size)
	if alert == null:
		return
	var panel := alert.find_child("ControlsAlertPanel", true, false) as Control
	var dismiss: Button = game.ui.buttons[0]
	var bounds := Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE)
	check(panel != null and bounds.encloses(panel.get_global_rect())
		and panel.get_global_rect().encloses(dismiss.get_global_rect()),
		"the alert and dismiss button fit at %s" % viewport_size)
	if viewport_size == Vector2i(1280, 800):
		check(root.get_texture().get_image().save_png("res://build/qa/settings-controls-alert.png") == OK,
			"capture the controls alert")
	_click_menu_point(display, audio_position)
	await _frames(display, 2)
	check(game.screens.back() == "controls_alert", "the alert blocks clicks on settings behind it")
	_click_menu_point(display, dismiss.get_global_rect().get_center())
	await _frames(display, 2)
	check(game.screens.back() == "settings" and game.ui.settings_category == FlightInterface.SettingsCategory.CONTROLS
		and game.ui.buttons[game.ui.selected].get_meta("action", "") == "control_rebind"
		and game.ui.buttons[game.ui.selected].get_meta("action_value", -1) == side,
		"clicking OK returns to the selected boost at %s" % viewport_size)

func _check_settings_rows(display: CRTDisplay, game: Node, context: String) -> void:
	await _frames(display, 3)
	var bounds := Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE)
	check(not display.effects_enabled and bounds.encloses(game.ui.buttons.back().get_global_rect()),
		"unfiltered settings keep Back visible: " + context)
	for i in range(FlightInterface.SETTINGS_CATEGORIES.size()):
		check(bounds.encloses(game.ui.buttons[i].get_global_rect()), "category tab fits: " + context)
	var controls_tab: Button = game.ui.buttons[FlightInterface.SettingsCategory.CONTROLS]
	for i in range(FlightInterface.SETTINGS_CATEGORIES.size() - 1):
		check(game.ui.buttons[i].get_global_rect().end.x <= controls_tab.get_global_rect().position.x,
			"Controls is the rightmost tab: " + context)
	for i in range(game.ui.buttons.size()):
		var button: Button = game.ui.buttons[i]
		if not button.has_meta("setting_key") and button.get_meta("action", "") not in ["audio_page", "control_rebind"]:
			continue
		game.ui.focus_option(i)
		await _frames(display, 2)
		var ancestor := button.get_parent()
		while ancestor != null and not ancestor is ScrollContainer:
			ancestor = ancestor.get_parent()
		if ancestor == null:
			continue
		check(ancestor.get_global_rect().encloses(button.get_global_rect()) and button.has_focus(),
			"focused row scrolls completely into view: " + context)
		for label: Node in button.find_children("*", "Label", true, false):
			check(button.get_global_rect().encloses((label as Label).get_global_rect()),
				"setting label and explanation fit their row: " + context)

func _test_credits_display(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	var original_size := root.size
	game.screens.assign(["title"])
	game.ui.title(game.progress)
	game._on_action("credits", 0)
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var credits := ""
		for node: Node in game.ui.root.find_children("*", "Label", true, false):
			credits += (node as Label).text + "\n"
		var version := display.find_child("BuildVersion", true, false) as Label
		check(credits.contains("Playing GTA6 instead: @ALISTAIRREILLY")
			and not credits.contains("ARROWS / LEFT SHIFT") and game.ui.buttons.size() == 1,
			"credits show the updated credit and Back button without a controls footer at %s" % viewport_size)
		var bounds := Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE)
		check(credits.contains("Casualty by White Bat Audio") and credits.contains("Pondering the Cosmos by Ruskerdax")
			and bounds.encloses(game.ui.buttons[0].get_global_rect()),
			"credits name the music and keep Back on screen at %s" % viewport_size)
		check(version != null and version.is_visible_in_tree() and version.text.begins_with("BUILD ")
			and display.get_global_rect().encloses(version.get_global_rect()),
			"the build revision remains visible inside the credits display at %s" % viewport_size)
		check(root.get_texture().get_image().save_png(
			"res://build/qa/credits-final-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture credits and build revision at %s" % viewport_size)
	root.size = original_size
	game._on_action("back", 0)
	await _frames(display, 2)

func _test_menu_information(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	var original_size := root.size
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var bounds := Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE)
		var previous := Rect2()
		check(game.ui.buttons.size() == 9, "the rendered main menu contains nine options")
		for button: Button in game.ui.buttons:
			check(bounds.encloses(button.get_global_rect())
				and not previous.intersects(button.get_global_rect()),
				"menu option fits without overlap at %s: %s" % [viewport_size, button.text])
			previous = button.get_global_rect()
		check(root.get_texture().get_image().save_png(
			"res://build/qa/menu-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture the eight-option main menu at %s" % viewport_size)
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
		if game.ui.buttons[index].text.ends_with("LEADERBOARDS"):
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

func _test_locked_endless_menus(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	var original_size := root.size
	var was_locked: bool = game.progress.data.all_levels_locked
	game.screens.assign(["title"])
	game.progress.data.all_levels_locked = false
	game.ui.title(game.progress)
	var unlocked_count: int = game.ui.buttons.size()
	game.progress.data.all_levels_locked = true
	game.ui.title(game.progress)
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var fits := true
		var previous := Rect2()
		for button: Button in game.ui.buttons:
			var area := button.get_global_rect()
			fits = fits and not button.text.contains("ENDLESS") \
				and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(area) \
				and not previous.intersects(area)
			previous = area
		check(fits and game.ui.buttons.size() == unlocked_count - 1,
			"locked title removes Endless and keeps its options in bounds at %s" % viewport_size)
		check(root.get_texture().get_image().save_png("res://build/qa/locked-title-%dx%d.png" % [
			viewport_size.x, viewport_size.y]) == OK, "capture locked title at %s" % viewport_size)
	var leaderboard_index := -1
	for index in range(game.ui.buttons.size()):
		if game.ui.buttons[index].get_meta("action", "") == "high_scores":
			leaderboard_index = index
	check(leaderboard_index >= 0, "leaderboards stay available on the locked title")
	if leaderboard_index >= 0:
		game._key_changed(0, false)
		game._key_changed(1, false)
		game.ui.focus_option(leaderboard_index)
		var shift := InputEventKey.new()
		shift.physical_keycode = KEY_SHIFT
		shift.keycode = KEY_SHIFT
		shift.location = KEY_LOCATION_RIGHT
		shift.pressed = true
		root.push_input(shift, true)
		check(game.ui.screen == "attract", "right Shift opens leaderboards while Endless is locked")
		shift.pressed = false
		root.push_input(shift, true)
		var escape := InputEventKey.new()
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape, true)
		check(game.screens == ["title"] and game.ui.selected == leaderboard_index,
			"returning from leaderboards preserves the locked title selection")
	game._on_action("levels", 0)
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var fits := true
		for index in range(game.levels.size()):
			fits = fits and Rect2(65, 155, 1310, 620).encloses(game.ui.buttons[index].get_global_rect())
		check(fits and not game.ui.buttons.any(func(button: Button) -> bool: return button.text.contains("ENDLESS")),
			"locked flight log removes Endless and keeps every flight in bounds at %s" % viewport_size)
		check(root.get_texture().get_image().save_png("res://build/qa/locked-flight-log-%dx%d.png" % [
			viewport_size.x, viewport_size.y]) == OK, "capture locked flight log at %s" % viewport_size)
	game.progress.data.all_levels_locked = was_locked
	game.screens.assign(["title"])
	game.ui.title(game.progress)
	root.size = original_size
	await _frames(display, 2)

func _test_release_polish_render(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	var original_size := root.size
	game.pilot.login = "ReleasePilot"
	game.pilot.eligible = false
	game.ui.title(game.progress)
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		check(game.ui.buttons[-2].text.ends_with("Playing as: @ReleasePilot [change]")
			and game.ui.buttons[-2].get_global_rect().end.y <= game.ui.buttons[-1].global_position.y,
			"username sits just above Exit Game at %s" % viewport_size)
		game._launch(0, false)
		game.queue_redraw()
		await _frames(display, 3)
		var handle := game.ui.root.find_child("PilotHandle", true, false) as Label
		check(handle != null and handle.text == "@ReleasePilot" and handle.global_position.x < 100,
			"unverified username renders at top left at %s" % viewport_size)
		check(game.ui.tutorial == null and game.ui.controls_skip == null
			and game.ui.hud.time.is_visible_in_tree() and game.ui.hud.fuel.is_visible_in_tree(),
			"flight coaching is omitted while key instruments remain at %s" % viewport_size)
		check(root.get_texture().get_image().save_png("res://build/qa/controls-reminder-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture the first-flight reminder at %s" % viewport_size)
		game._on_action("title", 0)
		game.queue_redraw()
	game.ui.credits_view()
	await _frames(display, 3)
	var credits := ""
	var fits := true
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		credits += (label as Label).text + "\n"
		fits = fits and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses((label as Label).get_global_rect())
	check(fits and credits.contains("Playing GTA6 instead: @ALISTAIRREILLY"), "new credit fits the rendered credits screen")
	game.world.state = FlightWorld.State.COMPLETE
	game.world.ticks = 240
	for previous: float in [1.183, 2.342, 2.0]:
		game.ui.results(game.world, {"previous_time": previous, "next_unlocked": true}, false, 0)
		await _frames(display, 3)
		var comparison := game.ui.root.find_child("RunImprovement", true, false) as Label
		check(comparison != null and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(comparison.get_global_rect())
			and game.ui.buttons.back().get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 55,
			"best-time comparison leaves result actions visible for previous %.3f" % previous)
		check(root.get_texture().get_image().save_png("res://build/qa/best-comparison-%.3f.png" % previous) == OK,
			"capture best-time comparison %.3f" % previous)
	var finale: FlightReentry = game.ui.finale_view(123, game.audio)
	finale.set_process(false)
	finale.set_physics_process(false)
	finale.clock = 4.8
	finale.queue_redraw()
	await _frames(display, 3)
	check(root.get_texture().get_image().save_png("res://build/qa/rounded-finale-rocket.png") == OK,
		"capture the rounded finale rocket silhouette")
	root.size = original_size

func _test_endless_retry(display: CRTDisplay, game: Node) -> void:
	game.progress.data.settings.practice = false
	game.progress.data.endless_forward_best = 0
	game._launch(0, true, 1982)
	var start: Vector2 = game.world.position
	game.flight_started = true
	game.input_armed = true
	game.world.points = 1800.5
	game.world.velocity = Vector2(300, 0)
	game.world.level.walls.append(Rect2(start - Vector2(1, 20), Vector2(2, 40)))
	game._physics_process(1.0 / 120.0)
	var score := roundi(game.world.points)
	check(game.world.state == FlightWorld.State.DEAD, "native Endless collision triggers crash feedback")
	game.set_process(true)
	await create_timer(0.7).timeout
	game.set_process(false)
	await _frames(display, 3)
	check(game.screens == ["game"] and game.ui.screen == "game"
		and game.world.state == FlightWorld.State.FLYING and game.world.position == start
		and game.world.points == 0.0 and game.ui.hud.has("score"),
		"real-time crash recovery returns directly to the reset Endless HUD")
	check(game.ui.root.find_child("HighScoreCelebration", true, false) == null
		and game.progress.data.endless_forward_best == score,
		"an Endless personal best is retained without opening a report or celebration overlay")
	check(root.get_texture().get_image().save_png("res://build/qa/endless-auto-retry.png") == OK,
		"capture the restarted Endless flight through the real CRT renderer")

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

func _test_engagement_views(display: CRTDisplay, game: Node) -> void:
	var original_size := root.size
	var original_login: String = game.pilot.login
	game.pilot.login = "PilotName".repeat(3).left(24)
	var bounds := Rect2(Vector2(24, 24), CRTDisplay.CONTENT_SIZE - Vector2(48, 48))
	for viewport_size: Vector2i in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(844, 390)]:
		root.size = viewport_size
		for surface: String in ["title", "results"]:
			game._on_action("title", 0)
			if surface == "results":
				game._launch(0, false)
				game.world.state = FlightWorld.State.COMPLETE
				game.world.stars_taken.fill(true)
				game.world.ticks = 4200
				game.world.points = FlightWorld.campaign_score(game.world.ticks)
				game.world.elapsed = 35.0
				game.world.thrust_activations = 1
				game._feedback({"type": "complete", "position": game.world.position})
			elif surface != "title":
				game._on_action(surface, 0)
			await _frames(display, 4)
			if surface == "title":
				check(game.ui.buttons[-2].text.ends_with("Playing as: @%s [change]" % game.pilot.login)
					and game.ui.buttons[-2].get_global_rect().end.x < CRTDisplay.CONTENT_SIZE.x * 0.53,
					"the longest remembered username fits beside the title artwork at %s" % viewport_size)
			if surface == "results":
				check(game.ui.buttons.size() == 4 and game.ui.buttons[0].text == "NEXT MAP"
					and game.ui.buttons[0].has_focus()
					and game.ui.buttons[0].get_parent().name == "ResultActions",
					"results group four actions with Next Map focused at %s" % viewport_size)
			for node: Node in game.ui.root.find_children("*", "Control", true, false):
				if (node is Label or node is Button or node is LineEdit) and (node as Control).is_visible_in_tree():
					var area := (node as Control).get_global_rect()
					if node is Label and (node as Label).vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
						var height := (node as Label).get_minimum_size().y
						area.position.y = area.end.y - height
						area.size.y = height
					check(bounds.encloses(area),
						"%s control fits at %s: %s %s" % [surface, viewport_size, node.name, area])
			check(game.ui.buttons[game.ui.selected].is_visible_in_tree() and not game.ui.buttons[game.ui.selected].disabled,
				"%s has a visible enabled default action at %s" % [surface, viewport_size])
			check(root.get_texture().get_image().save_png("res://build/qa/engagement-%s-%dx%d.png" % [surface, viewport_size.x, viewport_size.y]) == OK,
				"capture %s at %s" % [surface, viewport_size])
	game.pilot.login = original_login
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
	var mark := prompt.find_child("GitHubMark", true, false) as TextureRect
	var prefix := prompt.find_child("UsernamePrefix", true, false) as Label
	check(mark != null and prefix != null and prefix.text == "@"
		and mark.size.x >= 44.0 and mark.size.y >= 44.0
		and mark.get_global_rect().end.x <= prompt.username.get_global_rect().position.x
		and prompt.username.get_global_rect().encloses(prefix.get_global_rect()),
		"the GitHub mark sits left of the field and the fixed @ is inside it")
	check(prompt.username.get_theme_color("font_selected_color") == game.ui.TEXT
		and prompt.username.get_theme_color("selection_color") == game.palette.background.lerp(game.palette.primary, 0.25)
		and (prompt.username.get_theme_stylebox("focus") as StyleBoxFlat).border_color == game.palette.primary,
		"selected usernames stay bright against a darker themed highlight")
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var fits := true
		for control: Node in prompt.find_children("*", "Control", true, false):
			if (control is Label or control is Button or control is LineEdit) and (control as Control).is_visible_in_tree():
				fits = fits and Rect2(Vector2(32, 32),
					CRTDisplay.CONTENT_SIZE - Vector2(64, 64)).encloses((control as Control).get_global_rect())
		var buttons := prompt.find_children("*", "Button", true, false)
		check(fits and buttons.size() == 2 and (buttons[0] as Button).text == "ENTER"
			and (buttons[1] as Button).text == "PLAY AS GUEST INSTEAD",
			"username entry, Enter, and secondary guest action fit at %s" % viewport_size)
	prompt.username.text = "Pilot-7"
	prompt.username.select_all()
	await _frames(display, 2)
	check(root.get_texture().get_image().save_png("res://build/qa/pilot-entry-%s.png" % game.palette.id) == OK,
		"capture themed username entry with primary and secondary buttons")
	prompt.username.text = ""
	for character: String in "Pilot-7":
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = character.unicode_at(0)
		root.push_input(key, true)
	check(prompt.username.text == "Pilot-7", "native typing reaches name entry after dismissing the notice")
	var submit := prompt.find_child("EnterButton", true, false) as Button
	_click_menu_point(display, submit.get_global_rect().get_center())
	await _frames(display, 2)
	check(game.ui.screen == "game" and game.pilot.login == "Pilot-7",
		"clicking Enter starts a named campaign without a separate lookup or confirmation step")
	root.size = original_size
	await _frames(display, 2)

func _test_attract_scores(display: CRTDisplay, game: Node) -> void:
	var original_settings := display.settings.duplicate()
	var rows: Array = []
	var portrait := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	portrait.fill(Color.WHITE)
	for index in range(10):
		var username := "Q".repeat(FlightInterface.GITHUB_USERNAME_MAX) if index == 1 else "ArcadePilot%02d" % index
		rows.append({"position": index + 1, "username": username, "ticks": 1200 + index * 257})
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
	var longest := game.ui.root.find_child("ScoreName02", true, false) as Label
	var table := longest.get_parent().get_parent() as Control
	check(VectorFont.font().get_string_size(longest.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		FlightInterface.SCORE_NAME_FONT_SIZE).x <= longest.size.x + 0.5
		and is_equal_approx(table.size.x, FlightInterface.score_table_width())
		and absf(table.get_global_rect().get_center().x - CRTDisplay.CONTENT_SIZE.x * 0.5) < 1.0,
		"the leaderboard is one centred table sized for a 39-character GitHub username")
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
	await _test_credits_background(display, game)

func _test_credits_background(display: CRTDisplay, game: Node) -> void:
	game.scores.tables.erase(0)
	game._launch(0, false, 0)
	game._on_action("title", 0)
	game.transition = 0.0
	game._enter_attract()
	game.queue_redraw()
	await _frames(display, 3)
	var leaderboard_background := display.source.get_texture().get_image().get_region(Rect2i(70, 160, 140, 560)).get_data()
	game._leave_attract()
	game._on_action("credits", 0)
	game.queue_redraw()
	await _frames(display, 3)
	check(display.source.get_texture().get_image().get_region(Rect2i(70, 160, 140, 560)).get_data() == leaderboard_background,
		"credits reuse the leaderboard starfield without a dark overlay or previous flight")
	check(root.get_texture().get_image().save_png("res://build/qa/credits-background.png") == OK,
		"capture credits with the leaderboard background")
	game._on_action("back", 0)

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

func _test_gameplay_avatar(display: CRTDisplay, game: Node) -> void:
	var original_size := root.size
	game.pilot.login = "AvatarPilot"
	game.pilot.avatar = null
	game._launch(0, false)
	var portrait := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	portrait.fill(Color.WHITE)
	var avatar := GitHubPilot.amber_avatar(portrait)
	game.scores.avatars["avatarpilot"] = avatar
	game.scores.avatar_updated.emit("anotherpilot")
	check(not game.ui.pilot_avatar.visible, "another user's avatar cannot replace the gameplay identity")
	game.scores.avatar_updated.emit("avatarpilot")
	check(game.ui.pilot_avatar.visible and game.ui.pilot_avatar.texture == avatar,
		"a GitHub avatar arriving after username entry appears during gameplay")
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		var area: Rect2 = game.ui.pilot_avatar.get_global_rect()
		check(game.ui.pilot_avatar.is_visible_in_tree() and area.position.x < 100
			and area.position.y < 100 and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(area),
			"GitHub avatar renders safely in the top-left at %s" % viewport_size)
		check(root.get_texture().get_image().save_png(
			"res://build/qa/gameplay-avatar-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture gameplay avatar at %s" % viewport_size)
	game.ui.game_hud(game.levels[0], 0, false, false)
	check(game.ui.pilot_avatar.visible and game.ui.pilot_avatar.texture == avatar,
		"rebuilding the gameplay HUD reuses the cached avatar")
	game.pilot.guest()
	game.ui.game_hud(game.levels[0], 0, false, false)
	check(game.ui.pilot_avatar == null, "guest gameplay has no empty avatar slot")
	game.scores.avatars.erase("avatarpilot")
	root.size = original_size

func _test_title_artwork(display: CRTDisplay, game: Node) -> void:
	var original_size := root.size
	game.screens.assign(["title"])
	game.ui.title(game.progress)
	game.queue_redraw()
	check(game._title_art.texture.resource_path == "res://assets/title/roadster1.png",
		"main menu displays the requested Roadster image")
	var artwork_bounds: Rect2 = game._title_art.get_rect()
	artwork_bounds.position = game._title_art.position
	artwork_bounds.size *= game._title_art.scale
	check(artwork_bounds.encloses(Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE))
		and is_equal_approx(game._title_art.scale.x, game._title_art.scale.y),
		"main-menu artwork fills the screen without distorting its aspect ratio")
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = viewport_size
		await _frames(display, 3)
		check(game._title_art.is_visible_in_tree(), "menu artwork is visible at %s" % viewport_size)
		check(root.get_texture().get_image().save_png(
			"res://build/qa/title-artwork-%dx%d.png" % [viewport_size.x, viewport_size.y]) == OK,
			"capture main-menu artwork at %s" % viewport_size)
	root.size = original_size
	var saved_settings: Dictionary = game.progress.data.settings.duplicate()
	for scheme: String in ["defaultamber", "solarflare", "greenterminal"]:
		game.progress.data.settings.color_scheme = scheme
		game.progress.data.settings.contrast = true
		game._apply_color_scheme()
		game.ui.apply_display_settings(game.progress.data.settings)
		game.ui.title(game.progress)
		await _frames(display, 3)
		# The moon and black sky sit outside the menu and wordmark.
		var highlight: Vector2 = game._title_art.position + Vector2(240, 200) * game._title_art.scale
		var dark: Vector2 = game._title_art.position + Vector2(1248, 48) * game._title_art.scale
		var texture := display.source.get_texture()
		check(_has_color(texture, Rect2(dark - Vector2.ONE, Vector2(3, 3)), game.palette.background, 0.008),
			"%s menu sky matches the flight background" % scheme)
		check(_has_color(texture, Rect2(highlight - Vector2.ONE, Vector2(3, 3)), game.palette.primary * 0.74, 0.025),
			"%s menu photo has subdued phosphor highlights even with CRT effects disabled" % scheme)
	game.progress.data.settings = saved_settings
	game._apply_color_scheme()
	game.ui.apply_display_settings(saved_settings)
	game.ui.title(game.progress)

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

func _test_cabinet_boot_render(display: CRTDisplay, game: Node) -> void:
	DirAccess.make_dir_recursive_absolute("res://build/qa/boot")
	game._start_boot()
	var boot: CabinetBoot = game._boot
	boot.set_process(false)
	var made_rect := Rect2()
	for stage: Array in [[0.9, "godot"], [2.1, "with-to-for"], [2.17, "credit-glitch"], [2.8, "game-off"],
			[3.9, "for-to-by"], [4.7, "panda-and-tuna"], [6.2, "by-to-alongside"],
			[6.8, "copilot"], [8.75, "title-transition"]]:
		boot._process(float(stage[0]) - boot.elapsed)
		game.queue_redraw()
		await _frames(display, 3)
		check(root.get_texture().get_image().save_png("res://build/qa/boot/%s.png" % stage[1]) == OK,
			"capture the actual %s cabinet card through the CRT" % stage[1])
		if stage[1] == "title-transition":
			check(not boot.get_node("PersistentMade").is_visible_in_tree(),
				"the title reveal has no lingering MADE heading")
		if boot.elapsed < CabinetBoot.TITLE_TIME:
			var made := boot.find_child("PersistentMade", false, false) as Label
			if made_rect == Rect2():
				made_rect = made.get_global_rect()
			check(made.get_global_rect() == made_rect
				and _has_color(display.source.get_texture(), made_rect, game.palette.color("#ffe1a3")),
				"MADE stays rendered at the same position, including between credit cards")
			var active := 0
			for index in range(CabinetBoot.STARTS.size()):
				if boot.elapsed >= float(CabinetBoot.STARTS[index]):
					active = index
			var logo := boot.cards[active].find_child("BootLogo", true, false) as TextureRect
			var relation := boot.cards[active].find_child("CreditRelation", true, false) as Label
			check(is_equal_approx(made_rect.get_center().x, CRTDisplay.CONTENT_SIZE.x * 0.5)
				and is_equal_approx(relation.get_global_rect().get_center().x, made_rect.get_center().x)
				and relation.get_global_rect().position.y >= made_rect.end.y,
				"MADE and its changing relation occupy separate centered lines")
			var transition := boot.get_node_or_null("CreditGlitch") as Control
			if stage[1] == "credit-glitch":
				check(transition != null and transition.visible, "logo changes have a brief CRT interference pulse")
				if transition != null:
					var distorted := display.source.get_texture().get_image()
					transition.hide()
					await _frames(display, 2)
					var clean := display.source.get_texture().get_image()
					check(distorted.get_region(Rect2i(450, 260, 540, 430)).get_data()
						!= clean.get_region(Rect2i(450, 260, 540, 430)).get_data(),
						"the transition visibly distorts the logo area")
					check(transition.get_global_rect() == Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE)
						and distorted.get_region(Rect2i(0, 0, 1440, 148)).get_data()
						!= clean.get_region(Rect2i(0, 0, 1440, 148)).get_data(),
						"CRT interference covers the full screen, including above MADE")
					transition.show()
			if stage[1] == "game-off":
				check(transition != null and not transition.visible, "interference clears before the logo hold")
			check(logo != null and logo.is_visible_in_tree()
				and Rect2(Vector2.ZERO, CRTDisplay.CONTENT_SIZE).encloses(logo.get_global_rect())
				and not game._title_art.visible,
				"%s logo fits its card without showing title artwork underneath" % stage[1])
			if stage[1] == "copilot":
				check(_has_color(display.source.get_texture(), logo.get_global_rect(), game.palette.primary, 0.05),
					"the Copilot logo renders in the active theme")
	boot._process(0.25)
	game.queue_redraw()
	await _frames(display, 3)
	check(game._boot == null and game.ui.screen == "title" and game._title_art.visible,
		"the rendered cabinet transition ends on the playable title")
	for mode: String in ["reduced_motion", "contrast", "scanlines_enabled"]:
		game.progress.data.settings[mode] = mode != "scanlines_enabled"
		display.apply_settings(game.progress.data.settings)
		game._start_boot()
		boot = game._boot
		boot.set_process(false)
		boot._process(2.2)
		await _frames(display, 2)
		check(not boot._reveal.clip_contents and is_equal_approx(boot._reveal.size.y, 580.0),
			"%s uses a complete logo instead of a moving scan reveal" % mode)
		if mode in ["reduced_motion", "contrast"]:
			var transition := boot.get_node_or_null("CreditGlitch") as Control
			check(transition != null and not transition.visible, "%s disables credit interference" % mode)
		game._finish_boot()
		game.progress.data.settings[mode] = mode == "scanlines_enabled"
	game.progress.data.settings.color_scheme = "greenterminal"
	game._apply_color_scheme()
	display.apply_settings(game.progress.data.settings)
	game._start_boot()
	boot = game._boot
	boot.set_process(false)
	boot._process(2.8)
	await _frames(display, 2)
	var monochrome_theme_logos := true
	for index in range(boot.cards.size()):
		var card: Control = boot.cards[index]
		var logo := card.find_child("BootLogo", true, false) as TextureRect
		var material := logo.material as ShaderMaterial if logo != null else null
		monochrome_theme_logos = monochrome_theme_logos and material != null \
			and material.shader == FlightPalette.ARTWORK_SHADER \
			and material.get_shader_parameter("phosphor_color") == game.palette.primary
	check(monochrome_theme_logos and not bool(display.material_crt.get_shader_parameter("monochrome_enabled")),
		"all opening logos, including Copilot, use the selected theme")
	check(root.get_texture().get_image().save_png("res://build/qa/boot/game-off-green-cabinet.png") == OK,
		"capture grayscale branding tinted to the current theme")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(400, 500)
	root.push_input(click, true)
	await _frames(display, 2)
	check(game._boot == boot and game.screens == ["boot"] and game.ui.selected == 0
		and not bool(display.material_crt.get_shader_parameter("monochrome_enabled")),
		"a viewport mouse click cannot dismiss credits or change the current theme")
	boot._process(CabinetBoot.DURATION - boot.elapsed)
	await _frames(display, 2)
	check(game._boot == null and game.screens == ["title"], "the boot continues to the title after a mouse click")
	game.progress.data.settings.color_scheme = "defaultamber"
	game._apply_color_scheme()
	display.apply_settings(game.progress.data.settings)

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
	if "--boot-only" in OS.get_cmdline_user_args():
		await _test_cabinet_boot_render(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Cabinet boot render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--satellite-support-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_satellite_support(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Satellite support render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--release-polish-only" in OS.get_cmdline_user_args():
		await _test_release_polish_render(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Release polish render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--ending-anchors-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_ending_anchors(display, game)
		display.queue_free()
		await process_frame
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Ending anchor render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--finale-controls-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_finale_cutscene_controls(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Finale controls render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--installer-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_inline_installer(display, game)
		display.queue_free()
		await process_frame
		await create_timer(0.2).timeout
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Installer render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--credits-background-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_credits_background(display, game)
		display.queue_free()
		await process_frame
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Credits render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--scores-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_attract_scores(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Leaderboard render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--gameplay-hints-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_gameplay_hints(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Gameplay hint render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--loading-percent-only" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/qa")
		await _test_loader_percentage(display)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Loading percentage render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--story-only" in OS.get_cmdline_user_args():
		await _test_cabinet_boot_render(display, game)
		await _test_opening_story(display, game)
		await _test_finale_cutscene_controls(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Opening render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	DirAccess.make_dir_recursive_absolute("res://build/qa")
	if "--engagement-only" in OS.get_cmdline_user_args():
		await _test_engagement_views(display, game)
		var burn := display.material_crt.get_shader_parameter("burn_texture") as ViewportTexture
		var image := burn.get_image()
		var empty := Image.create(540, 202, false, image.get_format())
		check(image.get_region(Rect2i(790, 145, 540, 202)).get_data() == empty.get_data(),
			"the rendered burn-in texture contains no top-right wordmark")
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Engagement render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--settings-only" in OS.get_cmdline_user_args() or "--settings-tabs-only" in OS.get_cmdline_user_args():
		await _test_settings_layout(display, game, "--settings-tabs-only" in OS.get_cmdline_user_args())
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Settings render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--depth-only" in OS.get_cmdline_user_args():
		await _test_depth_render(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Camera/depth render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--endless-retry-only" in OS.get_cmdline_user_args():
		await _test_endless_retry(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Endless retry render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--roadster-bank-only" in OS.get_cmdline_user_args():
		await _test_roadster_bank_render(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Roadster bank render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--engagement-only" in OS.get_cmdline_user_args():
		await _test_engagement_views(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Engagement render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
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
		game.progress.data.settings.color_scheme = "greenterminal"
		game._apply_color_scheme()
		display.apply_settings(game.progress.data.settings)
		game.pilot.guest("Starman")
		await _test_pilot_entry(display, game)
		display.queue_free()
		await process_frame
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Pilot entry render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--credits-only" in OS.get_cmdline_user_args():
		await _test_credits_display(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Credits render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	if "--lockandload-only" in OS.get_cmdline_user_args():
		await _test_locked_endless_menus(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Locked menu render checks: %d passed, %d failed" % [passed, failed])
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
	if "--gameplay-avatar-only" in OS.get_cmdline_user_args():
		await _test_gameplay_avatar(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Gameplay avatar render checks: %d passed, %d failed" % [passed, failed])
		quit(1 if failed else 0)
		return
	await _test_gameplay_avatar(display, game)
	await _test_title_artwork(display, game)
	if "--title-artwork-only" in OS.get_cmdline_user_args():
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Title artwork render checks: %d passed, %d failed" % [passed, failed])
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
	await _test_endless_retry(display, game)
	await _test_roadster_bank_render(display, game)
	await _test_clean_flight(display, game)
	await _test_depth_render(display, game)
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
		await _test_locked_endless_menus(display, game)
		await _test_attract_scores(display, game)
		display.free()
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		print("Menu render checks: %d passed, %d failed" % [passed, failed])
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
	await _test_opening_story(display, game)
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
	await _test_locked_endless_menus(display, game)
	await _test_attract_scores(display, game)
	game._prompt_campaign(0)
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
	check(game.ui.tutorial == null and game.ui.thrust_left == null and game.ui.thrust_right == null,
		"flight view omits coaching paragraphs and bottom key prompts")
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
		and game.ui.root.find_child("NextTarget", true, false) != null
		and game.ui.root.find_child("RunImprovement", true, false) != null
		and not result_text.contains("PAR") and not result_text.contains("BURNS")
		and not result_text.contains("SAVED") and not result_text.contains("NEAR MISSES"),
		"results retain core stats and one next target without detailed mastery or telemetry")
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
	check(game.ui.buttons[0].text == "NEXT MAP",
		"flight twenty results continue to the appended exploration flight")
	game.ui.results(game.world, {"next_unlocked": true}, false, 20)
	check(game.ui.buttons[0].text == "NEXT MAP",
		"the vertical exploration flight continues to the spiral maze")
	game.ui.results(game.world, {"next_unlocked": true}, false, 21)
	check(game.ui.buttons[0].text == "NEXT MAP",
		"the spiral maze continues to the procedural expedition")
	game.ui.results(game.world, {}, false, 22)
	check(game.ui.buttons[0].disabled and game.ui.selected == 1,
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
	check(game.ui.buttons.size() == 3 and game.ui.buttons[1].text == "RETRY"
		and game.ui.buttons.back().get_global_rect().end.y < CRTDisplay.CONTENT_SIZE.y - 55,
		"procedural results keep the same compact action group above the footer")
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
				and game.ui.tutorial == null and game.ui.thrust_left == null and game.ui.thrust_right == null,
				"opening flight %d keeps its instruments and pause without coaching text at %s" % [index + 1, viewport_size])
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
	await _test_satellite_support(display, game)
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
