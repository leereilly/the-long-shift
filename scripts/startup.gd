class_name FlightStartup
extends Control

# The campaign opening: a public triumph, a private consequence, a way home, then the catch.
# Each Scene is one shot. Shots advance on their own, with Space / Right / Left to browse
# and a held Esc to skip. Story audio is mixed per frame from the shot clock so every cut,
# advance, or skip leaves nothing behind.

signal finished()
signal identity_selected()

enum Scene { LAUNCH_NEWS, ADRIFT, RETURN_NEWS, ELIGIBLE, UPDATE, TERMINAL, COMPLETE }

const NEWSCASTER_LAUNCH := preload("res://assets/story/newscaster1.png")
const NEWSCASTER_FLYING_CAR := preload("res://assets/story/newscaster2.png")
const ROADSTER_LAUNCH := preload("res://assets/story/roadster2.png")
const ROADSTER_FLYING_CAR := preload("res://assets/story/roadster3.png")
const ADRIFT_ROADSTER := preload("res://assets/story/drifting-roadster.webp")
const EARTH := preload("res://assets/story/earth.svg")
const ADRIFT_ROADSTER_WIDTH := 210.0

const LAUNCH_BADGE := "LIVE  /  FEB 6, 2018"
const RETURN_BADGE := "YEARS LATER"
const LAUNCH_HEADLINE := "TESLOP ROADSTER LAUNCHED INTO DEEP SPACE  /  FEB 6, 2018"
const RETURN_HEADLINE := "TESLOP ANNOUNCES ROCKET-POWERED CARS"
const LAUNCH_CAPTIONS := ["ANOL MUSK has successfully launched a TESLOP into space.",
	"There are currently no plans to bring it back."]
const RETURN_CAPTIONS := ["TESLOP announces rocket-powered cars.",
	"Existing owners may receive the upgrade through a software update."]
const EXISTING_OWNERS := "Existing owners"
const DASHBOARD_LOST := ["DESTINATION: NOT SET", "RETURN ROUTE: NOT FOUND"]
const ELIGIBLE_MESSAGE := "YOUR VEHICLE IS ELIGIBLE."
const THRUSTERS_ONLINE := "ROCKET THRUSTERS: ONLINE"
const BRAKES_UNSUPPORTED := "BRAKES: NOT SUPPORTED"
const MISSION_LINES := ["Your shift is up, Starman.", "Come home.",
	"Collect some Starleak debris along the way. Anol Musk will appreciate this."]
const HOME_MESSAGE := "Your shift is up, Starman. Come home. Collect some Starleak debris along the way. Anol Musk will appreciate this."
const PILOT_REPLY := "You got it, sir! Smoke me a kipper. I'll be back for breakfast."
const UPDATE_SYSTEMS := [
	["TESLOP", FlightInterface.TESLOP_LOGO, "Motor systems online"],
	["STARLEAK", FlightInterface.STARLEAK_LOGO, "Uplink online"],
	["SPACEFLEX", FlightInterface.SPACEFLEX_LOGO, "Rocket upgrade installing"],
]

# Shot lengths and beats, in seconds from the start of each shot.
const LAUNCH_NEWS_DURATION := 7.5
const LAUNCH_CAPTION_TIMES := [0.6, 3.4]
const ADRIFT_DURATION := 9.4
const BROADCAST_FADE := 0.8
const STATIC_END := 2.0
const COUNTER_TIME := 3.0
const COUNTER_ROLL := 1.0
const DASHBOARD_TIMES := [5.0, 6.0]
# A faint incoming crackle under the last of the lonely hold, before the picture changes.
const SIGNAL_LEAD := 0.9
const RETURN_NEWS_DURATION := 8.6
const SIGNAL_RESOLVE := 1.2
const RETURN_CAPTION_TIMES := [1.6, 3.8]
const OWNERS_BEAT := 1.1
const ELIGIBLE_DURATION := 3.6
const ELIGIBLE_TIME := 1.2
const UPDATE_DURATION := 8.2
const UPDATE_BOOT := 4.6
const THRUSTERS_TIME := 5.0
const BRAKES_TIME := 6.2
const MISSION_TIMES := [0.4, 1.6, 3.4]
const MISSION_READY := 5.8
const REPLY_HOLD := 2.5
const SPACE_SPAN := ADRIFT_DURATION + ELIGIBLE_DURATION
const LOCATION_FONT_SIZE := 24
const CAPTION_FONT_SIZE := 26
const CHARACTERS_PER_SECOND := 18.0
const SKIP_HINT := "LEFT / RIGHT: SCENES / SPACE: NEXT SCENE / HOLD ESC: SKIP INTRO"
const SKIP_HOLD := 0.8

var INK := Color("#120b08")
var AMBER := Color("#ffb32e")
var TEXT := Color("#ffe1a3")
var MUTED := Color("#c6945d")
var palette := FlightPalette.new()

var reduced_motion := false
var broadcast_crt_enabled := true
var touch_controls := false
var pilot: GitHubPilot
var audio: FlightSynth
var identity_prompt: CampaignPilotPrompt
var identity_confirmed := false
var _reuse_identity := false
var cutscene := Scene.LAUNCH_NEWS
var skip_hint: Label
var _next_button: Button
var captions: Array[Control] = []
var adrift_label: Label
var adrift_car: TextureRect
var dashboard: PanelContainer
var dashboard_lines: Array[Label] = []
var update_progress: ProgressBar
var update_status: Label
var update_logo: TextureRect
var update_lines: Array[Label] = []
var mission_message: VBoxContainer
var mission_lines: Array[Label] = []
var terminal_prompt: Label
var reply_sender: Label
var reply_text: Label
var _identity_slot: VBoxContainer
var _reply_slot: VBoxContainer
var _reply_elapsed := 0.0
var _reply_done_at := -1.0
var _counter_title: Label
var _static_overlay: Control
var _update_index := -1
var _page: Control
var _elapsed := 0.0
var _space_down := false
var _escape_down := false
var _escape_held := 0.0
var _broadcast: FlightBroadcast
var _cues: Dictionary = {}
var _stars: Array[Dictionary] = []
var _mono := SystemFont.new()

func _ready() -> void:
	_reuse_identity = pilot != null and not pilot.login.is_empty()
	identity_confirmed = identity_confirmed or _reuse_identity
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mono.font_names = PackedStringArray(["Menlo", "DejaVu Sans Mono", "monospace"])
	var theme_resource := Theme.new()
	theme_resource.default_font = _mono
	theme = theme_resource
	var rng := RandomNumberGenerator.new()
	rng.seed = 2018
	for band: Array in [[140, 0.15, 0.6, 0.12, 0.45], [60, 0.5, 1.1, 0.3, 0.7], [14, 1.2, 1.9, 0.6, 0.95]]:
		for i in range(int(band[0])):
			_stars.append({"position": Vector2(rng.randf_range(0, 1440), rng.randf_range(0, 900)),
				"depth": rng.randf_range(band[1], band[2]), "size": rng.randf_range(0.6, 1.6) * float(band[2]),
				"alpha": rng.randf_range(band[3], band[4]), "phase": rng.randf() * TAU})
	_show_cutscene()

func _exit_tree() -> void:
	if is_instance_valid(audio):
		audio.stop_story_audio()

func apply_palette(value: FlightPalette) -> void:
	palette = value
	INK = palette.background
	AMBER = palette.primary
	TEXT = palette.color("#ffe1a3")
	MUTED = palette.color("#c6945d")

func _label(value: String, font_size: int, color: Variant = null) -> Label:
	var label := Label.new()
	label.text = FlightInterface.control_text(value, touch_controls)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT if color == null else color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _panel(parent: Node, border: Variant = null, fill: Variant = null) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = INK if fill == null else fill
	style.border_color = AMBER if border == null else border
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _row(parent: Node, left: String, right: String, font_size := 16) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(_label(left, font_size, AMBER))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(_label(right, font_size, MUTED))
	return row

func _show_cutscene() -> void:
	if is_instance_valid(_page):
		remove_child(_page)
		_page.queue_free()
	if is_instance_valid(audio):
		audio.stop_story_audio()
	captions.clear()
	dashboard_lines.clear()
	update_lines.clear()
	mission_lines.clear()
	adrift_label = null
	adrift_car = null
	dashboard = null
	update_progress = null
	update_status = null
	update_logo = null
	mission_message = null
	terminal_prompt = null
	_identity_slot = null
	reply_sender = null
	reply_text = null
	_reply_slot = null
	_reply_elapsed = 0.0
	_reply_done_at = -1.0
	_counter_title = null
	_static_overlay = null
	_broadcast = null
	_update_index = -1
	_cues.clear()
	_elapsed = 0.0
	_page = MarginContainer.new()
	_page.name = "StoryShot"
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "right"]:
		_page.add_theme_constant_override("margin_" + edge, 54)
	for edge: String in ["top", "bottom"]:
		_page.add_theme_constant_override("margin_" + edge, 32)
	add_child(_page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_page.add_child(column)
	skip_hint = _label(SKIP_HINT, 15, MUTED)
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_button = Button.new()
	_next_button.name = "NextScene"
	_next_button.text = "NEXT SCENE"
	_next_button.visible = false
	_next_button.pressed.connect(continue_scene)
	match cutscene:
		Scene.LAUNCH_NEWS:
			_build_news(column, NEWSCASTER_LAUNCH, ROADSTER_LAUNCH, LAUNCH_HEADLINE, LAUNCH_BADGE,
				"Roadster in space", LAUNCH_CAPTIONS)
		Scene.ADRIFT, Scene.ELIGIBLE:
			_build_space(column)
		Scene.RETURN_NEWS:
			_build_news(column, NEWSCASTER_FLYING_CAR, ROADSTER_FLYING_CAR, RETURN_HEADLINE, RETURN_BADGE,
				"Flying-car demonstration", RETURN_CAPTIONS)
		Scene.UPDATE:
			_build_update(column)
		Scene.TERMINAL:
			_build_installation(column)
	var footer := column
	if cutscene != Scene.TERMINAL:
		# Keep the shot framed in the same place when the continue control appears.
		footer = VBoxContainer.new()
		footer.custom_minimum_size.y = 60 if touch_controls else 24
		column.add_child(footer)
	footer.add_child(skip_hint)
	footer.add_child(_next_button)
	_update_shot(0.0)
	_refresh_prompt()
	queue_redraw()

# --- Shots ---

func _build_news(column: VBoxContainer, anchor: Texture2D, feature: Texture2D, headline: String,
		badge: String, description: String, lines: Array) -> void:
	_broadcast = FlightBroadcast.new()
	_broadcast.palette = palette
	_broadcast.anchor_texture = anchor
	_broadcast.headline = headline
	_broadcast.badge = badge
	_broadcast.reduced_motion = reduced_motion
	_broadcast.crt_enabled = broadcast_crt_enabled
	_broadcast.set_feature_photo(feature, description)
	column.add_child(_broadcast)
	var block := VBoxContainer.new()
	block.name = "BroadcastCaptions"
	block.custom_minimum_size.y = 84
	block.add_theme_constant_override("separation", 6)
	column.add_child(block)
	for index in range(lines.size()):
		var text: String = lines[index]
		var caption := RichTextLabel.new()
		caption.name = "Caption%d" % (index + 1)
		caption.bbcode_enabled = true
		caption.fit_content = true
		caption.scroll_active = false
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_theme_font_size_override("normal_font_size", CAPTION_FONT_SIZE)
		caption.add_theme_color_override("default_color", TEXT)
		if text.begins_with(EXISTING_OWNERS):
			caption.text = "[color=#%s]%s[/color]%s" % [AMBER.to_html(false), EXISTING_OWNERS,
				text.substr(EXISTING_OWNERS.length())]
		else:
			caption.text = text
		caption.accessibility_name = text
		# Hidden captions keep their space so revealed text never moves.
		caption.modulate.a = 0.0
		block.add_child(caption)
		captions.append(caption)
	if cutscene == Scene.RETURN_NEWS:
		_static_overlay = Control.new()
		_static_overlay.name = "SignalStatic"
		_static_overlay.top_level = true
		_static_overlay.size = Vector2(1440, 900)
		_static_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_static_overlay.draw.connect(_draw_static)
		_page.add_child(_static_overlay)

func _build_space(column: VBoxContainer) -> void:
	var surface := Control.new()
	surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(surface)
	adrift_car = TextureRect.new()
	adrift_car.name = "AdriftRoadster"
	adrift_car.texture = ADRIFT_ROADSTER
	adrift_car.flip_h = true
	adrift_car.material = palette.artwork_material(true)
	adrift_car.accessibility_name = "A roadster drifting through space"
	adrift_car.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	adrift_car.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	adrift_car.mouse_filter = Control.MOUSE_FILTER_IGNORE
	adrift_car.size = Vector2(ADRIFT_ROADSTER_WIDTH,
		ADRIFT_ROADSTER_WIDTH * ADRIFT_ROADSTER.get_height() / ADRIFT_ROADSTER.get_width())
	adrift_car.pivot_offset = adrift_car.size * 0.5
	# Top level keeps it out of the page's margin layout while drawing in screen coordinates.
	adrift_car.top_level = true
	_page.add_child(adrift_car)
	if cutscene == Scene.ADRIFT:
		var counter := VBoxContainer.new()
		counter.name = "AdriftCounter"
		counter.position = Vector2(86, 76)
		counter.top_level = true
		counter.add_theme_constant_override("separation", 6)
		_page.add_child(counter)
		_counter_title = _label("TIME ADRIFT SINCE LAUNCH", 18, MUTED)
		counter.add_child(_counter_title)
		adrift_label = _label("", 40, TEXT)
		adrift_label.name = "AdriftDuration"
		counter.add_child(adrift_label)
		counter.modulate.a = 0.0
	dashboard = _panel(_page, Color(MUTED, 0.5), Color(INK, 0.88))
	dashboard.name = "Dashboard"
	dashboard.top_level = true
	dashboard.position = Vector2(470, 640)
	dashboard.custom_minimum_size = Vector2(500, 0)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 10)
	dashboard.add_child(lines)
	var heading := _label("TESLOP / ROADSTERV1 / NAVIGATION", 14, Color(MUTED, 0.7))
	heading.name = "DashboardHeading"
	lines.add_child(heading)
	var texts: Array = DASHBOARD_LOST if cutscene == Scene.ADRIFT else [ELIGIBLE_MESSAGE]
	for text: String in texts:
		var line := _label(text, 30, TEXT)
		line.name = "DashboardLine%d" % (dashboard_lines.size() + 1)
		# Reserve the line so later reveals never shift earlier ones.
		line.modulate.a = 0.0
		lines.add_child(line)
		dashboard_lines.append(line)
	if cutscene == Scene.ELIGIBLE:
		# Until it lights up, the dashboard shows the same dim verdict as before.
		var stale := _label(DASHBOARD_LOST[1], 30, Color(MUTED, 0.45))
		stale.name = "DashboardStale"
		lines.add_child(stale)
		dashboard_lines[0].hide()
		dashboard_lines[0].add_theme_color_override("font_color", AMBER)
	dashboard.modulate.a = 0.0

func _build_update(column: VBoxContainer) -> void:
	_row(column, "TESLOP / FLIGHT SYSTEMS", "ROADSTERV1 / ROCKET UPGRADE")
	var screen := _panel(column, MUTED)
	screen.name = "UpdateScreen"
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var center := CenterContainer.new()
	screen.add_child(center)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 820
	content.add_theme_constant_override("separation", 20)
	center.add_child(content)
	update_logo = TextureRect.new()
	update_logo.name = "UpdateLogo"
	update_logo.custom_minimum_size = Vector2(0, 120)
	update_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	update_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	update_logo.material = palette.artwork_material()
	update_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(update_logo)
	update_status = _label("", 26, TEXT)
	update_status.name = "UpdateStatus"
	update_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(update_status)
	update_progress = ProgressBar.new()
	update_progress.name = "UpdateProgress"
	update_progress.custom_minimum_size.y = 22
	update_progress.show_percentage = false
	update_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = INK
	background.border_color = MUTED
	background.set_border_width_all(1)
	update_progress.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = AMBER
	update_progress.add_theme_stylebox_override("fill", fill)
	content.add_child(update_progress)
	for text: String in [THRUSTERS_ONLINE, BRAKES_UNSUPPORTED]:
		var line := _label(text, 34, AMBER if text == THRUSTERS_ONLINE else TEXT)
		line.name = "UpdateLine%d" % (update_lines.size() + 1)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.modulate.a = 0.0
		content.add_child(line)
		update_lines.append(line)

func _build_installation(column: VBoxContainer) -> void:
	_row(column, "TESLOP / FLIGHT SYSTEMS", "ROADSTERV1 / MESSAGES")
	var terminal := _panel(column, MUTED)
	terminal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	terminal.add_child(content)
	var shell_row := _row(content, "starman@roadsterv1:~$", "TESLOP / SECURE UPLINK", 22)
	terminal_prompt = shell_row.get_child(0) as Label
	terminal_prompt.name = "TerminalPrompt"
	_update_terminal_prompt()
	mission_message = VBoxContainer.new()
	mission_message.name = "MissionMessage"
	mission_message.add_theme_constant_override("separation", 10)
	content.add_child(mission_message)
	mission_message.add_child(_label("Message from @anolmusk:", 20, AMBER))
	for index in range(MISSION_LINES.size()):
		var line := _label(MISSION_LINES[index], 40 if index == 1 else 28, AMBER if index == 1 else TEXT)
		line.name = ["MissionGreeting", "MissionComeHome", "HomeMessage"][index]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.modulate.a = 0.0
		mission_message.add_child(line)
		mission_lines.append(line)
	_identity_slot = VBoxContainer.new()
	_identity_slot.name = "InstallationIdentity"
	_identity_slot.hide()
	content.add_child(_identity_slot)
	_reply_slot = VBoxContainer.new()
	_reply_slot.add_theme_constant_override("separation", 8)
	_reply_slot.hide()
	content.add_child(_reply_slot)
	reply_sender = _label("", 20, AMBER)
	reply_sender.name = "ReplySender"
	_reply_slot.add_child(reply_sender)
	reply_text = _label(PILOT_REPLY, 20)
	reply_text.name = "PilotReply"
	reply_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reply_slot.add_child(reply_text)

func _update_terminal_prompt() -> void:
	var handle := pilot.login if pilot != null and not pilot.login.is_empty() else "starman"
	terminal_prompt.text = "%s@roadsterv1:~$" % handle

# --- Per-frame shot state ---

# Reduced motion shows every shot's settled state: no drift, flicker, count-up, or typing.
func _beat(at: float) -> bool:
	return reduced_motion or _elapsed >= at

func _fade(at: float, span := 0.35) -> float:
	return 1.0 if reduced_motion else smoothstep(at, at + span, _elapsed)

func _update_shot(dt: float) -> void:
	match cutscene:
		Scene.LAUNCH_NEWS, Scene.RETURN_NEWS:
			var times: Array = LAUNCH_CAPTION_TIMES if cutscene == Scene.LAUNCH_NEWS else RETURN_CAPTION_TIMES
			for index in range(captions.size()):
				captions[index].modulate.a = 1.0 if _beat(times[index]) else 0.0
			if cutscene == Scene.RETURN_NEWS and captions.size() > 1:
				# "Existing owners" lands on its own before the rest of the sentence.
				var owners := captions[1] as RichTextLabel
				owners.visible_characters = EXISTING_OWNERS.length() \
					if not reduced_motion and _elapsed < float(times[1]) + OWNERS_BEAT else -1
			if is_instance_valid(_broadcast):
				_broadcast.set_elapsed(_elapsed)
				_broadcast.modulate.a = 1.0 if cutscene == Scene.LAUNCH_NEWS or reduced_motion \
					else smoothstep(SIGNAL_RESOLVE * 0.3, SIGNAL_RESOLVE, _elapsed)
			if is_instance_valid(_static_overlay):
				_static_overlay.visible = not reduced_motion and _elapsed < SIGNAL_RESOLVE
				_static_overlay.queue_redraw()
		Scene.ADRIFT:
			_update_car()
			if is_instance_valid(adrift_label):
				(adrift_label.get_parent() as Control).modulate.a = _fade(COUNTER_TIME, 0.6)
				adrift_label.text = adrift_counter(Time.get_datetime_dict_from_system(true),
					1.0 if reduced_motion else clampf((_elapsed - COUNTER_TIME) / COUNTER_ROLL, 0.0, 1.0))
			dashboard.modulate.a = _fade(DASHBOARD_TIMES[0] - 0.4, 0.4)
			for index in range(dashboard_lines.size()):
				dashboard_lines[index].modulate.a = 1.0 if _beat(DASHBOARD_TIMES[index]) else 0.0
		Scene.ELIGIBLE:
			_update_car()
			dashboard.modulate.a = 1.0
			var lit := _beat(ELIGIBLE_TIME)
			dashboard_lines[0].visible = lit
			dashboard_lines[0].modulate.a = 1.0 if lit else 0.0
			var stale := dashboard.find_child("DashboardStale", true, false) as Control
			if stale != null:
				stale.visible = not lit
			var glow := _fade(ELIGIBLE_TIME, 0.6) if lit else 0.0
			var style := dashboard.get_theme_stylebox("panel") as StyleBoxFlat
			style.border_color = Color(MUTED, 0.5).lerp(AMBER, glow)
			style.bg_color = Color(INK, 0.88).lerp(Color(INK.lerp(AMBER, 0.16), 0.94), glow)
			style.shadow_color = Color(AMBER, 0.35 * glow)
			style.shadow_size = roundi(18.0 * glow)
		Scene.UPDATE:
			var boot := 1.0 if reduced_motion else clampf((_elapsed - 0.3) / (UPDATE_BOOT - 0.3), 0.0, 1.0)
			update_progress.value = roundf(boot * 100.0)
			var index := mini(int(boot * UPDATE_SYSTEMS.size()), UPDATE_SYSTEMS.size() - 1)
			if index != _update_index:
				_update_index = index
				var system: Array = UPDATE_SYSTEMS[index]
				update_logo.texture = FlightInterface.cropped_logo(system[1])
				update_logo.accessibility_name = system[0]
			update_status.text = "Rocket upgrade installed. 100%" if boot >= 1.0 \
				else "%s... %d%%" % [UPDATE_SYSTEMS[index][2], roundi(boot * 100.0)]
			update_lines[0].modulate.a = 1.0 if _beat(THRUSTERS_TIME) else 0.0
			update_lines[1].modulate.a = 1.0 if _beat(BRAKES_TIME) else 0.0
		Scene.TERMINAL:
			for index in range(mission_lines.size()):
				mission_lines[index].modulate.a = 1.0 if _beat(MISSION_TIMES[index]) else 0.0
			var replying := _reply_slot.visible
			if _beat(MISSION_READY):
				if pilot != null and not identity_confirmed and not editing_identity():
					_show_identity()
				elif _reuse_identity and not _reply_slot.visible:
					_start_reply()
			if replying and not reduced_motion:
				_reply_elapsed += dt
				reply_text.visible_characters = mini(int(_reply_elapsed * CHARACTERS_PER_SECOND), PILOT_REPLY.length())
			# The closing hold starts once the mission and any reply are fully on screen.
			if _reply_done_at < 0.0 and not editing_identity() and _elapsed >= MISSION_READY:
				if _reply_slot.visible:
					if reply_text.visible_characters in [-1, PILOT_REPLY.length()]:
						_reply_done_at = _elapsed
				elif identity_confirmed or pilot == null:
					_reply_done_at = MISSION_READY
	_update_audio(dt)
	queue_redraw()

func _space_clock() -> float:
	if reduced_motion:
		return SPACE_SPAN * 0.5
	return _elapsed if cutscene == Scene.ADRIFT else ADRIFT_DURATION + _elapsed

func _update_car() -> void:
	if not is_instance_valid(adrift_car):
		return
	# Small against empty space, barely moving: distance comes from Earth and the stars.
	var k := clampf(_space_clock() / SPACE_SPAN, 0.0, 1.0)
	var center := Vector2(lerpf(930.0, 960.0, k), lerpf(318.0, 300.0, k))
	adrift_car.position = center - adrift_car.pivot_offset
	adrift_car.rotation = lerpf(-0.1, 0.05, k)
	adrift_car.scale = Vector2.ONE * lerpf(1.0, 0.94, k)

static func adrift_counter(now: Dictionary, roll := 1.0) -> String:
	var parts := adrift_parts(now)
	if roll < 1.0:
		# A quick roll through the years, then the settled reading.
		var months := int(roundf((int(parts.years) * 12 + int(parts.months)) * ease(roll, 0.4)))
		return "%d YEARS  %d MONTHS" % [months / 12, months % 12]
	return "%d YEARS  %d MONTHS  %d DAYS" % [parts.years, parts.months, parts.days]

static func adrift_parts(now: Dictionary) -> Dictionary:
	var timestamp := Time.get_unix_time_from_datetime_dict(now)
	var elapsed_months := maxi(0, (int(now.year) - 2018) * 12 + int(now.month) - 2)
	# Count completed calendar months since launch, then whole days.
	var anchor_month := 2018 * 12 + 1 + elapsed_months
	var anchor := {"year": anchor_month / 12, "month": anchor_month % 12 + 1,
		"day": 6, "hour": 20, "minute": 45, "second": 0}
	var anchor_time := Time.get_unix_time_from_datetime_dict(anchor)
	if timestamp < anchor_time and elapsed_months > 0:
		elapsed_months -= 1
		anchor_month -= 1
		anchor.year = anchor_month / 12
		anchor.month = anchor_month % 12 + 1
		anchor_time = Time.get_unix_time_from_datetime_dict(anchor)
	var remainder := maxi(0, timestamp - anchor_time)
	return {"years": elapsed_months / 12, "months": elapsed_months % 12, "days": remainder / 86400}

# --- Sound ---

func _cue(key: String, at: float, effect: String, gain := 1.0) -> void:
	if _elapsed >= at and not _cues.has(key):
		_cues[key] = true
		if is_instance_valid(audio):
			audio.play_event(effect, gain)

func _update_audio(_dt: float) -> void:
	if not is_instance_valid(audio):
		return
	var t := _elapsed
	var levels := {}
	# The menu music plays under every cutscene; story sounds layer on top.
	var music := 1.0
	match cutscene:
		Scene.LAUNCH_NEWS:
			_cue("sting", 0.0, "story_news", 0.7)
			levels.story_broadcast = 0.5
		Scene.ADRIFT:
			# The broadcast carries across the cut, breaks into static, then leaves silence.
			levels.story_broadcast = 0.5 * (1.0 - smoothstep(0.0, BROADCAST_FADE, t))
			levels.story_static = 0.5 * smoothstep(0.2, BROADCAST_FADE, t) * (1.0 - smoothstep(1.3, STATIC_END, t)) \
				+ 0.2 * smoothstep(ADRIFT_DURATION - SIGNAL_LEAD, ADRIFT_DURATION, t)
			levels.story_hum = 0.35 * smoothstep(STATIC_END + 0.6, STATIC_END + 2.4, t)
		Scene.RETURN_NEWS:
			_cue("signal", 0.0, "story_signal", 0.8)
			levels.story_static = 0.45 * (1.0 - smoothstep(SIGNAL_RESOLVE * 0.4, SIGNAL_RESOLVE, t))
			levels.story_broadcast = 0.5 * smoothstep(SIGNAL_RESOLVE * 0.4, SIGNAL_RESOLVE, t)
		Scene.ELIGIBLE:
			levels.story_broadcast = 0.5 * (1.0 - smoothstep(0.0, 0.6, t))
			levels.story_hum = 0.35
			_cue("eligible", ELIGIBLE_TIME, "story_eligible")
		Scene.UPDATE:
			levels.story_hum = 0.35 * (1.0 - smoothstep(0.0, 1.5, t))
			_cue("wake", 0.05, "power_on", 0.6)
			for index in range(UPDATE_SYSTEMS.size()):
				_cue("system%d" % index, 0.3 + index * (UPDATE_BOOT - 0.3) / UPDATE_SYSTEMS.size(), "ui_select", 0.7)
			_cue("thrusters", THRUSTERS_TIME, "level_start", 0.8)
			_cue("brakes", BRAKES_TIME, "ui_nav", 0.8)
		Scene.TERMINAL:
			_cue("message", MISSION_TIMES[0], "ui_select", 0.7)
	audio.set_story_levels(levels, music)

# --- Drawing ---

func _draw() -> void:
	if cutscene not in [Scene.ADRIFT, Scene.ELIGIBLE]:
		return
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var t := _space_clock()
	var k := clampf(t / SPACE_SPAN, 0.0, 1.0)
	for star: Dictionary in _stars:
		var p: Vector2 = star.position - Vector2(t * 7.0, t * 1.5) * float(star.depth)
		p.x = fposmod(p.x, 1440.0)
		p.y = fposmod(p.y, 900.0)
		var twinkle := 1.0 if reduced_motion else 0.82 + 0.18 * sin(t * 0.9 + float(star.phase))
		draw_circle(p, float(star.size), Color(TEXT, float(star.alpha) * twinkle))
	# Earth recedes into the lower left: smaller and farther each second.
	var earth := Vector2(lerpf(250.0, 205.0, k), lerpf(800.0, 835.0, k))
	var radius := lerpf(250.0, 165.0, k)
	draw_circle(earth, radius * 1.08, Color(AMBER, 0.035))
	draw_circle(earth, radius, INK.lerp(AMBER, 0.1))
	var texture_radius := radius * 512.0 / 500.0
	draw_texture_rect(EARTH, Rect2(earth - Vector2.ONE * texture_radius, Vector2.ONE * texture_radius * 2.0), false, AMBER)
	draw_arc(earth, radius, -PI * 0.95, -PI * 0.05, 96, Color(AMBER, 0.55), 2.0, true)
	draw_arc(earth, radius + 6.0, -PI * 0.9, -PI * 0.1, 96, Color(AMBER, 0.12), 3.0, true)

func _draw_static() -> void:
	var t := _elapsed
	var strength := 1.0 - smoothstep(SIGNAL_RESOLVE * 0.3, SIGNAL_RESOLVE, t)
	if strength <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(t * 30.0) + 7
	_static_overlay.draw_rect(Rect2(Vector2.ZERO, _static_overlay.size), Color(INK, 0.85 * strength))
	for i in range(140):
		var y := rng.randf_range(0.0, 900.0)
		var x := rng.randf_range(-200.0, 1440.0)
		var width := rng.randf_range(40.0, 420.0)
		_static_overlay.draw_rect(Rect2(x, y, width, rng.randf_range(1.0, 3.0)),
			Color(TEXT, rng.randf_range(0.08, 0.45) * strength))

# --- Input and flow ---

func space_changed(down: bool) -> void:
	var pressed := down and not _space_down
	_space_down = down
	if pressed:
		continue_scene()

func continue_scene() -> void:
	if cutscene == Scene.COMPLETE or editing_identity():
		return
	if cutscene == Scene.TERMINAL and pilot != null and not identity_confirmed:
		_elapsed = maxf(_elapsed, MISSION_READY)
		_update_shot(0.0)
		return
	_advance()

func previous_scene() -> void:
	if cutscene in [Scene.LAUNCH_NEWS, Scene.COMPLETE] or editing_identity():
		return
	cutscene = (cutscene - 1) as Scene
	_show_cutscene()

func escape_changed(down: bool) -> void:
	_escape_down = down and not editing_identity()
	if not _escape_down:
		_escape_held = 0.0
	_refresh_prompt()

func skip_to_end() -> void:
	if cutscene == Scene.COMPLETE or editing_identity():
		return
	release_keys()
	cutscene = Scene.TERMINAL
	_advance()

func release_keys() -> void:
	_space_down = false
	_escape_down = false
	_escape_held = 0.0

func editing_identity() -> bool:
	return is_instance_valid(identity_prompt)

func _show_identity() -> void:
	if editing_identity():
		return
	release_keys()
	identity_prompt = CampaignPilotPrompt.new()
	identity_prompt.pilot = pilot
	identity_prompt.palette = palette
	identity_prompt.return_only = true
	identity_prompt.inline_entry = true
	identity_prompt.notice_parent = self
	identity_prompt.reduced_motion = reduced_motion
	identity_prompt.finished.connect(_identity_finished)
	identity_prompt.cancelled.connect(_identity_finished.bind(false))
	_identity_slot.show()
	_identity_slot.add_child(identity_prompt)
	_refresh_prompt()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.shiftHappensTextEntry = true; window.shiftHappensSetScreen?.('pilot');")

func _identity_finished(send_reply := true) -> void:
	_identity_slot.remove_child(identity_prompt)
	identity_prompt.queue_free()
	identity_prompt = null
	_identity_slot.hide()
	identity_confirmed = true
	_reuse_identity = send_reply
	_update_terminal_prompt()
	if send_reply:
		identity_selected.emit()
		_start_reply()
	else:
		_reply_done_at = _elapsed
	release_keys()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.shiftHappensTextEntry = false; window.shiftHappensSetScreen?.('startup');")
	_refresh_prompt()

func _start_reply() -> void:
	reply_sender.text = "Message from @%s:" % pilot.login if not pilot.login.is_empty() else "Message from Starman:"
	reply_text.visible_characters = -1 if reduced_motion else 0
	_reply_elapsed = 0.0
	_reply_slot.show()

func _duration() -> float:
	match cutscene:
		Scene.LAUNCH_NEWS: return LAUNCH_NEWS_DURATION
		Scene.ADRIFT: return ADRIFT_DURATION
		Scene.RETURN_NEWS: return RETURN_NEWS_DURATION
		Scene.ELIGIBLE: return ELIGIBLE_DURATION
		Scene.UPDATE: return UPDATE_DURATION
		_: return INF

# Uninterrupted running time up to the mission reveal, excluding identity entry and the reply.
static func total_duration() -> float:
	return LAUNCH_NEWS_DURATION + ADRIFT_DURATION + RETURN_NEWS_DURATION \
		+ ELIGIBLE_DURATION + UPDATE_DURATION + MISSION_READY

func _refresh_prompt() -> void:
	var active := cutscene != Scene.COMPLETE and not editing_identity()
	skip_hint.visible = active
	skip_hint.text = "TAP NEXT SCENE / TAP SKIP: SKIP INTRO" if touch_controls else SKIP_HINT
	if _escape_held > 0.0:
		skip_hint.text = "HOLD ESC: SKIP INTRO / %d%%" % mini(100, roundi(_escape_held / SKIP_HOLD * 100.0))
	_next_button.visible = active and touch_controls

func _advance() -> void:
	if cutscene == Scene.COMPLETE:
		return
	if cutscene == Scene.TERMINAL:
		cutscene = Scene.COMPLETE
		set_process(false)
		if is_instance_valid(audio):
			audio.stop_story_audio()
		finished.emit()
	else:
		cutscene = (cutscene + 1) as Scene
		_show_cutscene()

func _process(dt: float) -> void:
	if cutscene == Scene.COMPLETE:
		return
	if _escape_down:
		_escape_held += dt
		if _escape_held >= SKIP_HOLD:
			skip_to_end()
			return
	_elapsed += dt
	_update_shot(dt)
	_refresh_prompt()
	if cutscene == Scene.TERMINAL:
		if _reply_done_at >= 0.0 and _elapsed - _reply_done_at >= REPLY_HOLD:
			_advance()
	elif _elapsed >= _duration():
		_advance()
