extends Node2D

signal telemetry_changed(snapshot: Dictionary)

var palette := FlightPalette.new()
var INK := Color("#120b08")
var AMBER := Color("#ffb32e")
var EMBER := Color("#ed701c")
var ORANGE := Color("#ff8c24")
var PHOSPHOR := Color("#ffe1a3")
var MUTED := Color("#b7844f")
var HONEY := Color("#d99a36")
var REWARD := Color("#ffb32e")
var STARLIGHT := Color("#ffe1a3")
const TITLE_ART := preload("res://assets/title/orbital-roadster.svg")
const KONAMI_CODE := [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]
const ATTRACT_SECONDS := 10.0

var world := FlightWorld.new()
var crash_messages := preload("res://scripts/crash_messages.gd").new()
var levels: Array[Dictionary] = Campaign.all()
var progress := FlightProgress.new()
var audio: FlightSynth
var ui: FlightInterface
var pilot := GitHubPilot.new()
var scores: CampaignScores
var _score_context: Dictionary = {}
var _score_submission_id := ""
var _score_track := 0
var _result_record: Dictionary = {}
var screens: Array[String] = ["title"]
var level_index := 0
var left_down := false
var right_down := false
var input_armed := false
var flight_started := false
var flight_seed := 0
var camera_center := Vector2(720, 450)
var camera_focus := Vector2.ZERO
var zoom := 1.0
var trauma := 0.0
var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var starfield: Array[Dictionary] = []
var visual_time := 0.0
var death_timer := 0.0
var transition := 0.0
var notice_timer := 0.0
var notice_text := ""
var tutorial_step := 0
var tutorial_clock := 0.0
var brake_start_speed := 0.0
var lesson_heading := 0.0
var brake_previous_speed := 0.0
var peak_speed := 0.0
var banked_distance := 0.0
var best_ghost: Array = []
var ghost_cursor := 0
var _rng := RandomNumberGenerator.new()
var _hud_clock := 0.0
var _web_callback: JavaScriptObject
var _save_warning_shown := false
var _closing := false
var _intro_level := -1
var _konami_keys: Array[int] = []
var _attract_clock := 0.0
var _attract_track := 0
var _attract_selection := 0
var _attract_focused := true
var _title_art: Sprite2D
var breath_microphone: Node
var breath_detector: BreathDetector
var breath_overlay: BreathOverlay
var _breath_feedback_clock := 0.0
var _breath_sample_clock := 0.0
var style := FlightStyle.new()
var teslop := TeslopOS.new()
var skids: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var wrecks: Array[Vector2] = []
var dust: Array[Vector2] = []
var _wreck_key := ""
var _skid_clock := 0.0
var _skid_last := PackedVector2Array()
var _exit_unlocked := false
var _title_drift := 0.0
var _death_span := 0.53

func _ready() -> void:
	_title_art = Sprite2D.new()
	_title_art.name = "TitleArtwork"
	_title_art.texture = TITLE_ART
	_title_art.centered = false
	add_child(_title_art)
	_rng.seed = 438901
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Three parallax bands: distant dust, mid-field stars, and a few bright glinting neighbours.
	for band: Array in [[150, 0.02, 0.05, 0.5, 1.0, 0.14, 0.45], [70, 0.06, 0.11, 0.8, 1.4, 0.3, 0.7],
			[16, 0.13, 0.2, 1.5, 2.1, 0.7, 1.0]]:
		for i in range(int(band[0])):
			starfield.append({"position": Vector2(_rng.randf_range(0, 1440), _rng.randf_range(0, 900)),
				"depth": _rng.randf_range(band[1], band[2]), "size": _rng.randf_range(band[3], band[4]),
				"alpha": _rng.randf_range(band[5], band[6]), "phase": _rng.randf() * TAU,
				"rate": _rng.randf_range(0.6, 2.6), "glint": float(band[3]) > 1.4})
	for i in range(34):
		dust.append(Vector2(_rng.randf_range(0, 1440), _rng.randf_range(0, 900)))
	progress.load_save()
	audio = FlightSynth.new()
	audio.settings = progress.data.settings.duplicate()
	add_child(audio)
	breath_microphone = BreathMicrophone.new()
	add_child(breath_microphone)
	add_child(pilot)
	pilot.guest("Starman")
	scores = CampaignScores.new()
	add_child(scores)
	scores.result_updated.connect(_score_result_updated)
	scores.table_updated.connect(_score_table_updated)
	ui = FlightInterface.new()
	ui.display = get_parent().get_parent() as CRTDisplay
	ui.pilot = pilot
	ui.scores = scores
	add_child(ui)
	_apply_color_scheme()
	ui.apply_display_settings(progress.data.settings)
	ui.action_requested.connect(_on_action)
	telemetry_changed.connect(ui.update_hud)
	ui.title(progress)
	ui.display.signal_glitch.connect(audio.crt_glitch)
	ui.display.effects_canvas.draw.connect(_draw_hdr_effects)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_close_cabinet)
	if OS.has_feature("web"):
		_install_web_input()
	print("SHIFT_HAPPENS_READY")

func _finish_startup() -> void:
	if screens.back() != "startup":
		return
	left_down = false
	right_down = false
	var index := _intro_level
	_intro_level = -1
	progress.data.campaign_intro_seen = true
	progress.save()
	_on_action("back", 0)
	if index >= 0:
		_prompt_campaign(index)

func _start_intro(index := -1) -> void:
	left_down = false
	right_down = false
	_intro_level = index
	screens.append("startup")
	ui.startup_view().finished.connect(_finish_startup)

func _install_web_input() -> void:
	_web_callback = JavaScriptBridge.create_callback(_web_key)
	var window := JavaScriptBridge.get_interface("window")
	window.shiftHappensInput = _web_callback
	JavaScriptBridge.eval("""
		(() => {
			window.shiftHappensTextEntry = false;
			const keys = [false, false];
			const touches = [false, false];
			const states = [false, false];
			const update = side => {
				const down = keys[side] || touches[side];
				if (states[side] === down) return;
				states[side] = down;
				window.shiftHappensInput(side, down);
			};
			window.shiftHappensTouchChanged = (side, down) => {
				touches[side] = down;
				update(side);
			};
			const clear = () => {
				keys.fill(false);
				touches.fill(false);
				states.fill(false);
				window.shiftHappensClearTouch?.();
				window.shiftHappensInput(2, false);
			};
			window.shiftHappensSuspend = clear;
			const send = (e, down) => {
				if (window.shiftHappensTextEntry) return;
				if (e.code !== 'ShiftLeft' && e.code !== 'ShiftRight') return;
				e.preventDefault();
				if (!e.repeat) {
					const side = e.code === 'ShiftLeft' ? 0 : 1;
					keys[side] = down;
					update(side);
				}
			};
			window.addEventListener('keydown', e => send(e, true), true);
			window.addEventListener('keyup', e => send(e, false), true);
			window.addEventListener('blur', clear);
			window.addEventListener('focus', () => window.shiftHappensInput(3, false));
			document.addEventListener('visibilitychange', () => {
				if (document.hidden) clear();
				else window.shiftHappensInput(3, false);
			});
			window.shiftHappensOrientation?.();
		})();
	""")

func _web_key(arguments: Array) -> void:
	var side := int(arguments[0])
	if side == 2:
		_lose_focus()
	elif side == 3:
		_attract_focused = true
		_attract_clock = 0.0
	elif side == 4:
		var escape := InputEventKey.new()
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		_input(escape)
	else:
		_key_changed(side, bool(arguments[1]))

func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		if screens.back() == "title":
			_attract_clock = 0.0
		if screens.back() == "attract" and _attract_input(event):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and screens.back() == "game" \
			and (event.physical_keycode == KEY_H or event.keycode == KEY_H) \
			and world.state == FlightWorld.State.FLYING:
		_honk()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and _konami_key(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE):
		if event.pressed and not event.echo:
			match screens.back():
				"startup": _finish_startup()
				"game": _on_action("pause", 0)
				"pause": _on_action("resume", 0)
				"pilot": (ui.root.get_child(0) as CampaignPilotPrompt)._cancel()
				"results": _on_action("title", 0)
				"title": _on_action("exit", 0)
				_: _on_action("back", 0)
		get_viewport().set_input_as_handled()
		return
	if screens.back() == "pilot":
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			audio.unlock()
		return
	if screens.back() == "startup":
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			audio.unlock()
	if event is InputEventKey and not OS.has_feature("web"):
		if event.physical_keycode == KEY_SHIFT or event.keycode == KEY_SHIFT:
			if not event.echo and event.location != KEY_LOCATION_UNSPECIFIED:
				var side := 0 if event.location == KEY_LOCATION_LEFT else 1
				if OS.has_feature("macos"):
					# Godot's macOS modifier events report aggregate Shift state,
					# so releasing one side while holding the other still says pressed.
					if event.pressed:
						_key_changed(side, not (left_down if side == 0 else right_down))
					else:
						_key_changed(0, false)
						_key_changed(1, false)
				else:
					_key_changed(side, event.pressed)
			get_viewport().set_input_as_handled()

func _attract_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_SHIFT:
			return false
		if event.pressed and not event.echo:
			audio.unlock()
			if key == KEY_LEFT or key == KEY_RIGHT:
				_browse_attract(-1 if key == KEY_LEFT else 1)
			else:
				_leave_attract()
		return true
	if event is InputEventMouseButton and event.pressed:
		_leave_attract()
		return true
	return false

func _advance_attract(dt: float) -> void:
	if not _attract_focused or _closing:
		return
	if screens.back() not in ["title", "attract"] or (screens.back() == "title" and (left_down or right_down)):
		_attract_clock = 0.0
		return
	_attract_clock += dt
	if _attract_clock < ATTRACT_SECONDS - 0.000001:
		return
	if screens.back() == "title":
		_enter_attract()
	else:
		_browse_attract(1)

func _enter_attract() -> void:
	_attract_selection = ui.selected
	_konami_keys.clear()
	screens.append("attract")
	_attract_track = 0
	_show_attract_track()

func _browse_attract(direction: int) -> void:
	_attract_track = wrapi(_attract_track + direction, 0, levels.size())
	_show_attract_track()

func _show_attract_track() -> void:
	_attract_clock = 0.0
	ui.attract_scores_view(_attract_track)
	if scores.enabled() and not scores.warming:
		scores.refresh_track(_attract_track)

func _leave_attract() -> void:
	_attract_clock = 0.0
	left_down = false
	right_down = false
	screens.pop_back()
	ui.title(progress)
	ui.focus_option(_attract_selection)

func _konami_key(event: InputEventKey) -> bool:
	if screens.back() != "title":
		_konami_keys.clear()
		return false
	if not event.pressed or event.echo:
		return false
	var key := int(event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode)
	_konami_keys.append(key)
	if _konami_keys.size() > KONAMI_CODE.size():
		_konami_keys.pop_front()
	if _konami_keys == KONAMI_CODE:
		_konami_keys.clear()
		progress.unlock_all()
		audio.unlock()
		audio.play_event("record")
		ui.title(progress)
	return KONAMI_CODE.has(key)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(ui):
		_lose_focus()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_attract_focused = true
		_attract_clock = 0.0
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(ui):
		_close_cabinet()

func _close_cabinet() -> void:
	if _closing:
		return
	_closing = true
	_stop_breath()
	audio.set_paused(true)
	_bank_distance()
	progress.save()
	var played := audio.play_event("power_off", 1.0, 1.0, 5)
	if played:
		var duration := (audio.sounds.power_off as AudioStreamWAV).get_length() / float(progress.data.settings.sound_power_off_pitch)
		await get_tree().create_timer(duration + 0.03).timeout
	if OS.has_feature("web"):
		ui.exit_complete_view()
	else:
		get_tree().quit()

func _lose_focus() -> void:
	_attract_focused = false
	_attract_clock = 0.0
	_konami_keys.clear()
	if screens.back() == "startup":
		(ui.root.get_child(0) as FlightStartup).release_keys()
	left_down = false
	right_down = false
	input_armed = false
	if world.breath.waiting():
		return
	if world.breath.state == BreathRescue.State.ACTIVE:
		world.breath.fail("Microphone stopped when focus was lost.")
		_stop_breath()
	if screens.back() == "game" and world.state == FlightWorld.State.FLYING:
		audio.set_paused(true)
		audio.play_event("pause")
		screens.append("pause")
		ui.pause_view(world.level)
		_bank_distance()
		progress.save()

func _key_changed(side: int, down: bool) -> void:
	if _closing or screens.back() == "pilot":
		return
	_attract_clock = 0.0
	if screens.back() == "startup":
		audio.unlock()
		if side == 0:
			left_down = down
		else:
			right_down = down
		(ui.root.get_child(0) as FlightStartup).shift_changed(side, down)
		return
	audio.unlock()
	var was_down := left_down if side == 0 else right_down
	if side == 0:
		left_down = down
	else:
		right_down = down
	if screens.back() == "attract":
		if down and not was_down:
			_browse_attract(-1 if side == 0 else 1)
		return
	if screens.back() == "game" and world.breath.waiting() and is_instance_valid(breath_overlay):
		if down and not was_down:
			if side == 0:
				breath_overlay.cycle()
			else:
				breath_overlay.confirm()
		return
	if down and not was_down and screens.back() == "game" and flight_started \
			and world.state == FlightWorld.State.FLYING and teslop.shift_tapped(side):
		audio.play_event("ui_select", 1.0, 0.7)
	if down and not was_down and screens.back() != "game":
		if screens.back() == "exit":
			_on_action("exit_confirm" if side == 0 else "back", 0)
			return
		if side == 0:
			audio.play_event("ui_nav")
			ui.cycle()
		else:
			ui.confirm()

func _on_action(action: String, value: int) -> void:
	_attract_clock = 0.0
	_konami_keys.clear()
	audio.unlock()
	if action in ["pause", "title", "levels", "settings", "replay_intro"]:
		world.breath.fail("Emergency propulsion cancelled.")
		_stop_breath()
	if action != "audio_preview":
		audio.play_event("ui_select")
	match action:
		"breath_enable":
			if world.breath.request():
				breath_detector = BreathDetector.new(world.breath.config)
				_breath_sample_clock = 0.0
				breath_microphone.start()
		"breath_skip":
			world.breath.fail("Microphone challenge skipped.")
			_stop_breath()
		"replay_intro":
			_start_intro()
		"exit":
			if screens.back() == "title":
				screens.append("exit")
				ui.exit_view()
		"exit_confirm":
			if screens.back() == "exit":
				_close_cabinet()
		"play":
			_request_campaign(mini(int(progress.data.unlocked) - 1, levels.size() - 1))
		"endless":
			_launch(0, true)
		"new_course":
			_launch(0, true)
		"level":
			_request_campaign(value)
		"levels":
			screens.append("levels")
			ui.level_select(levels, progress)
		"high_scores":
			if screens.back() == "title":
				_enter_attract()
		"credits":
			screens.append("credits")
			ui.credits_view()
		"settings":
			audio.set_paused(true)
			screens.append("settings")
			ui.settings_view(progress.data.settings)
		"audio":
			screens.append("audio")
			ui.audio_settings_view(progress.data.settings)
		"audio_page":
			ui.audio_settings_view(progress.data.settings, value)
		"audio_setting":
			_change_audio_setting(ui.audio_setting_keys[value])
		"audio_preset":
			ArcadeAudioProfile.use_preset(progress.data.settings, value)
			_apply_audio_preferences()
		"audio_preview":
			audio.preview(ArcadeAudioProfile.PATCHES.keys()[value])
		"setting":
			_change_setting(value)
		"crt":
			screens.append("crt")
			ui.crt_settings_view(progress.data.settings)
		"crt_page":
			ui.crt_settings_view(progress.data.settings, value)
		"crt_setting":
			_change_crt_setting(value)
		"pause":
			if world.state == FlightWorld.State.FLYING:
				audio.set_paused(true)
				audio.play_event("pause")
				screens.append("pause")
				ui.pause_view(world.level)
		"resume":
			audio.set_paused(false)
			audio.play_event("resume")
			screens = ["game"]
			input_armed = false
			ui.game_hud(world.level, level_index, world.endless, world.practice)
			_emit_hud()
		"retry":
			_bank_distance()
			_launch(level_index, world.endless, flight_seed if world.endless or world.level.get("procedural", false) else -1)
		"new_maze":
			if world.level.get("procedural", false) and not world.level.get("ranked_campaign", false):
				_bank_distance()
				_launch(level_index, false)
		"next":
			if progress.is_unlocked(level_index + 1):
				_launch(level_index + 1, false)
		"scores":
			_score_track = value
			screens.append("scores")
			ui.scores_view(_score_track)
			scores.refresh_track(_score_track)
		"refresh_scores":
			scores.refresh_track(_score_track)
		"retry_score":
			scores.retry(_score_submission_id)
		"score_back":
			screens = ["game", "results"]
			ui.results(world, _result_record, false, level_index)
			_score_result_updated(_score_submission_id)
		"title":
			audio.set_paused(true)
			audio.set_endless_music(false)
			audio.play_event("power_off")
			_bank_distance()
			progress.save()
			screens = ["title"]
			particles.clear()
			rings.clear()
			ui.title(progress)
		"back":
			if screens.size() > 1:
				screens.pop_back()
			match screens.back():
				"game": _on_action("resume", 0)
				"pause": ui.pause_view(world.level)
				"levels": ui.level_select(levels, progress)
				"settings": ui.settings_view(progress.data.settings)
				"results":
					ui.results(world, _result_record, false, level_index)
					_score_result_updated(_score_submission_id)
				_: ui.title(progress)

func _change_setting(index: int) -> void:
	var keys := ["sfx", "music", "mute", "reduced_motion", "shake", "contrast", "practice", "ghost",
		"burn_in", "scanlines", "motion_blur", "curvature", "color_scheme"]
	var key: String = keys[index]
	if key == "color_scheme":
		progress.data.settings[key] = FlightPalette.next(progress.data.settings[key])
		_apply_color_scheme()
	elif not FlightProgress.DEFAULT_SETTINGS[key] is bool:
		var value := float(progress.data.settings[key]) + 0.25
		progress.data.settings[key] = 0.0 if value > 1.01 else snappedf(value, 0.05)
	else:
		progress.data.settings[key] = not progress.data.settings[key]
	audio.apply_settings(progress.data.settings)
	ui.apply_display_settings(progress.data.settings)
	progress.save()
	ui.settings_view(progress.data.settings)
	ui.focus_option(index)

func _apply_color_scheme() -> void:
	palette = FlightPalette.new(progress.data.settings.get("color_scheme", "defaultamber"))
	INK = palette.background
	AMBER = palette.primary
	EMBER = palette.color("#ed701c")
	ORANGE = palette.hazard
	PHOSPHOR = palette.color("#ffe1a3")
	MUTED = palette.color("#b7844f")
	HONEY = palette.color("#d99a36")
	REWARD = palette.reward
	STARLIGHT = Color("#ffe1a3") if palette.id == "defaultamber" else palette.reward
	particles.clear()
	rings.clear()
	ui.apply_palette(palette)
	_title_art.material = palette.artwork_material()
	queue_redraw()

func _change_audio_setting(key: String) -> void:
	if key == "audio_preset":
		ArcadeAudioProfile.use_preset(progress.data.settings, (int(progress.data.settings.audio_preset) + 1) % 3)
	else:
		progress.data.settings[key] = ArcadeAudioProfile.cycle(key, progress.data.settings[key])
	_apply_audio_preferences()

func _apply_audio_preferences() -> void:
	var selected := ui.selected
	audio.apply_settings(progress.data.settings)
	progress.save()
	ui.audio_settings_view(progress.data.settings, ui.audio_page)
	ui.selected = mini(selected, ui.buttons.size() - 1)
	ui.buttons[ui.selected].grab_focus()

func _change_crt_setting(index: int) -> void:
	var key: String = CRTProfile.PARAMETERS.keys()[index]
	var focus_index := ui.selected
	progress.data.settings[key] = CRTProfile.cycle(key, progress.data.settings[key])
	ui.apply_display_settings(progress.data.settings)
	progress.save()
	ui.crt_settings_view(progress.data.settings, ui.crt_page)
	ui.selected = focus_index
	ui.buttons[focus_index].grab_focus()

func _request_campaign(index: int) -> void:
	if not progress.is_unlocked(index):
		return
	if index == 0 or not progress.data.campaign_intro_seen:
		_start_intro(index)
	else:
		_prompt_campaign(index)

func _prompt_campaign(index: int) -> void:
	left_down = false
	right_down = false
	screens.append("pilot")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.shiftHappensTextEntry = true;")
	var prompt := ui.pilot_view()
	prompt.finished.connect(func() -> void:
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.shiftHappensTextEntry = false;")
		_launch(index, false))
	prompt.cancelled.connect(func() -> void:
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.shiftHappensTextEntry = false;")
		_on_action("back", 0))

func _fresh_seed() -> int:
	var seed_value := (int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()) & 0x7fffffff
	return seed_value if seed_value != flight_seed else (seed_value + 1) & 0x7fffffff

func _launch(index: int, endless: bool, seed_value := -1) -> void:
	if not endless and not progress.is_unlocked(index):
		return
	_stop_breath()
	crash_messages.clear_history()
	level_index = index
	flight_seed = seed_value if seed_value >= 0 else _fresh_seed()
	var ranked_seed := scores.ranked_seed(index, pilot.login, bool(progress.data.settings.practice)) if not endless else -1
	if ranked_seed >= 0:
		flight_seed = ranked_seed
	world.reset(Campaign.endless_level() if endless else levels[index],
		bool(progress.data.settings.practice), endless, flight_seed)
	_prepare_score_run()
	world.level.course_seed = flight_seed
	world.level.ranked_campaign = not _score_context.is_empty()
	banked_distance = 0.0
	flight_started = false
	input_armed = false
	particles.clear()
	rings.clear()
	trauma = 0.0
	death_timer = 0.0
	transition = 0.35
	notice_timer = 0.0
	notice_text = ""
	_reset_tutorial()
	_reset_flair("%s:%d:%d" % ["endless" if endless else "flight", index, flight_seed])
	peak_speed = 0.0
	best_ghost = []
	ghost_cursor = 0
	if not endless and not world.level.get("procedural", false):
		var record := progress.record_for(index)
		best_ghost = record.get("all_stars_ghost", [])
	camera_focus = world.position
	zoom = 1.0
	_snap_camera()
	screens = ["game"]
	ui.game_hud(world.level, index, endless, world.practice)
	audio.set_endless_music(endless)
	audio.begin_flight()
	_emit_hud()

func _restart_after_death() -> void:
	_stop_breath()
	ui.display.reset_history()
	audio.begin_flight()
	if world.practice and not world.checkpoint_snapshot.is_empty():
		world.respawn_checkpoint()
		banked_distance = world.distance
	else:
		world.reset(Campaign.endless_level() if world.endless else levels[level_index],
			world.practice, world.endless, flight_seed)
		_prepare_score_run()
		world.level.course_seed = flight_seed
		world.level.ranked_campaign = not _score_context.is_empty()
		if world.level.get("procedural", false):
			ui.game_hud(world.level, level_index, false, world.practice)
		banked_distance = 0.0
		ghost_cursor = 0
		flight_started = left_down or right_down
	input_armed = true
	_reset_tutorial()
	_reset_flair(_wreck_key)
	camera_focus = world.position
	_snap_camera()
	transition = 0.15
	_emit_hud()

func _physics_process(dt: float) -> void:
	if _closing or screens.back() != "game":
		return
	if not input_armed and not left_down and not right_down:
		input_armed = true
	if input_armed and (left_down or right_down):
		flight_started = true
	if not flight_started or not input_armed:
		return
	world.step(dt, left_down, right_down)
	audio.update_fuel(world.fuel, world.practice or world.endless)
	peak_speed = maxf(peak_speed, world.velocity.length())
	style.observe(world, dt)
	for event: Dictionary in world.events:
		style.on_event(world, event)
		_feedback(event)
	_flair_tick(dt)
	if world.state == FlightWorld.State.FLYING and world.thrusting:
		_emit_exhaust()
	if world.state == FlightWorld.State.FLYING and world.breath.state == BreathRescue.State.ACTIVE \
			and world.breath.strength > 0.05:
		_breath_feedback_clock += dt
		if _breath_feedback_clock >= 0.06:
			_breath_feedback_clock = 0.0
			_particle(world.position - Vector2.from_angle(world.angle) * 15,
				-Vector2.from_angle(world.angle) * 45 + world.velocity * 0.2,
				AMBER, 0.3, 1.2, false, "thruster")
			if world.breath.strength > 0.8 and progress.data.settings.crt_audio_sync \
					and not progress.data.settings.reduced_motion:
				ui.display.impact_glitch(0.12)
	_update_tutorial(dt)
	_hud_clock += dt
	if _hud_clock >= 0.08:
		_hud_clock = 0.0
		_emit_hud()

func _feedback(event: Dictionary) -> void:
	var kind: String = event.type
	if kind == "death":
		if event.reason in ["HULL BREACH", "CARGO LOST"]:
			audio.collision(float(event.impact_speed), true)
			if float(event.impact_speed) >= 220.0 and progress.data.settings.crt_audio_sync:
				ui.display.impact_glitch(clampf(float(event.impact_speed) / 440.0, 0.0, 1.0))
		else:
			audio.play_event("failed")
	elif kind == "breath_offer":
		audio.play_event("ui_nav")
	else:
		audio.play_event("star" if kind in ["salvage", "flow"] else ("ui_nav" if kind == "salvage_lost" else kind))
	match kind:
		"breath_offer":
			left_down = false
			right_down = false
			_show_breath()
		"flow":
			_ring(event.position, REWARD, 75.0, 0.5)
			_notice(event.text)
		"salvage":
			_burst(event.position, REWARD, 20, 130.0)
			_notice("+400 / SALVAGE WON" if world.endless else "SALVAGE WON / +8% FUEL / MASTERY SAVED ON FINISH")
		"salvage_lost":
			_notice("RIVAL CLAIMED SALVAGE / CAMPAIGN STARS ARE STILL YOURS")
		"star":
			_burst(event.position, REWARD, 14, 100.0)
			_sparks(event.position, REWARD, 10, 260.0, world.velocity * 0.25)
			_ring(event.position, REWARD, 60.0, 0.4)
			_ring(event.position, STARLIGHT, 110.0, 0.55)
			trauma = maxf(trauma, 0.16)
			if not world.endless:
				var held := world.collected_count()
				_popup(event.position + Vector2(0, -26), "%d / %d" % [held, world.level.stars.size()], REWARD, 17)
				if held >= world.level.stars.size() and world.cargo_delivered and not _exit_unlocked:
					_exit_unlocked = true
					_popup(event.position + Vector2(0, -50), "EXIT UNLOCKED", STARLIGHT, 15, 2.2)
					_ring(world.level.exit, REWARD, 240.0, 0.9)
					_ring(world.level.exit, REWARD, 150.0, 0.7)
			_notice("+%d  /  STAR ACQUIRED" % roundi(float(event.get("points", 200.0))) if world.endless else "STAR ACQUIRED")
		"ignition":
			trauma = maxf(trauma, 0.2)
			for nozzle: Vector2 in VectorArt.nozzles(world.position, world.angle, VectorArt.CAR_SCALE):
				_sparks(nozzle, PHOSPHOR, 5, 240.0, -Vector2.from_angle(world.angle) * 170.0 + world.velocity * 0.4, 0.5)
			_ring(world.position - Vector2.from_angle(world.angle) * 30.0, EMBER, 30.0, 0.22)
		"near":
			_ring(event.position, EMBER, 45.0, 0.25)
			trauma = maxf(trauma, 0.24)
			_sparks(event.position, PHOSPHOR, 9, 220.0, world.velocity * 0.5)
			if progress.data.settings.crt_audio_sync:
				ui.display.impact_glitch(0.16)
			if world.endless:
				_notice("CLOSE CALL  /  SHIFT STREAK x%.1f" % world.streak)
		"cargo":
			_ring(event.position, ORANGE, 85.0, 0.5)
			_notice("CARGO TETHERED  /  WIDE TURNS, SOFT LANDINGS")
		"delivery":
			_burst(event.position, REWARD, 25, 160.0)
			_notice("SMOOTH DELIVERY / CRATE SETTLED" if world.flow_awards.get("smooth", false) else "DELIVERY COMPLETE / COLLECT STARS, THEN EXIT")
		"checkpoint":
			_ring(event.position, REWARD, 90.0, 0.6)
			_notice("PRACTICE CHECKPOINT SAVED")
		"death":
			world.breath.fail("Flight ended.")
			_stop_breath()
			trauma = 0.8
			death_timer = 0.53
			progress.data.deaths = int(progress.data.deaths) + 1
			_bank_distance()
			progress.save()
			var collision: bool = event.reason in ["HULL BREACH", "CARGO LOST"]
			_burst(event.position, ORANGE, 62, 350.0, true, "collision" if collision else "")
			_ring(event.position, PHOSPHOR, 170.0, 0.45, collision)
			_wreck(event.position, collision)
			_death_span = 0.53
			if teslop.crashed(int(progress.data.deaths)):
				death_timer = 3.1
				_death_span = 3.1
			var impact_position: Vector2 = event.position
			var near_dock: bool = not world.endless and (
				(world.level.get("precision", false) and impact_position.distance_to(world.level.exit) <= 350.0)
				or (world.level.has("cargo") and not world.cargo_delivered
					and impact_position.distance_to(world.level.delivery) <= 350.0))
			_notice(crash_messages.select(event, near_dock, "%d:%d" % [level_index, flight_seed]))
			notice_timer = 4.5
		"complete":
			if world.breath.state == BreathRescue.State.WON:
				_ring(event.position, REWARD, 100.0, 0.45)
			_stop_breath()
			_bank_distance()
			var record := {"new_best": false, "previous_time": 0.0}
			if not world.practice:
				record = progress.finish(level_index, world)
				if record.new_best or record.get("new_all_stars_best", false):
					audio.play_event("record")
			_burst(event.position, REWARD, 55, 240.0)
			_sparks(event.position, STARLIGHT, 30, 420.0)
			record.style = style.summary()
			if not world.practice:
				record.style.best = progress.record_style(level_index, int(record.style.points))
			screens.append("results")
			record.next_unlocked = progress.is_unlocked(level_index + 1)
			_result_record = record.duplicate(true)
			_score_submission_id = scores.submit_run(_score_context, world)
			ui.results(world, record, false, level_index)
			_score_result_updated(_score_submission_id)

func _show_breath() -> void:
	if is_instance_valid(breath_overlay):
		return
	breath_overlay = BreathOverlay.new()
	breath_overlay.rescue = world.breath
	breath_overlay.palette = palette
	breath_overlay.reduced_motion = bool(progress.data.settings.reduced_motion)
	breath_overlay.requested.connect(func(): _on_action("breath_enable", 0))
	breath_overlay.declined.connect(func(): _on_action("breath_skip", 0))
	ui.root.add_child(breath_overlay)

func _stop_breath() -> void:
	if is_instance_valid(breath_microphone):
		breath_microphone.stop()
	breath_detector = null
	if is_instance_valid(breath_overlay):
		breath_overlay.queue_free()
		breath_overlay = null
	_breath_sample_clock = 0.0

func _poll_breath(dt: float) -> void:
	if breath_detector == null or not is_instance_valid(breath_microphone):
		return
	if screens.back() != "game":
		_stop_breath()
		return
	if not _attract_focused:
		return
	_breath_sample_clock += dt
	if is_instance_valid(breath_overlay):
		breath_overlay.exit_distance = world.position.distance_to(world.level.exit)
	var sample: Dictionary = breath_microphone.poll(dt, world.breath.config.device_timeout)
	if sample.status == "error":
		world.breath.fail(str(sample.error))
		_notice(str(sample.error))
		_stop_breath()
	elif sample.status == "live":
		breath_detector.feed(sample, minf(_breath_sample_clock, 0.1))
		_breath_sample_clock = 0.0
		if breath_detector.ready:
			world.breath.activate()
			world.breath.strength = breath_detector.strength
		else:
			world.breath.state = BreathRescue.State.CALIBRATING

func _exit_tree() -> void:
	_stop_breath()

func _prepare_score_run() -> void:
	_score_context = {}
	_score_submission_id = ""
	if scores.enabled() and not world.endless and not world.practice:
		_score_context = CampaignScoreProtocol.begin_run(world, level_index, pilot.login)

func _score_result_updated(id: String) -> void:
	if id != _score_submission_id or ui == null or ui.screen != "results":
		return
	var message := "Offline run / no online score sent."
	if scores.enabled() and not world.practice and not world.endless:
		if not CampaignScoreProtocol.valid_username(pilot.login):
			message = "Online scores need a non-reserved 3-24 character ASCII name."
		elif _score_context.is_empty():
			message = "This layout is not eligible for the ranked campaign board."
		elif id.is_empty():
			message = "Run is not eligible: all stars, fixed 120 Hz, and a 30-minute cap are required."
		else:
			message = str(scores.messages.get(id, "Online submission pending..."))
	ui.update_score_result(message, scores.can_retry(id))

func _score_table_updated(index: int) -> void:
	if ui != null:
		ui.update_online_status()
	if ui != null and ui.screen == "scores" and index == _score_track:
		ui.scores_view(index)
	elif ui != null and ui.screen == "attract" and index == _attract_track:
		ui.attract_scores_view(index)

func _bank_distance() -> void:
	progress.data.distance = float(progress.data.distance) + maxf(0.0, world.distance - banked_distance)
	banked_distance = world.distance

func _notice(text: String) -> void:
	notice_text = text
	notice_timer = 1.5

func _reset_tutorial() -> void:
	tutorial_step = 0
	tutorial_clock = 0.0
	brake_start_speed = 0.0
	brake_previous_speed = 0.0
	lesson_heading = world.angle

func _update_tutorial(dt: float) -> void:
	if level_index > 2 or world.endless or tutorial_step >= 6:
		return
	var speed := world.velocity.length()
	var demonstrated := false
	match tutorial_step:
		0: demonstrated = world.thrusting and speed > 100.0
		3: demonstrated = not left_down and not right_down and speed > 75.0
		4:
			if level_index == 1:
				demonstrated = speed > 75.0 and not world.thrusting and left_down != right_down and absf(wrapf(world.angle - lesson_heading, -PI, PI)) > 0.5
			else:
				demonstrated = speed > 100.0 and not world.thrusting and Vector2.from_angle(world.angle).dot(world.velocity.normalized()) < -0.85
		5:
			var opposing := speed > 30.0 and Vector2.from_angle(world.angle).dot(world.velocity.normalized()) < -0.75
			if not world.thrusting or not opposing or (brake_previous_speed > 0 and speed >= brake_previous_speed):
				tutorial_clock = 0.0
				brake_start_speed = 0.0
				brake_previous_speed = 0.0
				return
			if brake_start_speed == 0.0:
				brake_start_speed = speed
			brake_previous_speed = speed
			tutorial_clock += dt
			if tutorial_clock >= 0.35 and brake_start_speed - speed >= 60.0:
				tutorial_step = 6
				tutorial_clock = 0.0
			return
	if demonstrated:
		tutorial_clock += dt
		if tutorial_clock > (0.4 if tutorial_step == 3 else 0.14):
			match tutorial_step:
				0:
					tutorial_step = 4 if level_index == 1 else 3
					lesson_heading = world.angle
				3: tutorial_step = 6 if level_index == 0 else 4
				4: tutorial_step = 6 if level_index == 1 else 5
			tutorial_clock = 0.0
			brake_start_speed = 0.0
			brake_previous_speed = 0.0
	else:
		tutorial_clock = 0.0

func _prompt() -> String:
	if level_index <= 2 and not world.endless and (tutorial_step < 6 or world.velocity.length() < 30.0):
		var lesson := "BOTH SHIFTS / Burn to build speed."
		if world.velocity.length() > 75.0:
			match tutorial_step:
				3: lesson = "RELEASE BOTH / Keep moving. Coasting is free."
				4:
					lesson = "EITHER SHIFT / Turn the nose, then burn onto your new heading." if level_index == 1 else "COAST + ROTATE / Face opposite your travel before the bay."
				5: lesson = "BOTH SHIFTS / Burn against your travel. Watch speed fall."
		if not flight_started and world.level.has("hazard_lesson"):
			return world.level.hazard_lesson + "\n" + lesson
		return lesson
	if not flight_started:
		if world.level.has("hazard_lesson"):
			return world.level.hazard_lesson + "\nBOTH SHIFTS thrust / RELEASE coast."
		return "LEFT SHIFT turns left. RIGHT SHIFT turns right.\nHold BOTH to thrust. Release to coast."
	if world.level.has("cargo") and not world.cargo_delivered:
		return "Approach the marked crate to attach your tether." if not world.cargo_attached else "Deliver gently. Cargo must enter the bay below 95 m/s."
	if world.collected_count() < 3 and not world.endless and world.position.distance_to(world.level.exit) < 600.0:
		return "EXIT LOCKED / Collect all three stars (%d/3)." % world.collected_count()
	if world.level.get("precision", false) and world.position.distance_to(world.level.exit) < 600.0:
		return "PRECISION LANDING  /  Arrive below 95 m/s.\nTurn against your momentum, then thrust to brake."
	if world.elapsed < 7.0:
		return world.level.hint
	return "KEEP COASTING." if world.coast_time > 2.0 else ""

func _emit_hud() -> void:
	telemetry_changed.emit({"time": world.elapsed, "score": world.points, "streak": world.streak,
		"stars": world.collected_count(), "total_stars": world.level.stars.size(),
		"fuel": world.fuel, "speed": world.velocity.length(), "distance": world.distance,
		"storm_distance": world.position.x - world.storm_front(),
		"unlimited": world.practice or world.endless, "prompt": _prompt()})

func _process(dt: float) -> void:
	if _closing:
		return
	_poll_breath(dt)
	_advance_attract(dt)
	var visual_dt := minf(dt, 0.05)
	visual_time += visual_dt
	var is_game: bool = screens.back() == "game"
	var live: bool = is_game and not _closing and world.state == FlightWorld.State.FLYING and input_armed
	var has_power: bool = world.fuel > 0.0 or world.practice or world.endless
	var audible_power: bool = has_power or not (left_down and right_down)
	audio.update_flight(live and audible_power and left_down, live and audible_power and right_down,
		clampf(world.velocity.length() / FlightWorld.MAX_SPEED, 0.0, 1.0))
	teslop.update(visual_dt, is_game and not flight_started and world.state == FlightWorld.State.FLYING,
		live and flight_started and not world.thrusting and world.coast_time > 1.0)
	_title_drift += visual_dt
	transition = maxf(0.0, transition - visual_dt)
	notice_timer = maxf(0.0, notice_timer - visual_dt)
	trauma = maxf(0.0, trauma - visual_dt * 2.5)
	if is_instance_valid(ui.toast):
		ui.toast.text = notice_text if notice_timer > 0.0 and teslop.bluescreen <= 0.0 else ""
		if not progress.error_message.is_empty():
			ui.toast.text = progress.error_message
	ui.update_keys(left_down, right_down)
	if not progress.error_message.is_empty() and not _save_warning_shown and screens.back() == "title":
		_save_warning_shown = true
		var warning := AcceptDialog.new()
		warning.dialog_text = progress.error_message + "\nThis session will remain playable, but saving is disabled."
		add_child(warning)
		warning.popup_centered(Vector2i(650, 180))
	if is_game:
		_update_camera(visual_dt)
		if world.state == FlightWorld.State.DEAD:
			death_timer -= visual_dt
			if death_timer <= 0.0:
				if world.endless:
					var record := progress.finish_endless(world)
					if record.new_best:
						audio.play_event("record")
					record.style = style.summary()
					screens.append("results")
					ui.results(world, record, true, level_index)
				else:
					_restart_after_death()
	if death_timer < _death_span - 0.05:
		_update_particles(visual_dt)
	ui.update_display_motion(world.velocity * zoom if live else Vector2.ZERO)
	queue_redraw()

func _snap_camera() -> void:
	camera_center = _clamp_camera(camera_focus, zoom)

func _clamp_camera(target: Vector2, scale_value: float) -> Vector2:
	var half := Vector2(720, 450) / scale_value
	var bounds: Rect2 = world.level.bounds
	var center := bounds.get_center()
	return Vector2(
		clampf(target.x, bounds.position.x + half.x, bounds.end.x - half.x) if bounds.size.x > half.x * 2.0 else center.x,
		clampf(target.y, bounds.position.y + half.y, bounds.end.y - half.y) if bounds.size.y > half.y * 2.0 else center.y)

func _update_camera(dt: float) -> void:
	if progress.data.settings.reduced_motion:
		zoom = 0.9
		camera_center = _clamp_camera(world.position, zoom)
		return
	var overflow := world.position - camera_focus
	camera_focus.x += maxf(0.0, absf(overflow.x) - 45.0) * signf(overflow.x)
	camera_focus.y += maxf(0.0, absf(overflow.y) - 32.0) * signf(overflow.y)
	var target_zoom := lerpf(1.0, 0.82, clampf(world.velocity.length() / 440.0, 0.0, 1.0))
	zoom = lerpf(zoom, target_zoom, 1.0 - exp(-2.5 * dt))
	var look_ahead := world.velocity * 0.5
	var target := _clamp_camera(camera_focus + look_ahead, zoom)
	camera_center = camera_center.lerp(target, 1.0 - exp(-7.5 * dt))
	camera_center = _clamp_camera(camera_center, zoom)

func _emit_exhaust() -> void:
	if progress.data.settings.reduced_motion and Engine.get_physics_frames() % 3 != 0:
		return
	var forward := Vector2.from_angle(world.angle)
	var tails := VectorArt.nozzles(world.position, world.angle, VectorArt.CAR_SCALE)
	for i in range(2):
		var velocity := -forward.rotated(_rng.randf_range(-0.16, 0.16)) * _rng.randf_range(110.0, 260.0) + world.velocity * 0.35
		_particle(tails[i], velocity, ORANGE if _rng.randf() < 0.5 else AMBER, _rng.randf_range(0.18, 0.46),
			_rng.randf_range(1.0, 2.8), false, "thruster", "streak" if _rng.randf() < 0.7 else "")

func _particle(p: Vector2, v: Vector2, color: Color, life: float, radius: float,
		fragment := false, hdr_effect := "", shape := "") -> void:
	if particles.size() >= 650:
		return
	particles.append({"position": p, "velocity": v, "color": color, "life": life,
		"max_life": life, "radius": radius, "fragment": fragment, "spin": _rng.randf_range(-8.0, 8.0),
		"hdr_effect": hdr_effect, "shape": shape, "drag": 2.0})

# Fast streaks that inherit some of the car's momentum.
func _sparks(p: Vector2, color: Color, count: int, speed: float, drift := Vector2.ZERO, life := 0.7,
		hdr_effect := "") -> void:
	var amount := count / 3 if progress.data.settings.reduced_motion else count
	for i in range(amount):
		_particle(p, Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(speed * 0.3, speed) + drift,
			color.lerp(PHOSPHOR, _rng.randf() * 0.6), _rng.randf_range(life * 0.4, life),
			_rng.randf_range(1.0, 2.0), false, hdr_effect, "streak")

func _popup(p: Vector2, text: String, color: Color, font_size := 14, life := 1.5, detail := "") -> void:
	if popups.size() >= 12:
		popups.pop_front()
	popups.append({"position": p, "text": text, "detail": detail, "color": color, "size": font_size,
		"life": life, "duration": life})

func _honk() -> void:
	audio.play_event("low_fuel", 1.0, 0.62, 3, true)
	_popup(world.position + Vector2(-18, -42), teslop.honk(), PHOSPHOR, 15, 0.9)
	_ring(world.position + Vector2.from_angle(world.angle) * 20.0, AMBER, 46.0, 0.3)

func _reset_flair(key: String) -> void:
	if key != _wreck_key:
		_wreck_key = key
		wrecks.clear()
	teslop.begin_level(key)
	style.reset()
	skids.clear()
	popups.clear()
	_skid_last = PackedVector2Array()
	_exit_unlocked = false

# Presentation that follows the simulation: style callouts and tyre marks in a vacuum.
func _flair_tick(dt: float) -> void:
	for callout: Dictionary in style.callouts:
		_popup(world.position + Vector2(-30, -52 - 34.0 * (popups.size() % 3)), str(callout.text), PHOSPHOR, 15, 1.9,
			str(callout.detail))
		_ring(world.position, AMBER, 52.0, 0.35)
		audio.play_event("ui_nav", 0.8, 1.5)
	style.callouts.clear()
	if world.state != FlightWorld.State.FLYING or not FlightStyle.sideways(world):
		_skid_last = PackedVector2Array()
		return
	_skid_clock += dt
	if _skid_clock < 0.022:
		return
	_skid_clock = 0.0
	var tyres := VectorArt.rear_wheels(world.position, world.angle, VectorArt.CAR_SCALE)
	if _skid_last.size() == 2:
		for i in range(2):
			if skids.size() >= 320:
				skids.pop_front()
			skids.append({"a": _skid_last[i], "b": tyres[i], "life": 2.4})
		if style.drifting and _rng.randf() < 0.35:
			_particle(tyres[_rng.randi() % 2], world.velocity * 0.2 + Vector2.from_angle(_rng.randf() * TAU) * 30.0,
				MUTED, 0.5, 2.0, false, "", "smoke")
	_skid_last = tyres

# A wreck worth watching: panels, sparks, smoke, and four wheels with places to be.
func _wreck(p: Vector2, collision: bool) -> void:
	if wrecks.size() >= 40:
		wrecks.pop_front()
	wrecks.append(p)
	var tag := "collision" if collision else ""
	var carry := world.velocity * 0.35
	_particle(p, Vector2.ZERO, PHOSPHOR, 0.3, 16.0, false, tag, "flash")
	_sparks(p, ORANGE, 46, 620.0, carry, 0.9, tag)
	_ring(p, ORANGE, 90.0, 0.3, collision)
	_ring(p, EMBER, 260.0, 0.7)
	if progress.data.settings.reduced_motion:
		return
	for i in range(4):
		var away := Vector2.from_angle(world.angle + PI * 0.25 + i * PI * 0.5 + _rng.randf_range(-0.4, 0.4))
		_particle(p, away * _rng.randf_range(120.0, 300.0) + carry, AMBER, 4.5 if i == 0 else _rng.randf_range(1.2, 2.2),
			3.4, false, "", "wheel")
		particles.back().drag = 0.12 if i == 0 else 0.9
	for i in range(7):
		_particle(p, Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(60.0, 240.0) + carry,
			PHOSPHOR, _rng.randf_range(0.8, 1.7), _rng.randf_range(4.0, 9.0), false, "", "panel")
		particles.back().drag = 1.1
	for i in range(6):
		_particle(p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(4.0, 22.0),
			Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(10.0, 60.0) + carry * 0.4,
			MUTED, _rng.randf_range(0.6, 1.3), _rng.randf_range(5.0, 11.0), false, "", "smoke")

func _burst(p: Vector2, color: Color, count: int, speed: float, fragments := false, hdr_effect := "") -> void:
	var amount := count / 3 if progress.data.settings.reduced_motion else count
	for i in range(amount):
		_particle(p, Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(speed * 0.15, speed),
			color.lerp(PHOSPHOR, _rng.randf() * 0.5), _rng.randf_range(0.22, 0.7),
			_rng.randf_range(1.5, 4.0), fragments and i < 8, hdr_effect)

func _ring(p: Vector2, color: Color, radius: float, duration: float, hdr_collision := false) -> void:
	if not progress.data.settings.reduced_motion:
		rings.append({"position": p, "color": color, "radius": radius, "life": duration,
			"duration": duration, "hdr_collision": hdr_collision})

func _update_particles(dt: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var particle: Dictionary = particles[i]
		particle.life -= dt
		particle.position += particle.velocity * dt
		particle.velocity *= exp(-float(particle.get("drag", 2.0)) * dt)
		if particle.life <= 0.0:
			particles.remove_at(i)
	for i in range(skids.size() - 1, -1, -1):
		skids[i].life -= dt
		if skids[i].life <= 0.0:
			skids.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		popups[i].life -= dt
		popups[i].position.y -= 22.0 * dt
		if popups[i].life <= 0.0:
			popups.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		rings[i].life -= dt
		if rings[i].life <= 0.0:
			rings.remove_at(i)

func _draw() -> void:
	if is_instance_valid(_title_art):
		_title_art.visible = screens.back() == "title"
	if ui != null:
		ui.display.effects_canvas.queue_redraw()
	draw_rect(Rect2(0, 0, 1440, 900), INK)
	var screen: String = screens.back()
	if screen in ["startup", "pilot"]:
		return
	_draw_stars()
	if screen == "attract":
		return
	if screen in ["title", "levels", "settings", "crt", "audio"] and not screens.has("game"):
		_draw_title_art()
	else:
		if world.level.is_empty():
			return
		var offset := _world_draw_offset()
		draw_set_transform(offset, 0.0, Vector2.ONE * zoom)
		_draw_world()
		draw_set_transform(Vector2.ZERO)
		_draw_navigation()
		_draw_teslop()
		if death_timer > _death_span - 0.05 and not progress.data.settings.reduced_motion:
			var flash := Color(1, 0.65, 0.3) if palette.id == "defaultamber" else ORANGE
			draw_rect(Rect2(0, 0, 1440, 900), Color(flash, (death_timer - _death_span + 0.05) * 3.0))
	if transition > 0.0 and not progress.data.settings.reduced_motion:
		draw_rect(Rect2(0, 0, 1440, 900), Color(INK, transition * 1.5))

func _world_draw_offset() -> Vector2:
	var shake := Vector2.ZERO
	if not progress.data.settings.reduced_motion:
		shake = Vector2(sin(visual_time * 63.0), cos(visual_time * 79.0)) * trauma * trauma * 12.0 * float(progress.data.settings.shake)
	return Vector2(720, 450) - camera_center * zoom + shake

func _draw_hdr_effects() -> void:
	if not is_visible_in_tree() or screens.back() != "game" or world.level.is_empty():
		return
	var canvas: Node2D = ui.display.effects_canvas
	canvas.draw_set_transform(_world_draw_offset(), 0.0, Vector2.ONE * zoom)
	_draw_particles(canvas, true)
	if world.state != FlightWorld.State.DEAD and progress.data.settings.hdr_thrusters:
		var p := world.previous_position.lerp(world.position, Engine.get_physics_interpolation_fraction())
		_draw_rocket_jets(canvas, p, world.angle, 1.0, world.thrusting, world.turning, 1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_stars() -> void:
	var in_flight := screens.has("game")
	var still: bool = progress.data.settings.reduced_motion
	var drift := camera_center if in_flight else Vector2(visual_time * 6.0, visual_time * 2.0)
	var intensity := 0.3 if screens.back() == "title" else 1.0
	if in_flight and not starfield.is_empty():
		_draw_far_planet(drift)
	for star: Dictionary in starfield:
		var p: Vector2 = star.position - drift * float(star.depth)
		p.x = fposmod(p.x, 1440.0)
		p.y = fposmod(p.y, 900.0)
		var twinkle := 1.0 if still else 0.78 + 0.22 * sin(visual_time * float(star.get("rate", 1.0)) + float(star.get("phase", 0.0)))
		var alpha := float(star.alpha) * intensity * twinkle
		draw_circle(p, float(star.size), Color(STARLIGHT, alpha))
		if star.get("glint", false):
			var arm := float(star.size) * 3.2 * twinkle
			draw_line(p - Vector2(arm, 0), p + Vector2(arm, 0), Color(STARLIGHT, alpha * 0.45), 1, true)
			draw_line(p - Vector2(0, arm), p + Vector2(0, arm), Color(STARLIGHT, alpha * 0.45), 1, true)
	# A chart grid that slides with the camera gives empty space a sense of speed.
	var shift := Vector2(60, 60) if not in_flight else Vector2(60, 60) - drift * 0.3
	for x in range(-1, 14):
		var gx := x * 120.0 + fposmod(shift.x, 120.0)
		draw_line(Vector2(gx, 0), Vector2(gx, 900), Color(AMBER, 0.028 * intensity))
	for y in range(-1, 9):
		var gy := y * 120.0 + fposmod(shift.y, 120.0)
		draw_line(Vector2(0, gy), Vector2(1440, gy), Color(AMBER, 0.028 * intensity))
	if starfield.is_empty() or still:
		return
	# Shooting star: a short, rare streak on a fixed schedule.
	var slot := floorf(visual_time / 13.0)
	var phase := (visual_time - slot * 13.0) / 0.9
	if phase < 1.0:
		var origin := Vector2(fposmod(slot * 577.3, 1300.0) + 70.0, fposmod(slot * 211.7, 380.0) + 40.0)
		var heading := Vector2.from_angle(0.5 + fposmod(slot * 1.7, 0.9))
		var head := origin + heading * phase * 420.0
		draw_line(head - heading * 90.0 * sin(phase * PI), head, Color(STARLIGHT, 0.5 * sin(phase * PI) * intensity), 1.3, true)
	if in_flight and screens.back() == "game" and world.state == FlightWorld.State.FLYING:
		var speed := world.velocity.length()
		if speed > 90.0:
			var streak := -world.velocity * zoom * 0.07
			var strength := clampf((speed - 90.0) / 350.0, 0.0, 1.0)
			for mote: Vector2 in dust:
				var p := mote - camera_center * 0.62
				p.x = fposmod(p.x, 1440.0)
				p.y = fposmod(p.y, 900.0)
				draw_line(p, p + streak, Color(AMBER, 0.16 * strength), 1, true)

# A distant ringed world, different for every flight, far enough away to never read as a hazard.
func _draw_far_planet(drift: Vector2) -> void:
	var pick := level_index * 3 + (7 if world.endless else 0)
	var anchors := [Vector2(1180, 250), Vector2(260, 690), Vector2(1120, 700), Vector2(330, 230), Vector2(760, 180)]
	var center: Vector2 = anchors[pick % anchors.size()] - drift * 0.012
	var radius := 150.0 + (pick * 37) % 110
	var tone := Color(MUTED, 0.2)
	draw_circle(center, radius, Color(INK.lerp(AMBER, 0.035), 1.0))
	draw_arc(center, radius, 0, TAU, 96, tone, 1.2, true)
	var tilt := -0.35 + (pick % 4) * 0.22
	for band in range(-3, 4):
		var offset := band * radius * 0.25
		var half := sqrt(maxf(0.0, radius * radius - offset * offset))
		var axis := Vector2.from_angle(tilt)
		var middle := center + axis.orthogonal() * offset
		var arc := PackedVector2Array()
		for step in range(17):
			var t := step / 16.0 * 2.0 - 1.0
			arc.append(middle + axis * t * half + axis.orthogonal() * (1.0 - t * t) * radius * 0.07 * signf(band + 0.5))
		draw_polyline(arc, Color(MUTED, 0.085), 1, true)
	if pick % 2 == 0:
		var ring := PackedVector2Array()
		for step in range(65):
			var a := step / 64.0 * TAU
			ring.append(center + (Vector2(cos(a) * radius * 1.75, sin(a) * radius * 0.34)).rotated(tilt))
		draw_polyline(ring, Color(MUTED, 0.16), 1.2, true)

func _draw_title_art() -> void:
	var center := Vector2(1060, 400)
	if screens.back() != "title":
		draw_arc(center, 340, 0, TAU, 100, Color(AMBER, 0.035), 1, true)
		return
	_draw_title_flyby()

# Every so often a small roadster powerslides across the title screen, behind the artwork.
func _title_flyby_pose(t: float) -> Array:
	var from := Vector2(-90, 640)
	var to := Vector2(1530, 300)
	var p := from.lerp(to, t) + Vector2(0, -70.0 * sin(t * PI))
	return [p, (to - from).angle() - 0.95 * sin(t * TAU * 1.5)]

func _draw_title_flyby() -> void:
	if progress.data.settings.reduced_motion or starfield.is_empty():
		return
	var cycle := fposmod(_title_drift - 6.0, 24.0)
	if _title_drift < 6.0 or cycle > 6.5:
		return
	var t := cycle / 6.5
	for wheel in range(2):
		var marks := PackedVector2Array()
		for step in range(22):
			var pose := _title_flyby_pose(maxf(0.0, t - step * 0.008))
			marks.append(VectorArt.rear_wheels(pose[0], pose[1], 0.9)[wheel])
		draw_polyline(marks, Color(MUTED, 0.3), 1.3, true)
	var now := _title_flyby_pose(t)
	_draw_rocket(now[0], now[1], 0.62, true, 0, 0.92)

func _draw_world() -> void:
	var l := world.level
	var hazard_color := PHOSPHOR if progress.data.settings.contrast else ORANGE
	var bounds: Rect2 = l.bounds
	draw_rect(bounds.grow(-2), Color(ORANGE, 0.28), false, 3)
	for wall: Rect2 in l.walls:
		if _visible(wall):
			if world.endless:
				_draw_satellite(wall, hazard_color)
			else:
				_draw_wall(wall, hazard_color)
	for circle: Dictionary in l.circles:
		if _visible(Rect2(circle.position - Vector2.ONE * circle.radius, Vector2.ONE * circle.radius * 2)):
			_draw_asteroid(circle.position, float(circle.radius), hazard_color,
				int(circle.position.x) * 31 + int(circle.position.y) * 17)
	for well: Dictionary in l.gravity:
		var p: Vector2 = well.position
		var gravity_color := HONEY if palette.id == "defaultamber" else ORANGE
		var core_radius := 70.0
		for circle: Dictionary in l.circles:
			if circle.position == p:
				core_radius = float(circle.radius)
		var reach := float(well.get("range", 600.0))
		draw_circle(p, reach, Color(gravity_color, 0.018))
		for j in range(4):
			var radius := core_radius + 45.0 + j * 67.0
			draw_arc(p, radius, 0, TAU, 96, Color(gravity_color, 0.12 - j * 0.018), 1, true)
			var orbit := Vector2.from_angle(visual_time * (0.16 + j * 0.06) + j * 1.4)
			draw_circle(p + orbit * radius, 2.2, Color(gravity_color, 0.6))
		_text(p + Vector2(-52, -core_radius - 24), "GRAVITY WELL", 12, gravity_color)
	for mover: Dictionary in l.movers:
		if mover.get("kind", "slide") == "rotate":
			var ends := FlightWorld.barrier_ends(mover, world.elapsed)
			draw_line(ends[0], ends[1], Color(ORANGE, 0.08), 28, true)
			draw_line(ends[0], ends[1], ORANGE, 13, true)
			draw_line(ends[0], ends[1], PHOSPHOR, 2, true)
			draw_circle(mover.position, 14, INK)
			draw_arc(mover.position, 14, 0, TAU, 24, ORANGE, 2, true)
		else:
			var p := FlightWorld.mover_position(mover, world.elapsed)
			var travel: Vector2 = mover.get("travel", Vector2.ZERO)
			draw_dashed_line(mover.position - travel, mover.position + travel, Color(ORANGE, 0.25), 1, 8, true)
			_draw_asteroid(p, float(mover.radius), hazard_color,
				int(mover.position.x) * 13 + int(mover.position.y) * 29)
	for shutter: Dictionary in l.get("shutters", []):
		var center: Vector2 = shutter.position
		if not _visible(Rect2(center - Vector2(200, 300), Vector2(400, 600))):
			continue
		var status := FlightWorld.shutter_status(shutter, world.elapsed)
		var half_gap := float(shutter.gap) * 0.5
		draw_dashed_line(center - Vector2(0, half_gap), center + Vector2(0, half_gap),
			Color(hazard_color, 0.35), 2, 10, true)
		for panel: Rect2 in FlightWorld.shutter_panels(shutter, world.elapsed):
			_draw_wall(panel, hazard_color)
		var warning: bool = status.label == "WARNING" or status.label == "CLOSING"
		var color := hazard_color if warning else PHOSPHOR
		draw_arc(center - Vector2(0, half_gap + 28), 16, -PI * 0.5,
			-PI * 0.5 + TAU * float(status.opening), 32, color, 3, true)
		_text(center + Vector2(-110, -half_gap - 55),
			"SHUTTER / %s %.1fs" % [status.label, status.remaining], 13, color)
	for section: Dictionary in l.get("sections", []):
		var p: Vector2 = section.position
		if _visible(Rect2(p - Vector2(200, 130), Vector2(400, 260))):
			var color := MUTED if section.get("recovery", false) else AMBER
			if not str(section.label).is_empty():
				_text(p + Vector2(-80, -110), section.label, 12, color)
			if section.get("recovery", false):
				draw_arc(p, 95, -PI * 0.75, PI * 0.75, 40, Color(color, 0.3), 1, true)
	_draw_campaign_hazards(hazard_color)
	_draw_flow_guides(l)
	_draw_ground_marks()
	for i in range(l.stars.size()):
		if not world.stars_taken[i]:
			var orbit: Dictionary = l.get("star_orbits", {}).get(i, {})
			if not orbit.is_empty():
				draw_arc(orbit.center, (orbit.offset as Vector2).length(), 0, TAU, 96, Color(REWARD, 0.1), 1, true)
				var intercept := world.star_position(i, world.elapsed + 2.0)
				draw_circle(intercept, 5, Color(REWARD, 0.4), false, 1, true)
			_draw_collectible(world.star_position(i), 10, visual_time * 1.3 + i, REWARD)
	if world.practice:
		for i in range(l.checkpoints.size()):
			var color := REWARD if i <= world.checkpoint else MUTED
			_draw_pad(l.checkpoints[i], color, 42, "CHECKPOINT", false)
	_draw_pad(l.start, AMBER, 45, "LAUNCH", false)
	if l.has("cargo"):
		var bay_color := REWARD if world.cargo_delivered else ORANGE
		_draw_pad(l.delivery, bay_color, 59, "DELIVERY  /  <95 m/s", true)
		if world.cargo_attached:
			var midpoint := (world.position + world.cargo_position) * 0.5
			var tether := PackedVector2Array([world.position, midpoint + Vector2(0, 5), world.cargo_position])
			draw_polyline(tether, Color(ORANGE, 0.2), 5, true)
			draw_polyline(tether, ORANGE, 1.3, true)
		if not world.cargo_delivered:
			if world.cargo_attached and world.position.distance_to(l.delivery) < 650:
				_text(l.delivery + Vector2(-85, 100), "CRATE %03d / LIMIT 95" % roundi(world.cargo_velocity.length()),
					13, REWARD if world.cargo_velocity.length() < FlightWorld.LANDING_SPEED else ORANGE)
			var p: Vector2 = world.cargo_position
			draw_rect(Rect2(p - Vector2(12, 12), Vector2(24, 24)), palette.color("#38200e"))
			draw_rect(Rect2(p - Vector2(12, 12), Vector2(24, 24)), ORANGE, false, 2)
			draw_line(p - Vector2(8, 8), p + Vector2(8, 8), ORANGE, 1, true)
			draw_line(p + Vector2(8, -8), p + Vector2(-8, 8), ORANGE, 1, true)
			if not world.cargo_attached:
				draw_arc(p, 64, 0, TAU, 48, Color(ORANGE, 0.2), 1, true)
				_text(p + Vector2(-43, -29), "AUTO-TETHER", 12, ORANGE)
	if world.endless:
		var front := world.storm_front()
		draw_rect(Rect2(front - 300.0, 0, 300.0, 1000.0), Color(EMBER, 0.12))
		draw_line(Vector2(front, 0), Vector2(front, 1000), EMBER, 3, true)
		for y in range(0, 1000, 35):
				draw_polyline(PackedVector2Array([Vector2(front - 12, y), Vector2(front, y + 10),
					Vector2(front - 12, y + 20)]), Color(EMBER, 0.6), 2, true)
		_text(Vector2(front - 95, 145), "THE STORM", 14, EMBER)
	if not world.endless:
		_draw_exit()
	_draw_ghost()
	_draw_particles(self)
	if world.state != FlightWorld.State.DEAD:
		var interpolation := Engine.get_physics_interpolation_fraction()
		var p := world.previous_position.lerp(world.position, interpolation)
		_draw_rocket(p, world.angle, 1.0, world.thrusting and screens.back() == "game",
			world.turning if screens.back() == "game" else 0, 1.0)
	_draw_popups()

func _draw_particles(canvas: CanvasItem, hdr_only := false) -> void:
	for particle: Dictionary in particles:
		if hdr_only:
			var effect: String = particle.get("hdr_effect", "")
			if effect.is_empty() or not progress.data.settings.get("hdr_" + effect + "s", false):
				continue
		var alpha := clampf(float(particle.life) / float(particle.max_life), 0.0, 1.0)
		var color := Color(Color.WHITE if hdr_only else particle.color, alpha)
		var radius := float(particle.radius) * (0.4 + alpha * 0.6)
		var p: Vector2 = particle.position
		if particle.fragment:
			var arm := Vector2.from_angle(visual_time * float(particle.spin)) * radius * 2.5
			canvas.draw_line(p - arm, p + arm, color, 2, true)
			continue
		match str(particle.get("shape", "")):
			"streak":
				var tail: Vector2 = particle.velocity * 0.035
				canvas.draw_line(p - tail, p, Color(color, alpha * 0.25), radius * 2.6, true)
				canvas.draw_line(p - tail, p, color, maxf(1.0, radius), true)
			"flash":
				canvas.draw_circle(p, float(particle.radius) * (2.2 - alpha), Color(color, alpha * 0.25))
				canvas.draw_circle(p, float(particle.radius) * maxf(alpha, 0.35), color)
			"smoke":
				canvas.draw_arc(p, float(particle.radius) * (2.4 - alpha * 1.4), 0, TAU, 18, Color(color, alpha * 0.4), 1, true)
			"wheel":
				var spin := visual_time * float(particle.spin) * 1.6
				canvas.draw_arc(p, 3.6, 0, TAU, 12, color, 1.6, true)
				canvas.draw_line(p - Vector2.from_angle(spin) * 3.6, p + Vector2.from_angle(spin) * 3.6, color, 1, true)
			"panel":
				var arm := Vector2.from_angle(visual_time * float(particle.spin) * 0.5) * float(particle.radius)
				canvas.draw_polyline(PackedVector2Array([p - arm, p + arm.orthogonal() * 0.35, p + arm]), color, 1.4, true)
			_:
				canvas.draw_circle(p, radius * 2.3, Color(color, alpha * 0.06))
				canvas.draw_circle(p, radius, color)
	for ring: Dictionary in rings:
		if hdr_only and (not ring.get("hdr_collision", false) or not progress.data.settings.hdr_collisions):
			continue
		var fraction := 1.0 - float(ring.life) / float(ring.duration)
		var eased := 1.0 - (1.0 - fraction) * (1.0 - fraction)
		canvas.draw_arc(ring.position, lerpf(5.0, float(ring.radius), eased), 0, TAU, 64,
			Color(Color.WHITE if hdr_only else ring.color, (1.0 - fraction) * 0.75), 2, true)

# Tyre marks (in a vacuum, on nothing) and the scorch marks of earlier attempts.
func _draw_ground_marks() -> void:
	for mark: Dictionary in skids:
		draw_line(mark.a, mark.b, Color(MUTED, clampf(float(mark.life) / 2.4, 0.0, 1.0) * 0.5), 1.6, true)
	for i in range(wrecks.size()):
		var p := wrecks[i]
		if not _visible(Rect2(p - Vector2(20, 20), Vector2(40, 40))):
			continue
		var tone := Color(MUTED, 0.6)
		draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), tone, 1.4, true)
		draw_line(p + Vector2(6, -6), p + Vector2(-6, 6), tone, 1.4, true)
		draw_arc(p, 11, 0, TAU, 16, Color(MUTED, 0.25), 1, true)
		if wrecks.size() - i <= 3:
			_text(p + Vector2(-10, 27), "#%d" % (i + 1), 13, Color(MUTED, 0.65))

func _draw_popups() -> void:
	# A live drift clock beside the car: the reward starts the moment you go sideways.
	if style.drifting and world.state == FlightWorld.State.FLYING and screens.back() == "game":
		var label := "POWERSLIDE %.1f" % style.drift_time if style.slide_time >= 0.8 else "DRIFT %.1f" % style.drift_time
		_text(world.position + Vector2(34, 40), label, 14, Color(AMBER, 0.6 + 0.4 * minf(1.0, style.drift_time / 1.2)))
	for popup: Dictionary in popups:
		var fraction := clampf(float(popup.life) / float(popup.duration), 0.0, 1.0)
		var alpha := minf(1.0, fraction * 3.0)
		var p: Vector2 = popup.position
		_text(p, str(popup.text), int(popup.size), Color(popup.color, alpha))
		if not str(popup.detail).is_empty():
			_text(p + Vector2(0, 15), str(popup.detail), 11, Color(MUTED, alpha))

# The onboard computer: ticker, sticky-keys dialog and the driver fault screen. Screen space.
func _draw_teslop() -> void:
	if screens.back() != "game":
		return
	var line := teslop.visible_text()
	if not line.is_empty():
		var alpha := teslop.opacity()
		var origin := Vector2(34, 690)
		draw_line(origin, origin + Vector2(0, 62), Color(AMBER, alpha * 0.7), 2)
		_text(origin + Vector2(12, 13), "TESLOP OS 14.2 //", 13, Color(MUTED, alpha))
		line = line.to_upper()
		var first := line
		var second := ""
		if line.length() > 44:
			var cut := line.rfind(" ", 44)
			first = line.substr(0, cut)
			second = line.substr(cut + 1)
		_text(origin + Vector2(12, 36), first, 17, Color(AMBER, alpha))
		_text(origin + Vector2(12, 58), second, 17, Color(AMBER, alpha))
	if teslop.sticky > 0.0:
		var alpha := clampf(teslop.sticky * 2.0, 0.0, 1.0) * clampf((5.0 - teslop.sticky) * 6.0, 0.0, 1.0)
		var box := Rect2(440, 556, 560, 176)
		draw_rect(box, Color(INK, alpha * 0.94))
		draw_rect(box, Color(AMBER, alpha), false, 1.5)
		draw_rect(Rect2(box.position, Vector2(box.size.x, 30)), Color(AMBER, alpha * 0.22))
		_text(box.position + Vector2(14, 21), "STICKY KEYS", 16, Color(PHOSPHOR, alpha))
		_text(box.position + Vector2(box.size.x - 26, 21), "X", 16, Color(PHOSPHOR, alpha))
		_text(box.position + Vector2(18, 62), "DO YOU WANT TO TURN ON STICKY KEYS?", 19, Color(PHOSPHOR, alpha))
		_text(box.position + Vector2(18, 88), "STICKY KEYS LETS YOU PRESS SHIFT ONE KEY AT A TIME.", 15, Color(MUTED, alpha))
		_text(box.position + Vector2(18, 109), "THIS VEHICLE REQUIRES TWO. DENIED ON YOUR BEHALF.", 15, Color(MUTED, alpha))
		var answered := teslop.sticky < 3.4
		for i in range(2):
			var button := Rect2(box.position + Vector2(292 + i * 128, 128), Vector2(116, 32))
			if answered and i == 0:
				draw_rect(button, Color(AMBER, alpha * 0.3))
			draw_rect(button, Color(AMBER, alpha), false, 1)
			_text(button.position + Vector2(44 if i == 0 else 18, 22), "NO" if i == 0 else "ALSO NO", 16, Color(PHOSPHOR, alpha))
	if teslop.bluescreen > 0.0 and death_timer < _death_span - 0.55 and death_timer > 0.12:
		draw_rect(Rect2(0, 0, 1440, 900), INK)
		draw_rect(Rect2(250, 150, 940, 600), Color(AMBER, 0.06))
		var reveal := int((_death_span - 0.55 - death_timer) * 9.0) + 2
		for i in range(mini(reveal, TeslopOS.BLUESCREEN.size())):
			_text(Vector2(300, 215 + i * 34), TeslopOS.BLUESCREEN[i], 20, PHOSPHOR if i < 4 else AMBER)

func _draw_campaign_hazards(color: Color) -> void:
	for actor: Dictionary in world.hazards:
		var p: Vector2 = actor.position
		var radius := float(actor.radius)
		var lane: Rect2 = actor.lane
		if not _visible((actor.get("arena", lane) as Rect2).merge(Rect2(p - Vector2.ONE * 30, Vector2.ONE * 60)).grow(60)):
			continue
		if actor.kind == "patrol":
			draw_rect(lane, Color(color, 0.18), false, 1)
		elif actor.kind == "asteroid":
			draw_dashed_line(Vector2(lane.get_center().x, lane.position.y),
				Vector2(lane.get_center().x, lane.end.y), Color(color, 0.2), 1, 8, true)
		else:
			draw_dashed_line(Vector2(lane.position.x, lane.get_center().y),
				Vector2(lane.end.x, lane.get_center().y), Color(color, 0.2), 1, 8, true)
		match actor.kind:
			"asteroid":
				_draw_asteroid(p, radius, color, absi(int(lane.position.x) * 11 + int(lane.position.y) * 23))
			"debris":
				var heading := float(actor.time) * 0.9 + float(actor.phase)
				var arm := Vector2.from_angle(heading) * radius * 0.8
				var wing := arm.orthogonal() * 0.35
				var hull := PackedVector2Array([p - arm - wing, p + arm - wing,
					p + arm + wing, p - arm + wing, p - arm - wing])
				draw_colored_polygon(hull, INK)
				draw_polyline(hull, color, 2, true)
				draw_line(p - wing * 2, p + wing * 2, color, 2, true)
				draw_circle(p + wing * 2.5, 2, color)
			"patrol":
				var diamond := PackedVector2Array([p + Vector2(0, -radius), p + Vector2(radius, 0),
					p + Vector2(0, radius), p - Vector2(radius, 0), p + Vector2(0, -radius)])
				draw_colored_polygon(diamond, INK)
				draw_polyline(diamond, color, 2, true)
				draw_circle(p, 5, color)
			"rival":
				var hull := PackedVector2Array([p + Vector2(radius, 0), p + Vector2(-radius * 0.7, -radius * 0.7),
					p + Vector2(-radius * 0.3, 0), p + Vector2(-radius * 0.7, radius * 0.7),
					p + Vector2(radius, 0)])
				draw_colored_polygon(hull, INK)
				draw_polyline(hull, color, 2, true)
				draw_arc(p, radius * 0.45, -PI * 0.5, PI * 0.5, 12, color, 2, true)
				if actor.bonus_owner.is_empty():
					_draw_collectible(actor.bonus_position, 11, 0.0, REWARD)
					_text(actor.bonus_position + Vector2(-65, -24), "SALVAGE +400" if world.endless else "SALVAGE / +8% FUEL", 11, REWARD)
			"interceptor":
				var direction: Vector2 = (actor.target - p).normalized()
				if direction == Vector2.ZERO:
					direction = Vector2.RIGHT
				var side := direction.orthogonal()
				var hull := PackedVector2Array([p + direction * radius, p - direction * radius * 0.7 - side * radius * 0.7,
					p - direction * radius * 0.7 + side * radius * 0.7, p + direction * radius])
				draw_colored_polygon(hull, INK)
				draw_polyline(hull, color, 2, true)
				if actor.state == "warning":
					draw_dashed_line(p, actor.target, color, 2, 8, true)
					draw_arc(p, radius + 8 + 12 * clampf(actor.timer / 1.2, 0, 1),
						0, TAU, 32, color, 2, true)
					draw_circle(actor.target, 5, color, false, 2, true)

func _draw_flow_guides(level: Dictionary) -> void:
	for guide: Dictionary in level.get("guides", []):
		var p: Vector2 = guide.position
		if not _visible(Rect2(p - Vector2(220, 100), Vector2(440, 200))):
			continue
		var direction: Vector2 = guide.direction
		var side := direction.orthogonal()
		var color := AMBER if guide.kind == "brake" else MUTED
		if guide.kind == "brake":
			for index in range(3):
				var center := p - direction * float(index * 24)
				draw_line(center - side * 65, center + side * 65, Color(color, 0.35), 2, true)
		else:
			draw_polyline(PackedVector2Array([p - direction * 14 - side * 14,
				p + direction * 14, p - direction * 14 + side * 14]), Color(color, 0.5), 2, true)
		_text(p + Vector2(-130, -70), guide.label, 12, color)

func _visible(rect: Rect2) -> bool:
	return Rect2(camera_center - Vector2(800, 540) / zoom, Vector2(1600, 1080) / zoom).intersects(rect)

func _art_colors(hazard: Variant = null) -> Dictionary:
	return {"ink": palette.color("#21140d"), "line": PHOSPHOR, "body": AMBER,
		"accent": ORANGE if hazard == null else hazard}

func _draw_wall(rect: Rect2, color: Color) -> void:
	var colors := _art_colors(color)
	colors.ink = palette.color("#27180f")
	VectorArt.girder(self, rect, colors)

func _draw_satellite(rect: Rect2, color: Color) -> void:
	# Keep the complete lethal rectangle visible, including the narrow array supports.
	draw_rect(rect, palette.color("#1c140d"))
	draw_rect(rect, Color(color, 0.5), false, 1.5)
	var center := rect.get_center()
	var bus_height := minf(32.0, rect.size.y * 0.18)
	var wing_height := (rect.size.y - bus_height - 16.0) * 0.5
	draw_line(Vector2(center.x, rect.position.y), Vector2(center.x, rect.end.y), Color(color, 0.7), 2, true)
	_draw_solar_array(Rect2(rect.position, Vector2(rect.size.x, wing_height)), color)
	_draw_solar_array(Rect2(Vector2(rect.position.x, rect.end.y - wing_height),
		Vector2(rect.size.x, wing_height)), color)
	for direction: float in [-1.0, 1.0]:
		var anchor := center + Vector2(0, direction * (bus_height * 0.5 + 8.0))
		for side: float in [-1.0, 1.0]:
			draw_line(anchor, center + Vector2(side * rect.size.x * 0.29, direction * bus_height * 0.35),
				Color(PHOSPHOR, 0.65), 1, true)
	var bus := Rect2(center - Vector2(rect.size.x * 0.29, bus_height * 0.5),
		Vector2(rect.size.x * 0.58, bus_height))
	draw_rect(bus, palette.color("#594020"))
	draw_rect(bus, Color(PHOSPHOR, 0.85), false, 1.5)
	draw_line(Vector2(center.x, bus.position.y + 3), Vector2(center.x, bus.end.y - 3), Color(color, 0.8), 1, true)
	draw_line(Vector2(bus.position.x + 2, center.y), Vector2(bus.end.x - 2, center.y), Color(PHOSPHOR, 0.6), 1, true)
	for direction: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var dish := center + Vector2(side * (rect.size.x * 0.5 - 3.5), direction * bus_height * 0.25)
			draw_circle(dish, 2.5, palette.color("#48311a"))
			draw_arc(dish, 2.5, -PI * 0.8, PI * 0.8, 10, PHOSPHOR, 1, true)

func _draw_solar_array(rect: Rect2, color: Color) -> void:
	draw_rect(rect, palette.color("#302719"))
	draw_rect(rect.grow(-2), palette.color("#19160f"))
	draw_rect(rect, Color(color, 0.85), false, 1.5)
	for column in range(1, 3):
		var x := rect.position.x + rect.size.x * column / 3.0
		draw_line(Vector2(x, rect.position.y + 1), Vector2(x, rect.end.y - 1), Color(PHOSPHOR, 0.35), 0.8, true)
	var y := rect.position.y + 12.0
	while y < rect.end.y - 2.0:
		draw_line(Vector2(rect.position.x + 1, y), Vector2(rect.end.x - 1, y), Color(color, 0.6), 0.8, true)
		y += 12.0

func _draw_asteroid(p: Vector2, radius: float, color: Color, key := -1) -> void:
	VectorArt.asteroid(self, p, radius, _art_colors(color), key if key >= 0 else int(radius * 7.0), visual_time)

func _draw_collectible(p: Vector2, radius: float, spin: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(8):
		var a := spin * 0.25 + i * TAU / 8.0
		points.append(p + Vector2.from_angle(a) * radius * (1.0 if i % 2 == 0 else 0.35))
	draw_circle(p, radius * 2.4, Color(color, 0.035))
	draw_circle(p, radius * 1.65, Color(color, 0.065))
	draw_colored_polygon(points, Color(color, 0.18))
	points.append(points[0])
	draw_polyline(points, color, 1.5, true)
	draw_circle(p, 2, STARLIGHT)

func _draw_pad(p: Vector2, color: Color, radius: float, label: String, dashed: bool) -> void:
	draw_circle(p, radius, Color(color, 0.035))
	if dashed:
		for i in range(12):
			var angle := i * TAU / 12.0
			draw_arc(p, radius, angle, angle + 0.27, 8, Color(color, 0.65), 1.5, true)
	else:
		draw_arc(p, radius, 0, TAU, 48, Color(color, 0.23), 1.5, true)
	draw_line(p - Vector2(9, 0), p + Vector2(9, 0), Color(color, 0.4), 1, true)
	draw_line(p - Vector2(0, 9), p + Vector2(0, 9), Color(color, 0.4), 1, true)
	_text(p + Vector2(-radius, radius + 24), label, 12, Color(color, 0.75))

func _draw_exit() -> void:
	var p: Vector2 = world.level.exit
	var color := REWARD if world.cargo_delivered and world.collected_count() >= 3 else MUTED
	var radius := 43.0
	var pulse := 1.0 if progress.data.settings.reduced_motion else 1.0 + sin(visual_time * 2.0) * 0.025
	draw_circle(p, radius * 1.4, Color(color, 0.035))
	draw_circle(p, radius * 0.9, Color(color, 0.06))
	for i in range(3):
		draw_arc(p, (radius + i * 10.0) * pulse, -visual_time * 0.2 + i, -visual_time * 0.2 + i + 4.5,
			64, Color(color, 0.8 - i * 0.3), 2 if i == 0 else 1, true)
	# An unlocked exit advertises itself with a slow lighthouse sweep.
	if color == REWARD and not progress.data.settings.reduced_motion:
		for i in range(8):
			var ray := Vector2.from_angle(visual_time * 0.5 + i * TAU / 8.0)
			draw_line(p + ray * (radius + 30.0), p + ray * (radius + 44.0 + 8.0 * sin(visual_time * 3.0 + i)),
				Color(color, 0.45), 1.5, true)
	for i in range(3):
		var x := p.x - 10 + i * 9
		draw_polyline(PackedVector2Array([Vector2(x - 4, p.y - 7), Vector2(x + 3, p.y),
			Vector2(x - 4, p.y + 7)]), color, 1.5, true)
	var label := "EXIT / STARS %d/3" % world.collected_count() if world.collected_count() < 3 else "EXIT / LOCKED" if not world.cargo_delivered else "LAND / <95 m/s" if world.level.precision else "EXIT / GO GO GO"
	_text(p + Vector2(-54, 84), label, 12, color)
	if world.level.precision:
		draw_polyline(PackedVector2Array([p + Vector2(-430, -130), p + Vector2(-90, -70),
			p + Vector2(-90, 70), p + Vector2(-430, 130)]), Color(color, 0.18), 1.5, true)
		if world.position.distance_to(p) < 650:
			_text(p + Vector2(-65, 110), "APPROACH %03d / LIMIT 95" % roundi(world.velocity.length()), 13,
				REWARD if world.velocity.length() < FlightWorld.LANDING_SPEED else ORANGE)

func _draw_ghost() -> void:
	if world.endless or not progress.data.settings.ghost:
		return
	ghost_cursor = _draw_ghost_run(best_ghost, ghost_cursor)

func _draw_ghost_run(samples: Array, cursor: int) -> int:
	if samples.is_empty():
		return 0
	while cursor + 1 < samples.size() and float(samples[cursor + 1][0]) <= world.elapsed:
		cursor += 1
	if cursor < samples.size() - 1:
		var a: Array = samples[cursor]
		var b: Array = samples[cursor + 1]
		var t := clampf((world.elapsed - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0, 1)
		var p := Vector2(float(a[1]), float(a[2])).lerp(Vector2(float(b[1]), float(b[2])), t)
		var heading := lerp_angle(float(a[3]), float(b[3]), t)
		var forward := Vector2.from_angle(heading)
		var side := forward.orthogonal()
		var size := VectorArt.CAR_SCALE
		var color := REWARD
		var hull := PackedVector2Array()
		for v: Vector2 in VectorArt.BODY:
			hull.append(p + (forward * v.x + side * v.y) * size)
		for i in range(VectorArt.BODY.size() - 2, -1, -1):
			hull.append(p + (forward * VectorArt.BODY[i].x - side * VectorArt.BODY[i].y) * size)
		draw_polyline(hull, Color(color, 0.45), 1.5, true)
		draw_arc(p, 29, 0, TAU, 32, Color(color, 0.35), 1, true)
		_text(p + Vector2(-28, 48), "ALL STARS", 12, Color(color, 0.7))
	return cursor

func _draw_rocket(p: Vector2, heading: float, scale_value: float, thrust: bool, turn: int, alpha: float) -> void:
	var colors := _art_colors()
	colors.ink = palette.color("#302010")
	var live: bool = screens.back() == "game" and world.state == FlightWorld.State.FLYING
	var braking: bool = thrust and live and world.velocity.length() > 30.0 \
		and Vector2.from_angle(heading).dot(world.velocity.normalized()) < -0.5
	scale_value *= VectorArt.CAR_SCALE
	VectorArt.roadster(self, p, heading, scale_value, colors, {"turn": turn, "alpha": alpha,
		"time": visual_time, "brake": braking, "beams": alpha >= 1.0,
		"hazard": live and not flight_started and teslop.hazard_lights()})
	_draw_rocket_jets(self, p, heading, scale_value / VectorArt.CAR_SCALE, thrust, turn, alpha)

func _draw_rocket_jets(canvas: CanvasItem, p: Vector2, heading: float, scale_value: float,
		thrust: bool, turn: int, alpha: float, mask := false) -> void:
	scale_value *= VectorArt.CAR_SCALE
	var forward := Vector2.from_angle(heading)
	var side := forward.orthogonal()
	var back := p - forward * 17.5 * scale_value
	if thrust:
		var flutter := 0.8 + 0.2 * sin(visual_time * 83.0)
		# One merged plume behind the twin boosters, with a hot core at each nozzle.
		var plume := PackedVector2Array([back + side * 5.8 * scale_value,
			back - forward * (27 * flutter) * scale_value, back - side * 5.8 * scale_value])
		canvas.draw_colored_polygon(plume, Color(Color.WHITE if mask else ORANGE, alpha * (1.0 if mask else 0.6)))
		for nozzle: Vector2 in VectorArt.nozzles(p, heading, scale_value):
			canvas.draw_line(nozzle, nozzle - forward * 15 * flutter * scale_value,
				Color(Color.WHITE if mask else PHOSPHOR, alpha), 2.2 * scale_value, true)
		if not mask:
			canvas.draw_line(back - forward * 26 * flutter * scale_value, back - forward * (38 + 6 * sin(visual_time * 51.0)) * scale_value,
				Color(ORANGE, alpha * 0.35), 1.5 * scale_value, true)
	if turn != 0:
		var jet_p := p + side * turn * 9 * scale_value - forward * 5 * scale_value
		canvas.draw_line(jet_p, jet_p + side * turn * 9 * scale_value,
			Color(Color.WHITE if mask else AMBER, alpha * 0.9), 2 * scale_value, true)

func _draw_navigation() -> void:
	if screens.back() != "game" or world.endless:
		return
	var target: Vector2 = world.level.exit
	var label := "EXIT"
	if world.level.has("cargo") and not world.cargo_delivered:
		target = world.level.delivery if world.cargo_attached else world.cargo_position
		label = "DELIVERY" if world.cargo_attached else "CARGO"
	elif world.collected_count() < 3:
		var nearest := INF
		for index in range(world.level.stars.size()):
			if world.stars_taken[index]:
				continue
			var pickup := world.star_position(index)
			var distance := world.position.distance_squared_to(pickup)
			if distance < nearest:
				nearest = distance
				target = pickup
				label = "STAR"
	var screen_target := (target - camera_center) * zoom + Vector2(720, 450)
	var inset := Rect2(65, 155, 1310, 550)
	if not inset.has_point(screen_target):
		var p := screen_target.clamp(inset.position, inset.end)
		var direction := (screen_target - Vector2(720, 450)).normalized()
		var side := direction.orthogonal()
		draw_colored_polygon(PackedVector2Array([p + direction * 12,
			p - direction * 7 + side * 6, p - direction * 7 - side * 6]), AMBER)
		_text(p + Vector2(-35, 30), "%s / %dm" % [label, int(world.position.distance_to(target))], 12, AMBER)

func _text(p: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(VectorFont.font(), p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
