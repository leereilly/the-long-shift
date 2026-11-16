class_name CampaignPilotPrompt
extends Control

signal finished()
signal cancelled()

const FAN_MESSAGE := "Big fan, Elon. Hope you like. Don't sue plz."

var pilot: GitHubPilot
var palette := FlightPalette.new()
var reduced_motion := false
var username: LineEdit
var status: Label
var avatar: TextureRect
var fan: Label
var continue_button: Button
var lookup_button: Button
var stage := "identify"
var _fan_tween: Tween
var _web_username_callback: JavaScriptObject

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pilot.resolved.connect(_resolved)
	pilot.avatar_updated.connect(_update_avatar)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 900
	var style := StyleBoxFlat.new()
	style.bg_color = palette.color("#191109")
	style.border_color = palette.color("#c6945d")
	style.set_border_width_all(1)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 18)
	panel.add_child(form)
	form.add_child(_label("TESLOP / PILOT IDENTITY RECOVERY", 16))
	var heading := _label("Starman is awake. Who's at the wheel?", 32)
	heading.name = "PilotHeading"
	form.add_child(heading)
	form.add_child(_label("Restore your pilot identity with a GitHub handle, or stay Starman.", 20))
	var handle_row := HBoxContainer.new()
	handle_row.add_theme_constant_override("separation", 10)
	form.add_child(handle_row)
	var prefix := _label("@", 26)
	prefix.name = "UsernamePrefix"
	prefix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	handle_row.add_child(prefix)
	username = LineEdit.new()
	username.placeholder_text = "github-username"
	username.accessibility_name = "GitHub username"
	username.text = _clean_username(pilot.login).left(39)
	username.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	username.custom_minimum_size.y = 58
	username.add_theme_font_size_override("font_size", 26)
	username.text_submitted.connect(func(_value: String) -> void: submit())
	username.text_changed.connect(_edited)
	handle_row.add_child(username)
	fan = _label(FAN_MESSAGE, 25)
	fan.add_theme_color_override("font_color", palette.primary)
	fan.hide()
	form.add_child(fan)
	var profile := HBoxContainer.new()
	profile.add_theme_constant_override("separation", 18)
	form.add_child(profile)
	avatar = TextureRect.new()
	avatar.material = palette.artwork_material()
	avatar.custom_minimum_size = Vector2(80, 80)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	profile.add_child(avatar)
	status = _label("Optional public-profile lookup. No sign-in, password, or token.", 18)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile.add_child(status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	form.add_child(buttons)
	lookup_button = _button(buttons, "LOOK UP AVATAR", submit)
	continue_button = _button(buttons, "START CAMPAIGN", _finish)
	continue_button.disabled = true
	_button(buttons, "STAY STARMAN / GUEST", _guest)
	_button(buttons, "BACK", _cancel)
	_button(form, "USE NAME WITHOUT GITHUB LOOKUP", _use_name)
	form.add_child(_label(CampaignScoreProtocol.NOTICE, 16))
	form.add_child(_label("GitHub handles: letters, digits and hyphens, up to 39 characters.\nOnline scores require 3-24 characters. Guest stays offline.", 14))
	form.add_child(_label("ENTER confirms / TAB moves focus / Online names and scores are public.", 14))
	_update_fan(username.text)
	username.grab_focus()
	username.select_all()
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("window.shiftHappensTouch === true")):
		username.virtual_keyboard_enabled = false
		_web_username_callback = JavaScriptBridge.create_callback(_web_username_changed)
		JavaScriptBridge.get_interface("window").shiftHappensUsernameChanged = _web_username_callback
		username.gui_input.connect(_username_input)
		_sync_web_username()

func _exit_tree() -> void:
	if _web_username_callback != null:
		var window := JavaScriptBridge.get_interface("window")
		window.shiftHappensUsernameChanged = null
		if window.shiftHappensSetUsername != null:
			window.shiftHappensSetUsername("", false)

func _username_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
		or event is InputEventScreenTouch and event.pressed):
		var window := JavaScriptBridge.get_interface("window")
		if window.shiftHappensEditUsername != null:
			window.shiftHappensEditUsername()

func _web_username_changed(arguments: Array) -> void:
	if arguments.is_empty() or not username.editable or stage == "complete":
		return
	username.text = str(arguments[0])
	username.caret_column = username.text.length()
	_edited(username.text)

func _sync_web_username() -> void:
	if _web_username_callback == null:
		return
	var window := JavaScriptBridge.get_interface("window")
	if window.shiftHappensSetUsername != null:
		window.shiftHappensSetUsername(username.text, username.editable and stage != "complete")

func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(parent: Node, value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _edited(value: String) -> void:
	var caret := _clean_username(value.left(username.caret_column)).length()
	var cleaned := _clean_username(value).left(39)
	if username.text != cleaned:
		username.text = cleaned
		username.caret_column = mini(caret, cleaned.length())
	if stage == "verified":
		stage = "identify"
		continue_button.disabled = true
		avatar.texture = null
		status.text = "Look up this handle to use its avatar."
	_update_fan(cleaned)
	_sync_web_username()

static func _clean_username(value: String) -> String:
	var cleaned := ""
	for character: String in value:
		if character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-":
			cleaned += character
	return cleaned

func _update_fan(value: String) -> void:
	var is_elon := value.strip_edges().trim_prefix("@").to_lower() == "elonmusk"
	if is_elon and not fan.visible:
		fan.show()
		if not reduced_motion:
			fan.modulate.a = 0.3
			_fan_tween = create_tween()
			_fan_tween.tween_property(fan, "modulate:a", 1.0, 0.2)
			_fan_tween.tween_property(fan, "modulate:a", 0.4, 0.2)
			_fan_tween.tween_property(fan, "modulate:a", 1.0, 0.2)
	elif not is_elon:
		if _fan_tween != null:
			_fan_tween.kill()
		fan.hide()
		fan.modulate.a = 1.0

func submit() -> void:
	if stage not in ["identify", "error"]:
		return
	_edited(username.text)
	if username.text.is_empty():
		_guest()
		return
	_update_fan(username.text)
	stage = "checking"
	username.editable = false
	_sync_web_username()
	lookup_button.disabled = true
	status.text = "Looking up GitHub profile and avatar..."
	pilot.lookup(username.text)

func _resolved(outcome: String, message: String) -> void:
	if stage != "checking":
		return
	username.editable = true
	_sync_web_username()
	lookup_button.disabled = false
	if outcome == "valid":
		stage = "verified"
		continue_button.disabled = false
		_update_avatar()
		continue_button.grab_focus()
	else:
		stage = "error"
		status.text = "GitHub username not found. Try another or play as a guest." if outcome == "invalid" else message
		username.grab_focus()

func _update_avatar() -> void:
	if stage == "verified":
		avatar.texture = pilot.avatar
		status.text = "@" + pilot.login + "\n" + ("Avatar ready." if pilot.avatar != null else pilot.avatar_status)

func _guest() -> void:
	if stage == "complete":
		return
	pilot.guest("Starman")
	stage = "complete"
	finished.emit()

func _finish() -> void:
	if stage != "verified":
		return
	stage = "complete"
	finished.emit()

func _use_name() -> void:
	var value := username.text.strip_edges().trim_prefix("@")
	if not CampaignScoreProtocol.valid_username(value):
		status.text = "Online names need 3-24 ASCII letters/digits/_/-, starting with a letter/digit. Reserved names are unavailable."
		return
	pilot.guest()
	pilot.login = value
	pilot.display_name = value
	stage = "verified"
	_finish()

func _cancel() -> void:
	if stage == "complete":
		return
	pilot.guest("Starman")
	stage = "complete"
	cancelled.emit()
