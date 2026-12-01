class_name FlightInterface
extends CanvasLayer

signal action_requested(action: String, value: int)

var palette := FlightPalette.new()
var INK := Color("#120b08")
var AMBER := Color("#ffb32e")
var TEXT := Color("#ffe1a3")
var MUTED := Color("#c6945d")
var ORANGE := Color("#ff8c24")
const WORDMARK := preload("res://assets/title/wordmark.svg")
const TESLOP_LOGO := preload("res://assets/logos/teslop-logo.svg")
const SPACEFLEX_LOGO := preload("res://assets/logos/spaceflex-logo.svg")
const STARLEAK_LOGO := preload("res://assets/logos/starleak-logo.svg")
const GITHUB_USERNAME_MAX := 39
const SCORE_NAME_FONT_SIZE := 26
const SCORE_TIME_FONT_SIZE := 30
const SCORE_RANK_WIDTH := 56
const SCORE_AVATAR_SIZE := 42
const SCORE_COLUMN_GAP := 18
const PARODY_LOGOS := [
	["TESLOP", TESLOP_LOGO, 76.0],
	["SPACEFLEX", SPACEFLEX_LOGO, 180.0],
	["STARLEAK", STARLEAK_LOGO, 128.0],
]
enum SettingsCategory { AUDIO, DISPLAY, CAMERA, ACCESSIBILITY, GAMEPLAY, CONTROLS }
const SETTINGS_CATEGORIES := ["AUDIO", "DISPLAY & CRT", "CAMERA & DEPTH", "ACCESSIBILITY", "GAMEPLAY", "CONTROLS"]
const SETTING_KEYS := ["sfx", "music", "mute", "reduced_motion", "shake", "contrast", "ghost",
	"burn_in", "scanlines", "motion_blur", "curvature", "color_scheme"]
const SETTING_GROUPS := [[0, 1, 2], [7, 8, 9, 10, 11], [], [3, 4, 5], [6], []]
const SETTING_DESCRIPTIONS := [
	"Overall level for gameplay sound effects.",
	"Background cabinet music level.",
	"Silence music, effects, and sound previews.",
	"Reduce motion and flashes; disable afterglow, instability, camera recoil, and lean.",
	"Strength of impact and flight screen shake.",
	"Bypass CRT processing and hide decorative scaffolding and haze for clearer flight visuals.",
	"Show your saved all-stars run as a flight guide.",
	"Strength of the simulated worn-in screen artwork. Does not damage your monitor.",
	"Strength of the horizontal CRT scanline pattern.",
	"Amount of the legacy motion-blur effect during flight.",
	"Amount of CRT glass curvature. Fine-tune geometry in CRT calibration.",
	"Apply one consistent color theme to the game, artwork, and menus."]

var root: Control
var buttons: Array[Button] = []
var selected := 0
var screen := "title"
var hud: Dictionary = {}
var toast: Label
var tutorial: Label
var controls_skip: Button
var thrust_left: Label
var thrust_right: Label
var first_flight_instructions: Label
var _theme: Theme
var display: CRTDisplay
var crt: TextureRect
var crt_page := 0
var audio_page := 0
var settings_category := SettingsCategory.AUDIO
var control_alert_side := 0
var skip_exit_confirmation: CheckBox
var audio_setting_keys: Array[String] = []
var pilot: GitHubPilot
var pilot_avatar: TextureRect
var scores: CampaignScores
var score_status: Label
var share_status: Label
var online_status: Label
var _score_avatars: Dictionary = {}
var touch_controls := false

func _ready() -> void:
	if OS.has_feature("web"):
		touch_controls = bool(JavaScriptBridge.eval("window.shiftHappensTouch === true"))
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_theme = Theme.new()
	_theme.default_font = VectorFont.font()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_theme.default_font_size = 20
	_style_theme()
	root.theme = _theme
	crt = display.output
	display.set_burn_texture(_burn_pattern())
	if pilot != null:
		pilot.avatar_updated.connect(_update_pilot_avatar)
	if scores != null:
		scores.avatar_updated.connect(_update_score_avatar)

func apply_palette(value: FlightPalette) -> void:
	palette = value
	INK = palette.background
	AMBER = palette.primary
	TEXT = palette.color("#ffe1a3")
	MUTED = palette.color("#c6945d")
	ORANGE = palette.hazard
	_style_theme()

func _style_theme() -> void:
	_theme.set_color("font_color", "Label", TEXT)
	_theme.set_color("font_color", "Button", TEXT)
	_theme.set_color("font_hover_color", "Button", AMBER)
	_theme.set_color("font_focus_color", "Button", AMBER)
	_theme.set_color("font_pressed_color", "Button", AMBER)
	_theme.set_color("font_disabled_color", "Button", palette.color("#80603e"))
	for state_name: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = palette.color("#39220e") if state_name in ["hover", "focus"] else palette.color("#1b100a")
		box.border_color = AMBER if state_name in ["hover", "focus", "pressed"] else palette.color("#69431f")
		box.set_border_width_all(1)
		box.set_corner_radius_all(2)
		box.content_margin_left = 22
		box.content_margin_right = 22
		box.content_margin_top = 12
		box.content_margin_bottom = 12
		_theme.set_stylebox(state_name, "Button", box)
	for key: String in ["font_color", "font_uneditable_color", "caret_color"]:
		_theme.set_color(key, "LineEdit", TEXT)
	_theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	# Bright fills bloom into dark letterforms under the CRT shader.
	_theme.set_color("selection_color", "LineEdit", INK.lerp(AMBER, 0.25))
	_theme.set_color("font_selected_color", "LineEdit", TEXT)
	for state_name: String in ["normal", "focus", "read_only"]:
		_theme.set_stylebox(state_name, "LineEdit", _theme.get_stylebox(
			"normal" if state_name == "read_only" else state_name, "Button"))

func apply_display_settings(settings: Dictionary) -> void:
	display.apply_settings(settings)

func update_display_motion(velocity: Vector2) -> void:
	display.update_motion(velocity)

func _burn_pattern() -> ViewportTexture:
	var plate := SubViewport.new()
	plate.size = Vector2i(1440, 900)
	plate.transparent_bg = true
	plate.disable_3d = true
	plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(plate)
	var telemetry_mark := _label("FUEL  [||||||||||]  100%                 FLIGHT SYSTEMS / ONLINE", 17, Color.WHITE)
	telemetry_mark.position = Vector2(32, 800)
	plate.add_child(telemetry_mark)
	return plate.get_texture()

func clear(next_screen: String) -> void:
	screen = next_screen
	# The logo sequence and opening story play without the build number.
	if display != null and is_instance_valid(display.version_label):
		display.version_label.visible = next_screen not in ["boot", "startup"]
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		if window.shiftHappensSetScreen != null:
			window.shiftHappensSetScreen(next_screen)
		window.shiftHappensTextEntry = next_screen == "pilot"
	display.set_screen(next_screen)
	buttons.clear()
	hud.clear()
	selected = 0
	tutorial = null
	controls_skip = null
	toast = null
	thrust_left = null
	thrust_right = null
	first_flight_instructions = null
	pilot_avatar = null
	online_status = null
	skip_exit_confirmation = null
	_score_avatars.clear()
	for child: Node in root.get_children():
		root.remove_child(child)
		child.queue_free()

static func control_text(text: String, touch: bool) -> String:
	if not touch:
		return text
	for pair: Array in [
		["LEFT / RIGHT SHIFT", "LEFT / RIGHT HALF"],
		["LEFT / RIGHT ARROW OR SHIFT", "LEFT / RIGHT HALF"],
		["BOTH SHIFT KEYS", "BOTH HALVES"], ["BOTH SHIFTS", "BOTH HALVES"],
		["EITHER SHIFT", "EITHER HALF"], ["either Shift", "either half"],
		["Both Shifts", "Both halves"], ["LEFT SHIFT", "LEFT HALF"],
		["RIGHT SHIFT", "RIGHT HALF"], ["Left Shift", "Left half"],
		["Right Shift", "Right half"], ["L SHIFT", "LEFT HALF"],
		["R SHIFT", "RIGHT HALF"], ["SHIFT KEYS", "BOTH HALVES"],
		["Shift-key", "touch"], ["ESC", "BACK"]]:
		text = text.replace(pair[0], pair[1])
	return text

func _label(text: String, font_size := 20, color: Variant = null) -> Label:
	var label := Label.new()
	label.text = control_text(text, touch_controls)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT if color == null else color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _margin(parent: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(margin)
	return margin

func _vbox(parent: Node, spacing := 12) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	parent.add_child(box)
	return box

func _button(parent: Node, text: String, action: String, value := 0, disabled := false) -> Button:
	var button := Button.new()
	button.text = control_text(text, touch_controls)
	if touch_controls:
		button.text = button.text.replace(" / LEFT HALF", "").replace(" / RIGHT HALF", "")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 53)
	button.disabled = disabled
	button.set_meta("action", action)
	button.set_meta("action_value", value)
	button.pressed.connect(func() -> void: action_requested.emit(action, value))
	button.focus_entered.connect(func() -> void: selected = buttons.find(button))
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.grab_focus())
	parent.add_child(button)
	buttons.append(button)
	return button

func _focus_first() -> void:
	for i in range(buttons.size()):
		if not buttons[i].disabled and buttons[i].visible:
			selected = i
			buttons[i].grab_focus()
			break

func cycle(direction := 1) -> void:
	if buttons.is_empty():
		return
	for i in range(buttons.size()):
		selected = wrapi(selected + direction, 0, buttons.size())
		if not buttons[selected].disabled and buttons[selected].visible:
			focus_option(selected)
			return

func navigate(key: int) -> void:
	if buttons.is_empty():
		return
	var side := SIDE_TOP if key == KEY_UP else SIDE_BOTTOM if key == KEY_DOWN else SIDE_LEFT if key == KEY_LEFT else SIDE_RIGHT
	var neighbor := buttons[selected].find_valid_focus_neighbor(side)
	var index := buttons.find(neighbor)
	if index >= 0 and not buttons[index].disabled and buttons[index].visible:
		focus_option(index)
	else:
		cycle(-1 if key in [KEY_UP, KEY_LEFT] else 1)

func confirm() -> void:
	if not buttons.is_empty() and not buttons[selected].disabled:
		if buttons[selected].toggle_mode:
			buttons[selected].button_pressed = not buttons[selected].button_pressed
		buttons[selected].pressed.emit()

func focus_option(index: int) -> void:
	selected = index
	buttons[index].grab_focus()
	var ancestor := buttons[index].get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			_reveal_option.call_deferred(ancestor, buttons[index])
			break
		ancestor = ancestor.get_parent()

func _reveal_option(scroll: ScrollContainer, button: Button) -> void:
	# Nested containers need a complete layout frame after a screen rebuild.
	await get_tree().process_frame
	if is_instance_valid(scroll) and is_instance_valid(button) and button.is_inside_tree():
		scroll.ensure_control_visible(button)

func focus_setting(action: String, value: int) -> void:
	for i in range(buttons.size()):
		if buttons[i].get_meta("action", "") == action and buttons[i].get_meta("action_value", -1) == value:
			focus_option(i)
			return

func _footer(text := "ARROWS / LEFT SHIFT   select     /     RIGHT SHIFT / ENTER   confirm     /     mouse works too") -> void:
	if touch_controls:
		text = "TAP LEFT / RIGHT HALF to browse flights     /     BACK for main menu" if screen == "attract" else "TAP menu buttons to select     /     BACK to return"
	var margin := _margin(root, 64, 0, 64, 25)
	var label := _label(text, 16, MUTED)
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	margin.add_child(label)

func _score_browse_footer() -> void:
	var margin := _margin(root, 64, 0, 64, 112)
	var row := HBoxContainer.new()
	row.name = "ScoreBrowseKeys"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	if touch_controls:
		row.add_child(_label("TAP LEFT / RIGHT HALF TO BROWSE MAPS", 16, MUTED))
		return
	_score_keycap(row, "LEFT SHIFT")
	row.add_child(_label("OR", 16, MUTED))
	_score_keycap(row, "<-")
	row.add_child(_label("  BROWSE MAPS  ", 16, MUTED))
	_score_keycap(row, "->")
	row.add_child(_label("OR", 16, MUTED))
	_score_keycap(row, "RIGHT SHIFT")

func _score_keycap(parent: HBoxContainer, text: String) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = MUTED
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(_label(text, 16, MUTED))
	parent.add_child(panel)

func _topline(right_text: String) -> void:
	var margin := _margin(root, 64, 26, 64, 0)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	margin.add_child(row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var context := _label(right_text, 16, MUTED)
	context.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(context)

func pilot_avatar_texture() -> Texture2D:
	if pilot == null:
		return null
	if pilot.avatar != null:
		return pilot.avatar
	return scores.avatars.get(pilot.login.to_lower()) as Texture2D if scores != null else null

func _update_pilot_avatar() -> void:
	if is_instance_valid(pilot_avatar):
		pilot_avatar.texture = pilot.avatar
		if pilot_avatar.texture == null and scores != null:
			pilot_avatar.texture = scores.avatars.get(pilot.login.to_lower()) as Texture2D
		pilot_avatar.visible = pilot_avatar.texture != null

func startup_view(audio: FlightSynth = null) -> FlightStartup:
	clear("startup")
	var startup := FlightStartup.new()
	startup.pilot = pilot
	startup.audio = audio
	startup.touch_controls = touch_controls
	startup.apply_palette(palette)
	startup.reduced_motion = bool(display.settings.get("reduced_motion", false))
	startup.broadcast_crt_enabled = not bool(display.settings.get("contrast", false))
	root.add_child(startup)
	return startup

func finale_view(seed_value: int, audio: FlightSynth) -> FlightReentry:
	clear("finale")
	var view := FlightReentry.new()
	view.course_seed = seed_value
	view.audio = audio
	view.touch_controls = touch_controls
	view.apply_palette(palette)
	view.reduced_motion = bool(display.settings.get("reduced_motion", false))
	view.broadcast_crt_enabled = not bool(display.settings.get("contrast", false))
	if pilot != null:
		view.pilot_login = pilot.login
		view.pilot_avatar = pilot.avatar
		if view.pilot_avatar == null and scores != null:
			view.pilot_avatar = scores.avatars.get(pilot.login.to_lower()) as Texture2D
	view.shake_scale = float(display.settings.get("shake", 1.0))
	root.add_child(view)
	return view

func pilot_view(return_only := false) -> CampaignPilotPrompt:
	clear("pilot")
	var prompt := CampaignPilotPrompt.new()
	prompt.palette = palette
	prompt.pilot = pilot
	prompt.return_only = return_only
	prompt.reduced_motion = bool(display.settings.get("reduced_motion", false))
	root.add_child(prompt)
	return prompt

func title(progress: FlightProgress) -> void:
	clear("title")
	var brand_margin := _margin(root, 0, 105, 80, 500)
	brand_margin.anchor_left = 0.53
	var brand := _vbox(brand_margin, 12)
	var wordmark := TextureRect.new()
	wordmark.name = "TitleWordmark"
	wordmark.texture = WORDMARK
	wordmark.material = palette.artwork_material()
	wordmark.custom_minimum_size = Vector2(0, 202)
	wordmark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wordmark.accessibility_name = "THE LONG SHIFT"
	brand.add_child(wordmark)
	var subtitle := _label("A SOAP (Space Opera and Parody)", 16, MUTED)
	subtitle.name = "TitleSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_child(subtitle)
	_title_logos()
	var menu_margin := _margin(root, 80, 410, 0, 35)
	menu_margin.anchor_right = 0.37
	var box := _vbox(menu_margin, 8)
	var returning: bool = progress.data.campaign_intro_seen or int(progress.data.unlocked) > 1
	var options := [
		["CONTINUE CAMPAIGN" if returning else "PLAY CAMPAIGN", "play"],
		["ENDLESS", "endless"],
		["FLIGHT LOG", "levels"],
		["SETTINGS", "settings"],
		["LEADERBOARDS", "high_scores"],
		["CREDITS", "credits"],
		["Playing as: @%s [change]" % pilot.login if pilot != null and not pilot.login.is_empty() else "ENTER USERNAME", "pilot"],
		["EXIT GAME", "exit"]]
	if not progress.is_endless_unlocked():
		options.remove_at(1)
	for i in range(options.size()):
		var item: Array = options[i]
		var caption := "%02d    %s" % [i + 1, item[0]]
		var button := _button(box, caption, item[1])
		button.custom_minimum_size.y = 42
		button.add_theme_font_size_override("font_size", 18)
		for state_name: String in ["normal", "hover", "pressed", "focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = palette.color("#30200f") if state_name in ["hover", "focus", "pressed"] else Color(INK, 0.65)
			style.border_color = AMBER if state_name in ["hover", "focus", "pressed"] else palette.color("#69431f")
			style.border_width_left = 3 if state_name in ["hover", "focus", "pressed"] else 1
			style.content_margin_left = 18
			button.add_theme_stylebox_override(state_name, style)
	_focus_first()

func _title_logos() -> void:
	var margin := _margin(root, 0, 0, 80, 65)
	var row := HBoxContainer.new()
	row.name = "ParodyLogos"
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.size_flags_vertical = Control.SIZE_SHRINK_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	margin.add_child(row)
	for entry: Array in PARODY_LOGOS:
		var logo := TextureRect.new()
		logo.name = entry[0]
		logo.texture = cropped_logo(entry[1])
		logo.material = palette.artwork_material()
		logo.custom_minimum_size = Vector2(entry[2], 64)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.self_modulate = Color(1, 1, 1, 0.62)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.accessibility_name = entry[0]
		row.add_child(logo)

static func cropped_logo(source: Texture2D) -> AtlasTexture:
	var cropped := AtlasTexture.new()
	cropped.atlas = source
	# The supplied SVGs have different transparent margins; align the visible marks.
	cropped.region = Rect2(source.get_image().get_used_rect())
	cropped.filter_clip = true
	return cropped

func credits_view() -> void:
	clear("credits")
	_topline("FLIGHT DECK  /  CREDITS")
	var margin := _margin(root, 224, 70, 80, 70)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 56)
	margin.add_child(row)
	var column := _vbox(row, 20)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(_label("CREDITS", 44, AMBER))
	column.add_child(_label("Created for GitHub Game Off 2026", 28, AMBER))
	for line: String in ["Vibing: @leereilly", "Testing: @callumreilly",
		"Modeling: @michellereilly",
		"Playing GTA6 instead: @ALISTAIRREILLY",
		"Crafting: GitHub Copilot CLI, ChatGPT Sol 6.1"]:
		var credit := _label(line, 24)
		credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(credit)
	for line: String in ["Music: Casualty by White Bat Audio, from the Free Cyberpunk Loop Pack",
		"Endless music: Pondering the Cosmos by Ruskerdax (CC0), via OpenGameArt.org"]:
		var music := _label(line, 20)
		music.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(music)
	var disclaimer := _label("All characters and companies in this game are fictional. Any resemblance to actual persons, living or dead, to great, world-changing companies, or to actual events is purely intentional.", 18, MUTED)
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(disclaimer)
	_button(column, "BACK TO FLIGHT DECK", "back")
	var stars := TextureRect.new()
	stars.name = "InvertocatConstellation"
	stars.texture = preload("res://assets/logos/credits-invertocat-stars.svg")
	stars.custom_minimum_size = Vector2(440, 440)
	stars.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stars.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stars.self_modulate = AMBER
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.accessibility_name = "Stars tracing the outline of the GitHub Invertocat"
	row.add_child(stars)
	_focus_first()

func exit_view() -> void:
	clear("exit")
	_overlay()
	_topline("FLIGHT SYSTEMS  /  POWER OFF")
	var column := _vbox(_margin(root, 360, 300, 360, 200), 24)
	column.add_child(_label("Exit game?", 40))
	column.add_child(_label("Your progress will be saved.", 22, MUTED))
	_button(column, "YES", "exit_confirm")
	_button(column, "NO", "back")
	skip_exit_confirmation = CheckBox.new()
	skip_exit_confirmation.name = "SkipExitConfirmation"
	skip_exit_confirmation.text = "Do not ask again"
	skip_exit_confirmation.custom_minimum_size.y = 53
	skip_exit_confirmation.add_theme_font_size_override("font_size", 22)
	skip_exit_confirmation.add_theme_color_override("font_color", TEXT)
	skip_exit_confirmation.add_theme_color_override("font_focus_color", AMBER)
	skip_exit_confirmation.add_theme_color_override("font_pressed_color", TEXT)
	skip_exit_confirmation.focus_entered.connect(func() -> void:
		selected = buttons.find(skip_exit_confirmation))
	skip_exit_confirmation.mouse_entered.connect(func() -> void:
		skip_exit_confirmation.grab_focus())
	column.add_child(skip_exit_confirmation)
	buttons.append(skip_exit_confirmation)
	_footer("ESC   cancel")
	focus_option(1)

func exit_complete_view() -> void:
	clear("exited")
	_overlay()
	var column := _vbox(_margin(root, 360, 300, 360, 200), 24)
	column.add_child(_label("Flight systems offline.", 40))
	column.add_child(_label("Progress saved. You can close this tab.", 22, MUTED))

func level_select(levels: Array[Dictionary], progress: FlightProgress) -> void:
	clear("levels")
	_topline("CAMPAIGN  /  FLIGHT LOG")
	var margin := _margin(root, 80, 105, 80, 95)
	var column := _vbox(margin, 15)
	column.add_child(_label("Choose your next bad idea.", 40))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	for i in range(levels.size()):
		var record: Dictionary = progress.data.records.get(str(i), {})
		var status := "BEST  /  %.2fs" % float(record.time) if not record.is_empty() else "READY"
		var locked := not progress.is_unlocked(i)
		if locked:
			status = "LOCKED / FINISH FLIGHT %02d" % i
		var button := _button(grid, "%02d  %s\n%s" % [i + 1, levels[i].name, status], "level", i, locked)
		button.custom_minimum_size = Vector2(300, 76)
		button.add_theme_font_size_override("font_size", 17)
		button.tooltip_text = "Complete this flight to unlock the next. Collect all stars to record a time."
	if progress.is_endless_unlocked():
		var endless := _button(grid, "ENDLESS MODE", "endless")
		endless.custom_minimum_size = Vector2(300, 76)
		endless.alignment = HORIZONTAL_ALIGNMENT_CENTER
		endless.add_theme_font_size_override("font_size", 19)
		endless.add_theme_color_override("font_color", AMBER)
		for state_name: String in ["normal", "hover", "pressed", "focus"]:
			var style := _theme.get_stylebox(state_name, "Button").duplicate() as StyleBoxFlat
			style.border_color = AMBER
			style.set_border_width_all(2)
			style.shadow_color = Color(AMBER, 0.4)
			style.shadow_size = 8
			endless.add_theme_stylebox_override(state_name, style)
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 16)
	column.add_child(navigation)
	_button(navigation, "REPLAY INTRODUCTION", "replay_intro")
	_button(navigation, "BACK TO FLIGHT DECK", "back")
	_footer("ARROWS / LEFT SHIFT   select flight     /     RIGHT SHIFT / ENTER   launch     /     FINISH TO UNLOCK THE NEXT FLIGHT")
	_focus_first()

func _settings_frame(heading: String, description: String) -> VBoxContainer:
	_overlay()
	_topline("SETTINGS  /  " + SETTINGS_CATEGORIES[settings_category])
	var column := _vbox(_margin(root, 80, 90, 80, 80), 12)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	column.add_child(tabs)
	for i in range(SETTINGS_CATEGORIES.size()):
		var tab := _button(tabs, SETTINGS_CATEGORIES[i], "settings_category", i)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.add_theme_font_size_override("font_size", 16)
		if i == settings_category:
			tab.add_theme_color_override("font_color", AMBER)
			var style := _theme.get_stylebox("normal", "Button").duplicate() as StyleBoxFlat
			style.border_color = AMBER
			style.border_width_bottom = 3
			tab.add_theme_stylebox_override("normal", style)
	column.add_child(_label(heading, 34, AMBER))
	var help := _label(description, 17, MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(help)
	_footer("ARROWS / LEFT SHIFT   select control     /     RIGHT SHIFT / ENTER   change or open     /     TAB   next tab     /     ESC   back     /     AUTO-SAVED")
	return column

func _settings_list(column: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := _vbox(scroll, 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return list

func _setting_row(parent: Node, title: String, description: String, value_text: String,
		action: String, value := 0, key := "") -> Button:
	var button := _button(parent, "", action, value)
	button.custom_minimum_size = Vector2(0, 94)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.accessibility_name = "%s: %s. %s" % [title, value_text, description]
	button.tooltip_text = description
	if not key.is_empty():
		button.set_meta("setting_key", key)
	var margin := _margin(button, 22, 12, 22, 12)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	margin.add_child(row)
	var copy := _vbox(row, 5)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for item: Array in [[title, 19, TEXT], [description, 16, MUTED]]:
		var label := _label(item[0], item[1], item[2])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(label)
	var current := _label(value_text, 20, AMBER)
	current.custom_minimum_size.x = 190
	current.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	current.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(current)
	return button

func settings_view(settings: Dictionary, category := -1) -> void:
	clear("settings")
	if category >= 0:
		settings_category = clampi(category, 0, SETTINGS_CATEGORIES.size() - 1)
	var descriptions := [
		"Balance music and effects, then fine-tune the cabinet or individual sounds.",
		"Choose your color theme and screen effects. Settings are unfiltered; return to flight to see changes.",
		"Optional camera and decorative depth, off by default. Bright obstacle outlines remain the collision boundary.",
		"Reduce visual motion and improve readability. Accessibility overrides take priority over enabled effects.",
		"Choose your saved flight guide without changing the two-key controls.",
		"Hold both boosters to thrust forward; release both to coast."]
	var column := _settings_frame(SETTINGS_CATEGORIES[settings_category], descriptions[settings_category])
	var list := _settings_list(column)
	var options := [
		["SOUND EFFECTS", "sfx", "%d%%" % roundi(float(settings.sfx) * 100)],
		["MUSIC", "music", "%d%%" % roundi(float(settings.music) * 100)],
		["MUTE ALL AUDIO", "mute", "ON" if settings.mute else "OFF"],
		["REDUCED MOTION / FLASH", "reduced_motion", "ON" if settings.reduced_motion else "OFF"],
		["SCREEN SHAKE", "shake", "%d%%" % roundi(float(settings.shake) * 100)],
		["HIGH CONTRAST", "contrast", "ON" if settings.contrast else "OFF"],
		["ALL-STARS GHOST", "ghost", "ON" if settings.ghost else "OFF"],
		["SCREEN BURN-IN", "burn_in", _intensity(float(settings.burn_in))],
		["SCANLINES", "scanlines", _intensity(float(settings.scanlines))],
		["MOTION BLUR", "motion_blur", _intensity(float(settings.motion_blur))],
		["CURVED SCREEN", "curvature", _intensity(float(settings.curvature))],
		["COLOR SCHEME", "color_scheme", FlightPalette.SCHEMES[settings.get("color_scheme", "defaultamber")][0].to_upper()]
	]
	for i: int in SETTING_GROUPS[settings_category]:
		var option: Array = options[i]
		_setting_row(list, option[0], SETTING_DESCRIPTIONS[i], option[2], "setting", i, option[1])
	if settings_category == SettingsCategory.CONTROLS:
		var controls := [
			["LEFT BOOST", "Rotate counterclockwise.", "LEFT HALF" if touch_controls else BoostBindings.key_label(BoostBindings.codes(settings)[0])],
			["RIGHT BOOST", "Rotate clockwise.", "RIGHT HALF" if touch_controls else BoostBindings.key_label(BoostBindings.codes(settings)[1])]]
		for i in range(controls.size()):
			var control: Array = controls[i]
			_setting_row(list, control[0], control[1], control_text(control[2], touch_controls), "control_rebind", i)
		_button(list, "RESTORE SHIFT CONTROLS", "control_defaults")
	if settings_category == SettingsCategory.CAMERA:
		for i in range(FlightDepth.OPTIONS.size()):
			var key: String = FlightDepth.OPTIONS.keys()[i]
			var option: Array = FlightDepth.OPTIONS[key]
			_setting_row(list, option[0], option[1], "ON" if settings.get(key, false) else "OFF", "depth_setting", i, key)
	if settings_category == SettingsCategory.AUDIO:
		_setting_row(list, "ADVANCED AUDIO", "Mixer, speaker presets, and previews with individual sound controls.", "OPEN >", "audio")
	elif settings_category == SettingsCategory.DISPLAY:
		_setting_row(list, "CRT CALIBRATION", "Fine-tune glass, glow, afterglow, scanlines, and analog signal artifacts.", "OPEN >", "crt")
	_button(column, "BACK TO PREVIOUS MENU", "back")
	focus_option(SETTINGS_CATEGORIES.size())

func controls_alert(side: int) -> void:
	control_alert_side = side
	_modal_notice("ControlsAlert", "SET " + ("LEFT" if side == 0 else "RIGHT") + " BOOST",
		"Press a letter, number, or left/right Shift.\nH and S are reserved. Esc cancels.\nTry A and D to avoid browser Shift-key bugs.", "CANCEL", "back")

func binding_error(message: String) -> void:
	var label := root.find_child("ModalMessage", true, false) as Label
	if label != null:
		label.text = message

func web_input_notice() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.shiftHappensSetScreen?.('web_input_notice');")
	_modal_notice("WebInputNotice", "BROWSER CONTROLS WARNING",
		"Some Windows browsers miss Shift-key releases, so thrust or turning can stick.\n\nTry toggling Windows Sticky Keys on/off, or try Firefox.\n\nFor the best experience, download the version for your operating system.",
		"GOT IT", "dismiss_web_input_notice",
		"THE ARROW KEYS AND A / D ARE SUPPORTED: LEFT ARROW / A TURNS LEFT, RIGHT ARROW / D TURNS RIGHT, BOTH THRUST.\nYOU CAN CONFIGURE CONTROLS IN SETTINGS > CONTROLS.")

func _modal_notice(node_name: String, heading: String, body: String, button_text: String, action: String, highlight := "") -> void:
	buttons.clear()
	selected = 0
	var shade := ColorRect.new()
	shade.name = node_name
	shade.color = Color(INK, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.name = node_name + "Panel"
	panel.custom_minimum_size.x = 900
	var style := StyleBoxFlat.new()
	style.bg_color = palette.color("#191109")
	style.border_color = AMBER
	style.set_border_width_all(1)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := _vbox(panel, 24)
	var title_label := _label(heading, 28, AMBER)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title_label)
	var message := _label(body, 22, TEXT)
	message.name = "ModalMessage"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(message)
	if not highlight.is_empty():
		var callout := PanelContainer.new()
		callout.name = node_name + "Highlight"
		var callout_style := StyleBoxFlat.new()
		callout_style.bg_color = palette.color("#191109")
		callout_style.border_color = AMBER
		callout_style.set_border_width_all(2)
		callout_style.set_content_margin_all(16)
		callout.add_theme_stylebox_override("panel", callout_style)
		var callout_text := _label(highlight, 22, AMBER)
		callout_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		callout_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		callout.add_child(callout_text)
		column.add_child(callout)
	var dismiss := _button(column, button_text, action)
	dismiss.alignment = HORIZONTAL_ALIGNMENT_CENTER
	dismiss.focus_next = dismiss.get_path()
	dismiss.focus_previous = dismiss.get_path()
	dismiss.focus_neighbor_left = dismiss.get_path()
	dismiss.focus_neighbor_right = dismiss.get_path()
	dismiss.focus_neighbor_top = dismiss.get_path()
	dismiss.focus_neighbor_bottom = dismiss.get_path()
	focus_option(0)

func audio_settings_view(settings: Dictionary, page := 0) -> void:
	clear("audio")
	settings_category = SettingsCategory.AUDIO
	audio_page = clampi(page, 0, ArcadeAudioProfile.PATCHES.size() + 2)
	audio_setting_keys.clear()
	var heading := "MIXER" if audio_page == 0 else "SPEAKER / PRESETS"
	var effect := ""
	if audio_page == 2:
		heading = "SOUND LIBRARY / PREVIEW + TUNE"
	elif audio_page >= 3:
		effect = ArcadeAudioProfile.PATCHES.keys()[audio_page - 3]
		heading = ArcadeAudioProfile.PATCHES[effect].label
	var column := _settings_frame("Audio / " + heading,
		"Cabinet: %s. Previews respect mute and sound switches; thruster previews run for one second." % ArcadeAudioProfile.PRESETS[int(settings.audio_preset)])
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	column.add_child(tabs)
	for item: Array in [["MIXER", 0], ["SPEAKER / PRESETS", 1], ["SOUND LIBRARY", 2]]:
		var tab := _button(tabs, item[0], "audio_page", item[1])
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.add_theme_font_size_override("font_size", 17)
		if item[1] == mini(audio_page, 2):
			tab.add_theme_color_override("font_color", AMBER)
	var list := _settings_list(column)
	if audio_page == 1:
		list.add_child(_label("CABINET PRESETS / replaces the six speaker-character settings below", 17, MUTED))
		var presets := HBoxContainer.new()
		presets.add_theme_constant_override("separation", 12)
		list.add_child(presets)
		for i in range(3):
			var preset := _button(presets, ArcadeAudioProfile.PRESETS[i], "audio_preset", i)
			preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			preset.add_theme_font_size_override("font_size", 17)
	var specs: Dictionary = ArcadeAudioProfile.PARAMETERS if effect.is_empty() else ArcadeAudioProfile.effect_specs(effect)
	if audio_page == 2:
		var keys := ArcadeAudioProfile.PATCHES.keys()
		for i in range(keys.size()):
			var card := HBoxContainer.new()
			card.add_theme_constant_override("separation", 12)
			list.add_child(card)
			_setting_row(card, ArcadeAudioProfile.PATCHES[keys[i]].label,
				"Enable or disable this sound; adjust volume, pitch, and duration.", "TUNE >", "audio_page", i + 3)
			var preview := _button(card, "PREVIEW", "audio_preview", i)
			preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		for key: String in specs:
			var spec: Array = specs[key]
			if effect.is_empty() and (int(spec[5]) != audio_page or key in ["audio_preset", "audio_quality"]):
				continue
			audio_setting_keys.append(key)
			var value: Variant = settings[key]
			var text := _audio_value(key, value)
			_setting_row(list, spec[0], _audio_description(key), text, "audio_setting", audio_setting_keys.size() - 1, key)
		if not effect.is_empty():
			_button(list, "PREVIEW THIS SOUND", "audio_preview", audio_page - 3)
	_button(column, "BACK TO SOUND LIBRARY" if not effect.is_empty() else "BACK TO AUDIO SETTINGS", "back")
	focus_option(SETTINGS_CATEGORIES.size() + 3)

static func _audio_value(key: String, value: Variant) -> String:
	if value is bool:
		return "ON" if value else "OFF"
	if key.ends_with("_pitch") or key.ends_with("_length"):
		return "%0.1fx" % float(value)
	return "%d%%" % roundi(float(value) * 100.0)

static func _audio_description(key: String) -> String:
	var descriptions := {
		"audio_master": "Overall output level for the whole cabinet.",
		"sfx": "Gameplay sound effects level, before individual sound volumes.",
		"music": "Background cabinet music level.",
		"mute": "Silence all audio, including previews.",
		"thruster_volume": "Shared level for the two rocket engines.",
		"ui_volume": "Menu navigation and confirmation sound level.",
		"stereo_separation": "Width of the stereo image.",
		"left_pan": "Left engine position: -100% left, 0% center, +100% right.",
		"right_pan": "Right engine position: -100% left, 0% center, +100% right.",
		"retro_distortion": "Saturation and roughness of the cabinet output.",
		"bitcrusher": "Amount of deliberately reduced digital precision.",
		"speaker_filter": "Strength of the old cabinet speaker's limited frequency range.",
		"speaker_hiss": "Independent level of background speaker hiss.",
		"speaker_hum": "Independent level of electrical hum.",
		"speaker_crackle": "Independent amount of intermittent speaker crackle.",
		"crt_audio_sync": "Link electrical audio glitches to CRT signal faults."}
	if descriptions.has(key):
		return descriptions[key]
	if key.ends_with("_enabled"):
		return "Enable this sound in gameplay and previews."
	if key.ends_with("_volume"):
		return "Individual sound volume, combined with the mixer levels."
	if key.ends_with("_pitch"):
		return "Pitch multiplier; 1.0x keeps the original pitch."
	return "Duration multiplier; 1.0x keeps the original timing."

func crt_settings_view(settings: Dictionary, page := 0) -> void:
	clear("crt")
	settings_category = SettingsCategory.DISPLAY
	crt_page = wrapi(page, 0, CRTProfile.PAGES.size())
	var column := _settings_frame("CRT / " + CRTProfile.PAGES[crt_page],
		"Fine-tune one effect group at a time. High Contrast bypasses CRT; Reduced Motion overrides afterglow and instability.")
	var tabs := GridContainer.new()
	tabs.columns = 5
	tabs.add_theme_constant_override("h_separation", 10)
	tabs.add_theme_constant_override("v_separation", 8)
	column.add_child(tabs)
	var names := ["GEOMETRY", "ALIGNMENT", "GLASS / BEZEL", "GLOW", "AFTERGLOW",
		"BURN-IN", "SCANLINES", "SYNC / JITTER", "VERTICAL HOLD", "GHOSTS / NOISE"]
	for i in range(names.size()):
		var tab := _button(tabs, names[i], "crt_page", i)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.add_theme_font_size_override("font_size", 15)
		if i == crt_page:
			tab.add_theme_color_override("font_color", AMBER)
	var list := _settings_list(column)
	var keys := CRTProfile.PARAMETERS.keys()
	for i in range(keys.size()):
		var key: String = keys[i]
		var spec: Array = CRTProfile.PARAMETERS[key]
		if int(spec[5]) != crt_page:
			continue
		var value: Variant = settings[key]
		var text := ("ON" if value else "OFF") if value is bool else ("%0.4f" % float(value)).trim_suffix("0").trim_suffix("0").trim_suffix("0").trim_suffix(".")
		var description := "Switch this effect on or off; related amounts below are saved independently." if value is bool else "Range %s to %s; changes in steps of %s. Return to flight to preview." % [spec[2], spec[3], spec[4]]
		if key == "burn_pattern":
			text = ["LOGO", "GRID", "HUD"][int(value)]
		_setting_row(list, spec[0], description, text, "crt_setting", i, key)
	_button(column, "BACK TO DISPLAY & CRT", "back")
	focus_option(SETTINGS_CATEGORIES.size() + names.size())

static func _intensity(value: float) -> String:
	return "OFF" if is_zero_approx(value) else "%d%%" % roundi(value * 100.0)

func game_hud(level: Dictionary, index: int, is_endless: bool, _retired_practice: bool) -> void:
	clear("game")
	var margin := _margin(root, 32, 25, 32, 0)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_theme_constant_override("separation", 26)
	margin.add_child(row)
	var identity := HBoxContainer.new()
	identity.name = "PilotIdentity"
	identity.add_theme_constant_override("separation", 12)
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(identity)
	var identified := pilot != null and not pilot.login.is_empty()
	if identified:
		identity.name = "PilotBadge"
		pilot_avatar = TextureRect.new()
		pilot_avatar.name = "PilotAvatar"
		pilot_avatar.material = palette.artwork_material()
		pilot_avatar.custom_minimum_size = Vector2(48, 48)
		pilot_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pilot_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pilot_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pilot_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		identity.add_child(pilot_avatar)
		_update_pilot_avatar()
		if scores != null and pilot_avatar.texture == null:
			scores.ensure_avatar(pilot.login)
	var names := _vbox(identity, 1)
	if identified:
		names.custom_minimum_size.x = 330
		var username := _label("@" + pilot.login, 18, AMBER)
		username.name = "PilotHandle"
		username.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		username.clip_text = true
		username.tooltip_text = username.text
		username.mouse_filter = Control.MOUSE_FILTER_PASS
		names.add_child(username)
	names.add_child(_label("ENDLESS / SURVIVAL" if is_endless else "%02d / %s" % [index + 1, Campaign.WORLDS[int(level.world)]], 14, AMBER))
	names.add_child(_label(level.name, 24))
	if level.get("procedural", false):
		names.add_child(_label("SEED %d / %s" % [
			int(level.get("course_seed", 0)),
			"FIXED RANKED MAZE" if level.get("ranked_campaign", false) else "RETRY KEEPS THIS MAZE"], 12, MUTED))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var fields := [["time", "FLIGHT TIME"], ["stars", "STARS"]]
	if is_endless:
		fields = [["time", "FLIGHT TIME"], ["score", "SCORE"], ["streak", "STREAK"], ["stars", "STARS"]]
	for item: Array in fields:
		var group := _vbox(row, 2)
		group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		group.add_child(_label(item[1], 14, MUTED))
		var label := _label("0", 28, AMBER if item[0] == "streak" else TEXT)
		group.add_child(label)
		hud[item[0]] = label
	var pause := _button(row, "II", "pause")
	pause.custom_minimum_size = Vector2(55, 53)
	pause.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pause.tooltip_text = "Pause flight. Switching tabs also pauses safely."
	var bottom := _margin(root, 32, 0, 32, 32)
	bottom.anchor_top = 0.88
	var bottom_row := HBoxContainer.new()
	bottom_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	bottom.add_child(bottom_row)
	var telemetry := _vbox(bottom_row, 3)
	hud.fuel = _label("FUEL  [||||||||||]  100%", 17, AMBER)
	telemetry.add_child(hud.fuel)
	hud.speed = _label("0 m/s", 17, MUTED)
	telemetry.add_child(hud.speed)
	if index == 0 and not is_endless:
		var center := CenterContainer.new()
		center.name = "FirstFlightInstructionCenter"
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(center)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(760, 84)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var panel_style := StyleBoxFlat.new()
		panel_style.bg_color = Color(INK, 0.78)
		panel_style.border_color = Color(AMBER, 0.55)
		panel_style.set_border_width_all(1)
		panel_style.content_margin_left = 20
		panel_style.content_margin_right = 20
		panel_style.content_margin_top = 12
		panel_style.content_margin_bottom = 12
		panel.add_theme_stylebox_override("panel", panel_style)
		center.add_child(panel)
		first_flight_instructions = _label(
			"TURN: SHIFT / ARROWS / A-D\nHOLD BOTH: THRUST  /  RELEASE: COAST" if not touch_controls
			else "LEFT / RIGHT: TURN\nBOTH: THRUST  /  RELEASE: COAST", 20, TEXT)
		first_flight_instructions.name = "FirstFlightInstructions"
		first_flight_instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		first_flight_instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(first_flight_instructions)
		var dismiss := Timer.new()
		dismiss.one_shot = true
		dismiss.wait_time = 4.0
		dismiss.timeout.connect(func() -> void:
			if is_instance_valid(center):
				center.hide())
		root.add_child(dismiss)
		dismiss.start()
	var notice_top := (127 if identified else 102) + (18 if level.get("procedural", false) else 0)
	var notice_margin := _margin(root, 160, notice_top, 160, 0)
	toast = _label("", 20, AMBER)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	notice_margin.add_child(toast)
	if is_endless:
		names.add_child(_label("SEED %d" % int(level.get("course_seed", 0)), 12, MUTED))
		hud.storm = _label("STORM / APPROACHING", 12, MUTED)
		names.add_child(hud.storm)

func update_hud(snapshot: Dictionary) -> void:
	if screen != "game":
		return
	hud.time.text = "%05.2f" % snapshot.time
	if hud.has("score"):
		hud.score.text = "%06d" % int(snapshot.score)
		var streak_text := "x%.1f" % snapshot.streak
		if hud.streak.text != streak_text and float(snapshot.streak) > 1.0 \
				and int(float(snapshot.streak)) > int(hud.streak.text.trim_prefix("x").to_float()):
			_pulse(hud.streak)
		hud.streak.text = streak_text
	var star_text := "%d / %d" % [snapshot.stars, snapshot.total_stars]
	if hud.stars.text != star_text and int(snapshot.stars) > 0:
		_pulse(hud.stars)
	hud.stars.text = star_text
	var bars := clampi(ceili(float(snapshot.fuel) / 10.0), 0, 10)
	hud.fuel.text = "FUEL  [" + "|".repeat(bars) + ".".repeat(10 - bars) + "]  %d%%" % int(snapshot.fuel)
	if snapshot.unlimited:
		hud.fuel.text = "FUEL  /  UNLIMITED"
	hud.fuel.add_theme_color_override("font_color", ORANGE if float(snapshot.fuel) < 20.0 else AMBER)
	hud.speed.text = "%03d m/s" % int(snapshot.speed)
	if hud.has("score"):
		hud.speed.text += "  /  %d m" % int(snapshot.distance)
	if hud.has("storm"):
		var gap := float(snapshot.get("storm_distance", 0.0))
		hud.storm.text = "STORM / %d m BEHIND" % maxi(0, roundi(gap))
		hud.storm.add_theme_color_override("font_color", ORANGE if gap < 650.0 else MUTED)

# A brief overbright pop when an instrument changes for a good reason.
func _pulse(label: Label) -> void:
	if bool(display.settings.get("reduced_motion", false)) or not label.is_inside_tree():
		return
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * 1.45
	label.modulate = Color(1.6, 1.4, 1.1)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate", Color.WHITE, 0.4)

func update_keys(left: bool, right: bool) -> void:
	if is_instance_valid(thrust_left) and is_instance_valid(thrust_right):
		thrust_left.add_theme_color_override("font_color", AMBER if left else MUTED)
		thrust_right.add_theme_color_override("font_color", AMBER if right else MUTED)

func pause_view(level: Dictionary, _is_endless: bool, _retired_practice: bool) -> void:
	clear("pause")
	_overlay()
	var column := _center_column(560)
	column.add_child(_label("TAKE A BREATHER.", 48))
	column.add_child(_label("Your rocket is exactly where you left it.", 21, MUTED))
	_button(column, "RESUME FLIGHT", "resume")
	_button(column, "RETRY FLIGHT" if level.get("procedural", false) else "RETRY FROM START", "retry")
	if level.get("procedural", false) and not level.get("ranked_campaign", false):
		_button(column, "NEW MAZE / NEW SEED", "new_maze")
	_button(column, "SETTINGS", "settings")
	_button(column, "BACK TO FLIGHT DECK", "title")
	_footer()
	_focus_first()

func results(world: FlightWorld, record: Dictionary, is_endless: bool, index: int) -> void:
	clear("results")
	_overlay()
	var column := _center_column(670)
	column.add_theme_constant_override("separation", 8)
	var heading := "SHIFT ENDED." if is_endless else "CAMPAIGN COMPLETE." if index == Campaign.LEVEL_COUNT - 1 else "NICELY SHIFTED."
	var new_record := not world.practice and (
		bool(record.get("new_best", false)) or bool(record.get("new_all_stars_best", false)))
	var celebration := _label(("NEW HIGH SCORE!" if is_endless else "NEW BEST TIME!") if new_record else heading, 49, AMBER)
	column.add_child(celebration)
	if new_record:
		celebration.name = "HighScoreBanner"
		var effect := RecordCelebration.new()
		effect.name = "HighScoreCelebration"
		effect.banner = celebration
		effect.palette = palette
		effect.reduced_motion = bool(display.settings.get("reduced_motion", false)) \
			or bool(display.settings.get("contrast", false))
		effect.glow_enabled = bool(display.settings.get("glow_enabled", true)) \
			and not bool(display.settings.get("contrast", false))
		root.add_child(effect)
		root.move_child(effect, 1)
	var label := "SURVIVAL REPORT" if is_endless else str(world.level.name)
	column.add_child(_label(label, 22, ORANGE))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	column.add_child(row)
	var figures := [["FLIGHT TIME", "%.3fs" % (float(world.ticks) / 120.0) if not is_endless else "%.2fs" % world.elapsed]]
	if is_endless:
		figures.append(["SCORE", "%06d" % roundi(world.points)])
	for item: Array in figures:
		var group := _vbox(row, 4)
		group.add_child(_label(item[0], 14, MUTED))
		group.add_child(_label(item[1], 37))
	if record.has("landing"):
		column.add_child(_label(str(record.landing), 16, AMBER))
	if record.get("new_best", false) or (not is_endless and record.get("new_all_stars_best", false)):
		column.add_child(_label("NEW ENDLESS PERSONAL BEST" if is_endless else "NEW PERSONAL BEST", 19, AMBER))
	if is_endless:
		column.add_child(_label("NORMAL COURSE / SEED %d" % world.course_seed, 17, AMBER))
	if world.level.get("procedural", false):
		column.add_child(_label("MAZE SEED %d / %s" % [world.course_seed,
			"FIXED RANKED MAZE" if world.level.get("ranked_campaign", false) else "PERSONAL BEST FOR THIS SEED"], 14, MUTED))
	if not is_endless:
		score_status = _label("Online score status...", 15, AMBER)
		score_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(score_status)
	var actions := _vbox(column, 8)
	actions.name = "ResultActions"
	var can_continue := not is_endless and index < Campaign.LEVEL_COUNT - 1 and bool(record.get("next_unlocked", false))
	var next := _button(actions, "NEXT MAP", "next", 0, not can_continue)
	next.tooltip_text = "Continue to the next map." if can_continue else "No next map in Endless." if is_endless else "Campaign complete." if index == Campaign.LEVEL_COUNT - 1 else "Finish this flight to unlock the next map."
	_button(actions, "RETRY", "retry")
	_button(actions, "MAIN MENU", "title")
	var share := _button(actions, "SAVE SHARE CARD", "share_card")
	share.name = "ShareCardButton"
	share.tooltip_text = "Save a PNG of this flight and your time to share."
	share_status = _label("", 14, MUTED)
	share_status.name = "ShareCardStatus"
	share_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	share_status.hide()
	column.add_child(share_status)
	_focus_first()

func update_share_card(message: String, busy := false) -> void:
	if screen != "results" or not is_instance_valid(share_status):
		return
	share_status.text = message
	share_status.visible = not message.is_empty()
	for button: Button in buttons:
		if button.get_meta("action") == "share_card":
			button.disabled = busy
			button.text = "SAVING SHARE CARD..." if busy else "SAVE SHARE CARD"

func update_score_result(message: String, _retryable: bool) -> void:
	if screen != "results" or not is_instance_valid(score_status):
		return
	score_status.text = message

func update_online_status() -> void:
	if screen != "title" or not is_instance_valid(online_status):
		return
	if scores == null or not scores.enabled():
		online_status.text = "ONLINE SCORES / OFFLINE"
	elif not scores.table_errors.is_empty():
		online_status.text = "ONLINE SCORES / %s / %d TABLES UNAVAILABLE\nPlay continues; eligible scores still attempt submission." % [
			scores.environment.to_upper(), scores.table_errors.size()]
	else:
		online_status.text = "ONLINE SCORES / %s / %d OF 23 TOP-10 TABLES LOADED" % [
			scores.environment.to_upper(), scores.tables.size()]

func scores_view(index: int) -> void:
	clear("scores")
	_overlay()
	var column := _score_column(score_table_width())
	column.add_theme_constant_override("separation", 12)
	var board := CampaignScoreProtocol.board_at(index)
	column.add_child(_label("TOP 10 / " + str(board.get("display_name", "CAMPAIGN")), 30, AMBER))
	column.add_child(_label("TIME-ONLY RANKING / FASTEST FINISH FIRST", 16, AMBER))
	var environment := scores.environment if scores != null else "offline"
	column.add_child(_label("ENVIRONMENT / " + environment.to_upper(), 16, MUTED))
	if scores == null or not scores.enabled():
		column.add_child(_label("Online leaderboards are disabled.", 20))
	elif scores.table_errors.has(index):
		var error_label := _label("Leaderboard unavailable: " + str(scores.table_errors[index]), 18, ORANGE)
		error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(error_label)
	elif not scores.tables.has(index):
		column.add_child(_label("Loading top 10...", 20))
	else:
		var entries: Array = scores.tables[index]
		if entries.is_empty():
			column.add_child(_label("No times yet. An empty place qualifies.", 20))
		else:
			_score_header(column)
		for entry: Dictionary in entries:
			_attract_score_row(column, entry)
	_button(column, "REFRESH TOP 10", "refresh_scores")
	_button(column, "BACK TO RESULTS", "score_back")
	_footer()
	_focus_first()

func attract_scores_view(index: int) -> void:
	clear("attract")
	_topline("FLIGHT TIME HONOURS  /  FLIGHT %02d OF %02d" % [index + 1, Campaign.LEVEL_COUNT])
	var column := _score_column(score_table_width())
	column.add_theme_constant_override("separation", 8)
	var heading := _label("BEST TIMES", 48, AMBER)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var board := CampaignScoreProtocol.board_at(index)
	var flight := _label("%02d / %s" % [index + 1, str(board.get("display_name", "CAMPAIGN")).to_upper()], 28, ORANGE)
	flight.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(flight)
	_score_header(column)
	if scores != null and scores.tables.has(index):
		var entries: Array = scores.tables[index]
		if entries.is_empty():
			_attract_message(column, "NO TIMES YET / BE THE FIRST PILOT ON THE BOARD")
		for entry: Dictionary in entries:
			_attract_score_row(column, entry)
	elif scores == null or not scores.enabled():
		_attract_message(column, "ONLINE LEADERBOARDS / OFFLINE")
	elif scores.table_errors.has(index):
		_attract_message(column, "LEADERBOARD UNAVAILABLE / FLIGHT RECORDS WILL RETURN")
	else:
		_attract_message(column, "CONNECTING TO FLIGHT RECORDS / LOADING TOP 10...")
	_score_browse_footer()

func _attract_message(column: VBoxContainer, text: String) -> void:
	var message := _label(text, 22, MUTED)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(message)

func _attract_score_row(column: VBoxContainer, entry: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 42
	row.add_theme_constant_override("separation", SCORE_COLUMN_GAP)
	column.add_child(row)
	var position := int(entry.position)
	var first_place := position == 1
	if first_place:
		_add_leader_underline(row)
	var rank := _label("%02d" % position, 26, AMBER if first_place else TEXT)
	rank.custom_minimum_size.x = SCORE_RANK_WIDTH
	rank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(rank)
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(SCORE_AVATAR_SIZE, SCORE_AVATAR_SIZE)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(badge)
	var fallback := _label(str(entry.username).substr(0, 2).to_upper(), 20, MUTED)
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(fallback)
	var avatar := TextureRect.new()
	avatar.name = "ScoreAvatar%02d" % position
	avatar.material = palette.artwork_material()
	avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(avatar)
	var username := str(entry.username)
	var key := username.to_lower()
	_score_avatars[key] = {"image": avatar, "fallback": fallback}
	_update_score_avatar(key)
	scores.ensure_avatar(username)
	var name_label := _label(username, SCORE_NAME_FONT_SIZE)
	name_label.name = "ScoreName%02d" % position
	name_label.custom_minimum_size.x = username_column_width()
	name_label.clip_text = true
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	var score := _label("%.3fs" % (float(CampaignScores.completion_ticks(entry)) / 120.0), SCORE_TIME_FONT_SIZE)
	score.name = "ScoreTime%02d" % position
	score.custom_minimum_size.x = score_time_width()
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(score)

func _add_leader_underline(row: HBoxContainer) -> void:
	var underline := Line2D.new()
	underline.name = "FirstPlaceUnderline"
	underline.default_color = AMBER
	underline.width = 1.5
	underline.antialiased = true
	underline.modulate.a = 0.28
	row.add_child(underline)
	var fit_line := func() -> void:
		underline.position.y = row.size.y + 2.0
		underline.points = PackedVector2Array([Vector2.ZERO, Vector2(row.size.x, 0.0)])
	row.resized.connect(fit_line)
	fit_line.call()
	if display.settings.get("reduced_motion", false) or display.settings.get("contrast", false):
		return
	# Flicker at the left edge, then sweep under the row once.
	underline.scale.x = 0.05
	underline.modulate.a = 0.18
	var tween := underline.create_tween()
	tween.tween_property(underline, "modulate:a", 0.48, 0.08)
	tween.tween_property(underline, "modulate:a", 0.18, 0.10)
	tween.tween_property(underline, "scale:x", 1.0, 0.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(underline, "modulate:a", 0.48, 0.20)
	tween.tween_property(underline, "modulate:a", 0.28, 0.25)

func _score_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.name = "ScoreHeader"
	header.add_theme_constant_override("separation", SCORE_COLUMN_GAP)
	column.add_child(header)
	var rank_heading := _label("RANK", 18, AMBER)
	rank_heading.custom_minimum_size.x = SCORE_RANK_WIDTH
	header.add_child(rank_heading)
	var pilot_heading := _label("USERNAME", 18, AMBER)
	pilot_heading.custom_minimum_size.x = SCORE_AVATAR_SIZE + SCORE_COLUMN_GAP + username_column_width()
	header.add_child(pilot_heading)
	var score_heading := _label("FLIGHT TIME", 18, AMBER)
	score_heading.custom_minimum_size.x = score_time_width()
	score_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(score_heading)

# GitHub usernames are at most 39 letters, digits or hyphens. Size the pilot column for
# 39 of the widest such glyph so every leaderboard keeps one compact, centred width.
static func username_column_width() -> float:
	var font := VectorFont.font()
	var widest := ""
	var widest_size := 0.0
	for glyph in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-":
		var glyph_size := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, SCORE_NAME_FONT_SIZE).x
		if glyph_size > widest_size:
			widest = glyph
			widest_size = glyph_size
	return ceilf(font.get_string_size(widest.repeat(GITHUB_USERNAME_MAX), HORIZONTAL_ALIGNMENT_LEFT, -1, SCORE_NAME_FONT_SIZE).x)

static func score_time_width() -> float:
	return ceilf(VectorFont.font().get_string_size("000.000s", HORIZONTAL_ALIGNMENT_LEFT, -1, SCORE_TIME_FONT_SIZE).x)

static func score_table_width() -> int:
	return ceili(SCORE_RANK_WIDTH + score_time_width() + SCORE_AVATAR_SIZE + username_column_width() + 3 * SCORE_COLUMN_GAP)

func _update_score_avatar(username: String) -> void:
	if pilot != null and username.to_lower() == pilot.login.to_lower():
		_update_pilot_avatar()
	if not _score_avatars.has(username) or scores == null:
		return
	var badge: Dictionary = _score_avatars[username]
	badge.image.texture = scores.avatars.get(username)
	badge.fallback.visible = badge.image.texture == null

func _overlay() -> void:
	var shade := ColorRect.new()
	shade.color = Color(INK, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)

func _score_column(width: int) -> VBoxContainer:
	var margin := _margin(root, 64, 80, 64, 80)
	var column := _vbox(margin)
	column.custom_minimum_size.x = width
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return column

func _center_column(width: int) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var column := _vbox(center, 20)
	column.custom_minimum_size.x = width
	return column

static func _number(value: float) -> String:
	return "%.1fk" % (value / 1000.0) if value >= 1000.0 else str(roundi(value))
