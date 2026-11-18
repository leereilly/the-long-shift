class_name CampaignPilotPrompt
extends Control

signal finished()
signal cancelled()

const FAN_MESSAGE := "Big fan, Elon. Hope you like. Don't sue plz."
const SECURITY_NOTICE := "Security notice: Enter your GitHub username to show your avatar on the high score table. No need to actually log in."

var pilot: GitHubPilot
var palette := FlightPalette.new()
var reduced_motion := false
var username: LineEdit
var status: Label
var fan: Label
var security_notice: ColorRect
var stage := "identify"
var _fan_tween: Tween
var _web_username_callback: JavaScriptObject

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	var handle_row := HBoxContainer.new()
	handle_row.add_theme_constant_override("separation", 10)
	form.add_child(handle_row)
	var prefix := _label("@", 26)
	prefix.name = "UsernamePrefix"
	prefix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	handle_row.add_child(prefix)
	username = LineEdit.new()
	username.placeholder_text = "username / Enter to play"
	username.accessibility_name = "GitHub username"
	username.text = _clean_username(pilot.login).left(39)
	username.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	username.custom_minimum_size.y = 58
	username.add_theme_font_size_override("font_size", 26)
	username.text_submitted.connect(func(_value: String) -> void: _play())
	username.text_changed.connect(_edited)
	handle_row.add_child(username)
	fan = _label(FAN_MESSAGE, 25)
	fan.add_theme_color_override("font_color", palette.primary)
	fan.hide()
	form.add_child(fan)
	status = _label("", 18)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.hide()
	form.add_child(status)
	_button(form, "PLAY AS GUEST", _guest)
	_update_fan(username.text)
	username.grab_focus()
	username.select_all()
	_show_security_notice(style)
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("window.shiftHappensTouch === true")):
		username.virtual_keyboard_enabled = false
		_web_username_callback = JavaScriptBridge.create_callback(_web_username_changed)
		JavaScriptBridge.get_interface("window").shiftHappensUsernameChanged = _web_username_callback
		username.gui_input.connect(_username_input)
		_sync_web_username()

func _show_security_notice(style: StyleBoxFlat) -> void:
	security_notice = ColorRect.new()
	security_notice.name = "SecurityNotice"
	security_notice.color = Color(palette.background, 0.85)
	security_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(security_notice)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	security_notice.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 760
	panel.add_theme_stylebox_override("panel", style.duplicate())
	center.add_child(panel)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 24)
	panel.add_child(form)
	var message := _label(SECURITY_NOTICE, 22)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(message)
	var dismiss := _button(form, "OK", _dismiss_security_notice)
	dismiss.focus_next = dismiss.get_path()
	dismiss.focus_previous = dismiss.get_path()
	dismiss.focus_neighbor_left = dismiss.get_path()
	dismiss.focus_neighbor_right = dismiss.get_path()
	dismiss.focus_neighbor_top = dismiss.get_path()
	dismiss.focus_neighbor_bottom = dismiss.get_path()
	dismiss.grab_focus()

func _dismiss_security_notice() -> void:
	if not is_instance_valid(security_notice):
		return
	remove_child(security_notice)
	security_notice.queue_free()
	security_notice = null
	username.grab_focus()
	username.select_all()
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
	if arguments.is_empty() or not username.editable or stage == "complete" or is_instance_valid(security_notice):
		return
	username.text = str(arguments[0])
	username.caret_column = username.text.length()
	_edited(username.text)
	if arguments.size() > 1 and arguments[1] == true:
		_play()

func _sync_web_username() -> void:
	if _web_username_callback == null:
		return
	var window := JavaScriptBridge.get_interface("window")
	if window.shiftHappensSetUsername != null:
		window.shiftHappensSetUsername(username.text,
			username.editable and stage != "complete" and not is_instance_valid(security_notice))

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
	if stage == "error":
		stage = "identify"
		status.text = ""
		status.hide()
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

func _guest() -> void:
	if stage == "complete":
		return
	pilot.guest("Starman")
	stage = "complete"
	finished.emit()

func _play() -> void:
	if stage == "complete" or is_instance_valid(security_notice):
		return
	if username.text.is_empty():
		_guest()
	else:
		_use_name()

func _use_name() -> void:
	if stage == "complete":
		return
	var value := username.text.strip_edges().trim_prefix("@")
	if not CampaignScoreProtocol.valid_username(value):
		stage = "error"
		status.text = "Choose a name with 3-24 letters or numbers, with optional hyphens."
		status.show()
		return
	pilot.guest()
	pilot.login = value
	pilot.display_name = value
	stage = "complete"
	finished.emit()

func _cancel() -> void:
	if is_instance_valid(security_notice):
		_dismiss_security_notice()
		return
	if stage == "complete":
		return
	pilot.guest("Starman")
	stage = "complete"
	cancelled.emit()
