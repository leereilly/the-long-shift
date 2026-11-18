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
const PARODY_LOGOS := [
	["TESLOP", preload("res://assets/logos/teslop-logo.svg"), 76.0],
	["SPACEFLEX", preload("res://assets/logos/spaceflex-logo.svg"), 180.0],
	["STARLEAK", preload("res://assets/logos/starleak-logo.svg"), 128.0],
]

var root: Control
var buttons: Array[Button] = []
var selected := 0
var screen := "title"
var hud: Dictionary = {}
var toast: Label
var tutorial: Label
var thrust_left: Label
var thrust_right: Label
var _theme: Theme
var display: CRTDisplay
var crt: TextureRect
var crt_page := 0
var audio_page := 0
var audio_setting_keys: Array[String] = []
var pilot: GitHubPilot
var pilot_avatar: TextureRect
var scores: CampaignScores
var score_status: Label
var score_retry: Button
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
	for key: String in ["font_color", "caret_color", "font_placeholder_color", "selection_color"]:
		if palette.id == "defaultamber":
			if _theme.has_color(key, "LineEdit"):
				_theme.clear_color(key, "LineEdit")
		else:
			_theme.set_color(key, "LineEdit", Color(AMBER, 0.25) if key == "selection_color" else TEXT)
	for state_name: String in ["normal", "focus"]:
		if palette.id == "defaultamber":
			if _theme.has_stylebox(state_name, "LineEdit"):
				_theme.clear_stylebox(state_name, "LineEdit")
		else:
			_theme.set_stylebox(state_name, "LineEdit", _theme.get_stylebox(state_name, "Button"))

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
	var title_mark := TextureRect.new()
	title_mark.texture = WORDMARK
	title_mark.position = Vector2(790, 145)
	title_mark.size = Vector2(540, 202)
	plate.add_child(title_mark)
	var system_mark := _label("SH / FLIGHT SYSTEMS", 16, Color.WHITE)
	system_mark.position = Vector2(64, 26)
	plate.add_child(system_mark)
	var telemetry_mark := _label("FUEL  [||||||||||]  100%                 FLIGHT SYSTEMS / ONLINE", 17, Color.WHITE)
	telemetry_mark.position = Vector2(32, 800)
	plate.add_child(telemetry_mark)
	return plate.get_texture()

func clear(next_screen: String) -> void:
	screen = next_screen
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		if window.shiftHappensSetScreen != null:
			window.shiftHappensSetScreen(next_screen)
	display.set_screen(next_screen)
	buttons.clear()
	hud.clear()
	selected = 0
	tutorial = null
	toast = null
	thrust_left = null
	thrust_right = null
	pilot_avatar = null
	online_status = null
	_score_avatars.clear()
	for child: Node in root.get_children():
		root.remove_child(child)
		child.queue_free()

static func control_text(text: String, touch: bool) -> String:
	if not touch:
		return text
	for pair: Array in [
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
	button.pressed.connect(func() -> void: action_requested.emit(action, value))
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			selected = buttons.find(button)
			button.grab_focus())
	parent.add_child(button)
	buttons.append(button)
	return button

func _focus_first() -> void:
	for i in range(buttons.size()):
		if not buttons[i].disabled:
			selected = i
			buttons[i].grab_focus()
			break

func cycle() -> void:
	if buttons.is_empty():
		return
	for i in range(buttons.size()):
		selected = (selected + 1) % buttons.size()
		if not buttons[selected].disabled:
			buttons[selected].grab_focus()
			return

func confirm() -> void:
	if not buttons.is_empty() and not buttons[selected].disabled:
		buttons[selected].pressed.emit()

func focus_option(index: int) -> void:
	selected = index
	buttons[index].grab_focus()
	var scroll := buttons[index].get_parent().get_parent() as ScrollContainer
	if scroll != null:
		# Rebuilt containers need their layout pass before restoring a scrolled option.
		scroll.ensure_control_visible.call_deferred(buttons[index])

func _footer(text := "LEFT SHIFT   select     /     RIGHT SHIFT   confirm     /     mouse works too") -> void:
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
	row.add_child(_label("SH / FLIGHT SYSTEMS", 16, AMBER))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var context := _label(right_text, 16, MUTED)
	context.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(context)

func _update_pilot_avatar() -> void:
	if is_instance_valid(pilot_avatar):
		pilot_avatar.texture = pilot.avatar
		pilot_avatar.visible = pilot.avatar != null

func startup_view() -> FlightStartup:
	clear("startup")
	var startup := FlightStartup.new()
	startup.touch_controls = touch_controls
	startup.apply_palette(palette)
	startup.reduced_motion = bool(display.settings.get("reduced_motion", false))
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
	view.shake_scale = float(display.settings.get("shake", 1.0))
	root.add_child(view)
	return view

func pilot_view() -> CampaignPilotPrompt:
	clear("pilot")
	var prompt := CampaignPilotPrompt.new()
	prompt.palette = palette
	prompt.pilot = pilot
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
	var menu_margin := _margin(root, 80, 460, 0, 35)
	menu_margin.anchor_right = 0.37
	var box := _vbox(menu_margin, 8)
	for item: Array in [
		["01    CONTINUE CAMPAIGN" if progress.data.campaign_intro_seen else "01    PLAY CAMPAIGN", "play"],
		["02    ENDLESS", "endless"],
		["03    FLIGHT LOG", "levels"],
		["04    SETTINGS / AUDIO + CRT", "settings"],
		["05    HIGH SCORES", "high_scores"],
		["06    CREDITS", "credits"],
		["07    EXIT GAME", "exit"]]:
		var button := _button(box, item[0], item[1])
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
		var source: Texture2D = entry[1]
		var cropped := AtlasTexture.new()
		cropped.atlas = source
		# The supplied SVGs have different transparent margins; align the visible marks.
		cropped.region = Rect2(source.get_image().get_used_rect())
		cropped.filter_clip = true
		var logo := TextureRect.new()
		logo.name = entry[0]
		logo.texture = cropped
		logo.material = palette.artwork_material()
		logo.custom_minimum_size = Vector2(entry[2], 64)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.self_modulate = Color(1, 1, 1, 0.62)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.accessibility_name = entry[0]
		row.add_child(logo)

func credits_view() -> void:
	clear("credits")
	_overlay()
	_topline("FLIGHT DECK  /  CREDITS")
	var column := _center_column(900)
	column.add_child(_label("CREDITS", 44, AMBER))
	column.add_child(_label("Created for GitHub Game Off 2026", 28, AMBER))
	for line: String in ["Vibing: @leereilly", "Testing: @callumreilly",
		"Crafting: GitHub Copilot CLI, ChatGPT Sol 6.1"]:
		var credit := _label(line, 24)
		credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(credit)
	var disclaimer := _label("All characters and companies in this game are fictional. Any resemblance to actual persons, living or dead, to great, world-changing companies, or to actual events is purely coincidental.", 18, MUTED)
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(disclaimer)
	_button(column, "BACK TO FLIGHT DECK", "back")
	_footer()
	_focus_first()

func exit_view() -> void:
	clear("exit")
	_overlay()
	_topline("FLIGHT SYSTEMS  /  POWER OFF")
	var column := _vbox(_margin(root, 360, 300, 360, 200), 24)
	column.add_child(_label("Exit game?", 40))
	column.add_child(_label("Your progress will be saved.", 22, MUTED))
	_button(column, "YES / LEFT SHIFT", "exit_confirm")
	_button(column, "NO / RIGHT SHIFT", "back")
	_footer("LEFT SHIFT   yes, exit     /     RIGHT SHIFT   no, return     /     ESC   cancel")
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
		var status := "%s  /  %.2fs" % [record.medal, float(record.time)] if not record.is_empty() else "READY"
		var locked := not progress.is_unlocked(i)
		if locked:
			status = "LOCKED / BRONZE IN FLIGHT %02d" % i
		var button := _button(grid, "%02d  %s\n%s" % [i + 1, levels[i].name, status], "level", i, locked)
		button.custom_minimum_size = Vector2(300, 76)
		button.add_theme_font_size_override("font_size", 17)
		var times: Dictionary = levels[i].medal_times
		button.tooltip_text = "GOLD %.0fs / SILVER %.0fs / BRONZE %.0fs\n%s" % [
			times.gold, times.silver, times.bronze,
			"Targets adjust to the generated maze; see the flight HUD." if levels[i].get("procedural", false)
			else "Bronze or better unlocks the next flight. Collect all three stars."]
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
	_footer("LEFT SHIFT   next flight     /     RIGHT SHIFT   launch     /     BRONZE UNLOCKS THE NEXT FLIGHT")
	_focus_first()

func settings_view(settings: Dictionary) -> void:
	clear("settings")
	_overlay()
	_topline("CONFIGURATION  /  PILOT PREFERENCES")
	var margin := _margin(root, 120, 100, 120, 95)
	var column := _vbox(margin, 11)
	column.add_child(_label("Make yourself comfortable.", 40))
	column.add_child(_label("Select an option to cycle it. Preferences are saved automatically.", 19, MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)
	var options := [
		["SOUND EFFECTS", "sfx", "%d%%" % roundi(float(settings.sfx) * 100)],
		["MUSIC", "music", "%d%%" % roundi(float(settings.music) * 100)],
		["MUTE ALL AUDIO", "mute", "ON" if settings.mute else "OFF"],
		["REDUCED MOTION / FLASH", "reduced_motion", "ON" if settings.reduced_motion else "OFF"],
		["SCREEN SHAKE", "shake", "%d%%" % roundi(float(settings.shake) * 100)],
		["HIGH CONTRAST", "contrast", "ON" if settings.contrast else "OFF"],
		["PRACTICE MODE", "practice", "ON" if settings.practice else "OFF"],
		["ALL-STARS GHOST", "ghost", "ON" if settings.ghost else "OFF"],
		["SCREEN BURN-IN", "burn_in", _intensity(float(settings.burn_in))],
		["SCANLINES", "scanlines", _intensity(float(settings.scanlines))],
		["MOTION BLUR", "motion_blur", _intensity(float(settings.motion_blur))],
		["CURVED SCREEN", "curvature", _intensity(float(settings.curvature))],
		["COLOR SCHEME", "color_scheme", FlightPalette.SCHEMES[settings.get("color_scheme", "defaultamber")][0].to_upper()]
	]
	for i in range(options.size()):
		var option: Array = options[i]
		var button := _button(grid, "%s\n%s" % [option[0], option[2]], "setting", i)
		button.custom_minimum_size = Vector2(380, 80)
		button.add_theme_font_size_override("font_size", 17)
	column.add_child(_label("High contrast bypasses CRT effects. Reduced motion disables afterglow and instability.\nSettings stay unfiltered. Return to flight to see your calibration.", 17, MUTED))
	column.add_child(_label("PRACTICE: unlimited fuel and checkpoints. No records or progression.", 17, MUTED))
	_button(column, "AUDIO / ARCADE SOUND ENGINE", "audio")
	_button(column, "ADVANCED CRT CALIBRATION", "crt")
	_button(column, "BACK", "back")
	_footer()
	_focus_first()

func audio_settings_view(settings: Dictionary, page := 0) -> void:
	clear("audio")
	_overlay()
	audio_page = clampi(page, 0, ArcadeAudioProfile.PATCHES.size() + 2)
	audio_setting_keys.clear()
	_topline("AUDIO  /  PROCEDURAL CABINET SYNTHESIZER")
	var margin := _margin(root, 80, 90, 80, 75)
	var column := _vbox(margin, 12)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 16)
	column.add_child(tabs)
	for item: Array in [["MIXER / QUALITY", 0], ["SPEAKER / PRESETS", 1], ["SOUND LIBRARY", 2]]:
		_button(tabs, item[0], "audio_page", item[1])
	var heading := "MIXER / QUALITY" if audio_page == 0 else "SPEAKER / PRESETS"
	var effect := ""
	if audio_page == 2:
		heading = "SOUND LIBRARY / PREVIEW + TUNE"
	elif audio_page >= 3:
		effect = ArcadeAudioProfile.PATCHES.keys()[audio_page - 3]
		heading = ArcadeAudioProfile.PATCHES[effect].label
	column.add_child(_label(heading, 34))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	if audio_page == 1:
		for i in range(3):
			_button(grid, ArcadeAudioProfile.PRESETS[i], "audio_preset", i).add_theme_font_size_override("font_size", 17)
	var specs: Dictionary = ArcadeAudioProfile.PARAMETERS if effect.is_empty() else ArcadeAudioProfile.effect_specs(effect)
	if audio_page == 2:
		var keys := ArcadeAudioProfile.PATCHES.keys()
		for i in range(keys.size()):
			var card := _vbox(grid, 4)
			card.add_child(_label(ArcadeAudioProfile.PATCHES[keys[i]].label, 17, AMBER))
			_button(card, "PREVIEW", "audio_preview", i)
			_button(card, "TUNE / ENABLE", "audio_page", i + 3)
	else:
		for key: String in specs:
			var spec: Array = specs[key]
			if effect.is_empty() and (int(spec[5]) != audio_page or key == "audio_preset"):
				continue
			audio_setting_keys.append(key)
			var value: Variant = settings[key]
			var text := ("ON" if value else "OFF") if value is bool else str(snappedf(float(value), 0.001))
			if key == "audio_quality":
				text = "%d Hz" % ArcadeAudioProfile.RATES[int(value)]
			var button := _button(grid, "%s\n%s" % [spec[0], text], "audio_setting", audio_setting_keys.size() - 1)
			button.custom_minimum_size = Vector2(380, 76)
			button.add_theme_font_size_override("font_size", 17)
		if not effect.is_empty():
			_button(grid, "PREVIEW THIS SOUND", "audio_preview", audio_page - 3)
	column.add_child(_label("CABINET: %s   /   No external samples. Previews respect mute and effect switches.\nThruster previews run for one second. Music and speaker artifacts have independent levels." % ArcadeAudioProfile.PRESETS[int(settings.audio_preset)], 17, MUTED))
	_button(column, "BACK TO SETTINGS", "back")
	_footer()
	_focus_first()

func crt_settings_view(settings: Dictionary, page := 0) -> void:
	clear("crt")
	_overlay()
	crt_page = wrapi(page, 0, CRTProfile.PAGES.size())
	_topline("CRT CALIBRATION  /  %02d OF %02d" % [crt_page + 1, CRTProfile.PAGES.size()])
	var margin := _margin(root, 80, 100, 80, 80)
	var column := _vbox(margin, 12)
	column.add_child(_label(CRTProfile.PAGES[crt_page], 36))
	column.add_child(_label("Select to cycle. Values save automatically. This interface is unfiltered.", 18, MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	var keys := CRTProfile.PARAMETERS.keys()
	for i in range(keys.size()):
		var key: String = keys[i]
		var spec: Array = CRTProfile.PARAMETERS[key]
		if int(spec[5]) != crt_page:
			continue
		var value: Variant = settings[key]
		var text := ("ON" if value else "OFF") if value is bool else ("%0.4f" % float(value)).trim_suffix("0").trim_suffix("0").trim_suffix("0").trim_suffix(".")
		var button := _button(grid, "%s\n%s" % [spec[0], text], "crt_setting", i)
		button.custom_minimum_size = Vector2(380, 76)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 16)
		button.tooltip_text = "Range %s to %s; step %s" % [spec[2], spec[3], spec[4]]
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 20)
	column.add_child(navigation)
	_button(navigation, "< PREVIOUS", "crt_page", crt_page - 1)
	_button(navigation, "NEXT >", "crt_page", crt_page + 1)
	_button(navigation, "BACK TO SETTINGS", "back")
	column.add_child(_label("Afterglow: half-resolution feedback, no duplicate scene rendering.\nBurn-in is simulated artwork, not physical monitor damage.", 17, MUTED))
	_focus_first()

static func _intensity(value: float) -> String:
	return "OFF" if is_zero_approx(value) else "%d%%" % roundi(value * 100.0)

func game_hud(level: Dictionary, index: int, is_endless: bool, is_practice: bool) -> void:
	clear("game")
	var margin := _margin(root, 32, 25, 32, 0)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_theme_constant_override("separation", 26)
	margin.add_child(row)
	var identity := HBoxContainer.new()
	identity.name = "FlightIdentity"
	identity.add_theme_constant_override("separation", 12)
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(identity)
	var identified := pilot != null and pilot.eligible
	if identified:
		identity.name = "PilotBadge"
		pilot_avatar = TextureRect.new()
		pilot_avatar.material = palette.artwork_material()
		pilot_avatar.custom_minimum_size = Vector2(48, 48)
		pilot_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pilot_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pilot_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pilot_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		identity.add_child(pilot_avatar)
		_update_pilot_avatar()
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
	if is_practice:
		telemetry.add_child(_label("PRACTICE / NO RECORDS", 14, ORANGE))
	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(filler)
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_END
	keys.add_theme_constant_override("separation", 12)
	bottom_row.add_child(keys)
	thrust_left = _label("[ L SHIFT ]", 16, MUTED)
	thrust_right = _label("[ R SHIFT ]", 16, MUTED)
	keys.add_child(thrust_left)
	keys.add_child(thrust_right)
	var prompt_margin := _margin(root, 300, 0, 300, 32)
	prompt_margin.anchor_top = 0.76
	tutorial = _label("", 19, TEXT)
	tutorial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Long briefings grow upward from the bottom edge instead of running off the glass.
	var prompt_stack := VBoxContainer.new()
	prompt_stack.alignment = BoxContainer.ALIGNMENT_END
	prompt_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_margin.add_child(prompt_stack)
	prompt_stack.add_child(tutorial)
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
	tutorial.text = control_text(snapshot.prompt, touch_controls)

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
	if is_instance_valid(thrust_left):
		thrust_left.add_theme_color_override("font_color", AMBER if left else MUTED)
		thrust_right.add_theme_color_override("font_color", AMBER if right else MUTED)

func pause_view(level: Dictionary = {}) -> void:
	clear("pause")
	_overlay()
	var column := _center_column(560)
	column.add_child(_label("TAKE A BREATHER.", 48))
	column.add_child(_label("Your rocket is exactly where you left it.", 21, MUTED))
	_button(column, "RESUME FLIGHT", "resume")
	_button(column, "RETRY THIS MAZE" if level.get("procedural", false) else "RETRY FROM START", "retry")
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
	column.add_theme_constant_override("separation", 10)
	var heading := "SHIFT ENDED." if is_endless else "CAMPAIGN COMPLETE." if index == Campaign.LEVEL_COUNT - 1 else "NICELY SHIFTED."
	var new_record := not world.practice and (
		bool(record.get("new_best", false)) or bool(record.get("new_all_stars_best", false)))
	if world.breath.state == BreathRescue.State.WON:
		heading = "YOU BLEW IT!"
	var celebration := _label("NEW HIGH SCORE!" if new_record else heading, 49, AMBER)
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
	if world.breath.state == BreathRescue.State.WON:
		if new_record:
			column.add_child(_label(heading, 25, AMBER))
		column.add_child(_label("And somehow, that's a good thing.", 19, AMBER))
		if not new_record and not bool(display.settings.get("reduced_motion", false)):
			celebration.modulate.a = 0.55
			celebration.create_tween().tween_property(celebration, "modulate:a", 1.0, 0.35)
	var medal_text := "NO MEDAL" if world.medal() == "NO MEDAL" else world.medal() + " MEDAL"
	var label := "SURVIVAL REPORT" if is_endless else "%s  /  %s" % [medal_text, world.level.name]
	column.add_child(_label(label, 22, ORANGE))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	column.add_child(row)
	var figures := [["FLIGHT TIME", "%.3fs" % (float(world.ticks) / 120.0) if not is_endless else "%.2fs" % world.elapsed],
		["SCORE" if is_endless else "TIME SCORE", "%06d" % roundi(world.points)],
		["STARS", str(world.collected_count())]]
	if record.has("style"):
		figures.append(["STYLE", str(record.style.letter)])
	for item: Array in figures:
		var group := _vbox(row, 4)
		group.add_child(_label(item[0], 14, MUTED))
		group.add_child(_label(item[1], 37, AMBER if item[0] == "STYLE" else null))
	if record.has("landing"):
		column.add_child(_label(str(record.landing), 16, AMBER))
	if world.practice:
		column.add_child(_label("PRACTICE FLIGHT / NO RECORDS SAVED", 18, MUTED))
	elif not is_endless and record.get("new_all_stars_best", false):
		column.add_child(_label("NEW ALL-STARS BEST / THIS SEED" if world.level.get("procedural", false)
			else "NEW ALL-STARS BEST / GHOST RECORDED", 19, AMBER))
	elif record.get("new_best", false):
		column.add_child(_label("NEW ENDLESS PERSONAL BEST" if is_endless else "NEW PERSONAL BEST", 19, AMBER))
	if is_endless:
		column.add_child(_label("Previous best  %06d" % int(record.get("previous_score", 0)), 18, MUTED))
		column.add_child(_label("NORMAL COURSE / SEED %d" % world.course_seed, 17, AMBER))
	if float(record.get("previous_time", 0.0)) > 0.0 and not is_endless:
		column.add_child(_label("Previous best  %.2fs" % float(record.previous_time), 18, MUTED))
	if not is_endless and index < Campaign.LEVEL_COUNT - 1:
		var can_continue: bool = record.get("next_unlocked", false)
		var next := _button(column, "NEXT FLIGHT" if can_continue else "NEXT FLIGHT / BRONZE REQUIRED", "next", 0, not can_continue)
		next.tooltip_text = "Earn bronze in %.0fs or less to unlock the next flight. Practice cannot unlock flights." % float(world.level.medal_times.bronze)
	if world.level.get("procedural", false):
		column.add_child(_label("MAZE SEED %d / %s" % [world.course_seed,
			"FIXED RANKED MAZE" if world.level.get("ranked_campaign", false) else "PERSONAL BEST FOR THIS SEED"], 14, MUTED))
	if not is_endless:
		column.add_child(_label(CampaignScoreProtocol.NOTICE, 14, MUTED))
		score_status = _label("Online score status...", 15, AMBER)
		score_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(score_status)
		score_retry = _button(column, "RETRY ONLINE SUBMISSION / SAME RECEIPT", "retry_score")
		score_retry.hide()
	_button(column, "RETRY SAME COURSE" if is_endless else "RETRY THIS MAZE" if world.level.get("procedural", false) else "ONE MORE TRY", "retry")
	if world.level.get("procedural", false) and not world.level.get("ranked_campaign", false):
		_button(column, "NEW MAZE / NEW SEED", "new_maze")
	if is_endless:
		_button(column, "NEW COURSE / NORMAL", "new_course")
	elif index == Campaign.LEVEL_COUNT - 1:
		_button(column, "FLY THE LANDING AGAIN", "finale")
	_button(column, "BACK TO FLIGHT DECK", "title")
	_footer()
	_focus_first()

func update_score_result(message: String, retryable: bool) -> void:
	if screen != "results" or not is_instance_valid(score_status):
		return
	score_status.text = message
	score_retry.visible = retryable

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
	var column := _score_column(900)
	column.add_theme_constant_override("separation", 12)
	var board := CampaignScoreProtocol.board_at(index)
	column.add_child(_label("TOP 10 / " + str(board.get("display_name", "CAMPAIGN")), 30, AMBER))
	column.add_child(_label("TIME-ONLY RANKING / FASTER FINISHES SCORE HIGHER", 16, AMBER))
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
			column.add_child(_label("No scores yet. An empty place qualifies.", 20))
		for entry: Dictionary in entries:
			column.add_child(_label("%02d   %-24s   %06d   /   %.3fs" % [
				int(entry.position), str(entry.username), int(entry.score),
				float(FlightWorld.CAMPAIGN_MAX_TICKS + 1 - int(entry.score)) / 120.0], 22))
	_button(column, "REFRESH TOP 10", "refresh_scores")
	_button(column, "BACK TO RESULTS", "score_back")
	_footer()
	_focus_first()

func attract_scores_view(index: int) -> void:
	clear("attract")
	_topline("HIGH SCORE HONOURS  /  FLIGHT %02d OF %02d" % [index + 1, Campaign.LEVEL_COUNT])
	var column := _score_column(1040)
	column.add_theme_constant_override("separation", 8)
	var heading := _label("HIGH SCORES", 48, AMBER)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var board := CampaignScoreProtocol.board_at(index)
	var flight := _label("%02d / %s" % [index + 1, str(board.get("display_name", "CAMPAIGN")).to_upper()], 28, ORANGE)
	flight.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(flight)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	column.add_child(header)
	var rank_heading := _label("RANK", 18, AMBER)
	rank_heading.custom_minimum_size.x = 65
	header.add_child(rank_heading)
	var pilot_heading := _label("PILOT", 18, AMBER)
	pilot_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(pilot_heading)
	var score_heading := _label("TIME SCORE", 18, AMBER)
	score_heading.custom_minimum_size.x = 180
	score_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(score_heading)
	if scores != null and scores.tables.has(index):
		var entries: Array = scores.tables[index]
		if entries.is_empty():
			_attract_message(column, "NO SCORES YET / BE THE FIRST PILOT ON THE BOARD")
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
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	var color := AMBER if int(entry.position) == 1 else TEXT
	var rank := _label("%02d" % int(entry.position), 26, color)
	rank.custom_minimum_size.x = 65
	rank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(rank)
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(42, 42)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(badge)
	var fallback := _label(str(entry.username).substr(0, 2).to_upper(), 20, MUTED)
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(fallback)
	var avatar := TextureRect.new()
	avatar.name = "ScoreAvatar%02d" % int(entry.position)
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
	var name_label := _label(username, 26, color)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	var score := _label("%06d" % int(entry.score), 30, color)
	score.custom_minimum_size.x = 180
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(score)

func _update_score_avatar(username: String) -> void:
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
