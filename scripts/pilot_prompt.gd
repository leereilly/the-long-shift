class_name CampaignPilotPrompt
extends Control

signal finished()
signal cancelled()

const FAN_MESSAGE := "Big fan, Elon. Hope you like. Don't sue plz."
const SECURITY_NOTICE := "Your GitHub username shows your avatar during gameplay, on high scores, and in the landing finale. Don't worry - you don't need to log in or share your password."
const GITHUB_MARK := preload("res://assets/logos/github-mark.svg")

var pilot: GitHubPilot
var palette := FlightPalette.new()
var reduced_motion := false
var return_only := false
var inline_entry := false
var notice_parent: Control
var username: LineEdit
var status: Label
var fan: Label
var security_notice: ColorRect
var stage := "identify"
var _fan_tween: Tween
var _web_username_callback: JavaScriptObject

func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = palette.color("#191109")
	style.border_color = palette.color("#c6945d")
	style.set_border_width_all(1)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 8 if inline_entry else 18)
	if inline_entry:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(form)
		form.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		form.minimum_size_changed.connect(func() -> void:
			custom_minimum_size.y = form.get_combined_minimum_size().y)
		var heading := _label("Enter your GitHub username to reply:", 20)
		heading.name = "ReplyHeading"
		form.add_child(heading)
	else:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(center)
		var panel := PanelContainer.new()
		panel.custom_minimum_size.x = 900
		panel.add_theme_stylebox_override("panel", style)
		center.add_child(panel)
		panel.add_child(form)
	var row := HBoxContainer.new()
	row.name = "UsernameRow"
	row.add_theme_constant_override("separation", 10)
	form.add_child(row)
	var mark := TextureRect.new()
	mark.name = "GitHubMark"
	mark.texture = GITHUB_MARK
	mark.material = palette.artwork_material()
	mark.custom_minimum_size = Vector2(44, 44)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.accessibility_name = "GitHub"
	row.add_child(mark)
	username = LineEdit.new()
	username.placeholder_text = "GitHub username / Enter to save" if return_only else "GitHub username / Enter to play"
	username.accessibility_name = "GitHub username"
	username.text = _clean_username(pilot.login)
	username.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	username.custom_minimum_size.y = 44 if inline_entry else 58
	username.add_theme_font_size_override("font_size", 22 if inline_entry else 26)
	username.text_submitted.connect(func(_value: String) -> void: _play())
	username.text_changed.connect(_edited)
	row.add_child(username)
	var font_size := 22 if inline_entry else 26
	var prefix_width := ceilf(username.get_theme_font("font").get_string_size("@", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var left_margin := username.get_theme_stylebox("normal").get_content_margin(SIDE_LEFT)
	for state: String in ["normal", "focus", "read_only"]:
		var box := username.get_theme_stylebox(state).duplicate() as StyleBox
		box.content_margin_left = left_margin + prefix_width + 6
		username.add_theme_stylebox_override(state, box)
	var prefix := _label("@", font_size)
	prefix.name = "UsernamePrefix"
	prefix.add_theme_color_override("font_color", palette.primary)
	prefix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	username.add_child(prefix)
	prefix.anchor_bottom = 1.0
	prefix.offset_left = left_margin
	prefix.offset_right = left_margin + prefix_width
	fan = _label(FAN_MESSAGE, 25)
	fan.add_theme_color_override("font_color", palette.primary)
	fan.hide()
	form.add_child(fan)
	status = _label("", 18)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.hide()
	form.add_child(status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	form.add_child(actions)
	var enter := _button(actions, "ENTER", _play)
	enter.name = "EnterButton"
	enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enter.custom_minimum_size.y = 44
	var fill_strengths := {"normal": 0.12, "hover": 0.18, "pressed": 0.24}
	for state_name: String in fill_strengths:
		var box := StyleBoxFlat.new()
		box.bg_color = palette.background.lerp(palette.primary, fill_strengths[state_name])
		box.border_color = palette.primary
		box.set_border_width_all(1)
		enter.add_theme_stylebox_override(state_name, box)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = palette.primary
	focus.set_border_width_all(1)
	focus.set_expand_margin_all(3.0)
	enter.add_theme_stylebox_override("focus", focus)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		enter.add_theme_color_override(color_name, palette.color("#ffe1a3"))
	var guest := _button(actions, "PLAY AS GUEST INSTEAD", _guest)
	guest.name = "GuestButton"
	guest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guest.custom_minimum_size.y = 44
	username.focus_next = enter.get_path()
	enter.focus_previous = username.get_path()
	enter.focus_next = guest.get_path()
	guest.focus_previous = enter.get_path()
	guest.focus_next = username.get_path()
	username.focus_previous = guest.get_path()
	_update_fan(username.text)
	username.grab_focus()
	username.select_all()
	if inline_entry:
		custom_minimum_size.y = form.get_combined_minimum_size().y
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
	var owner := notice_parent if notice_parent != null else self
	owner.add_child(security_notice)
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
	security_notice.get_parent().remove_child(security_notice)
	security_notice.queue_free()
	security_notice = null
	username.grab_focus()
	username.select_all()
	_sync_web_username()

func _exit_tree() -> void:
	if is_instance_valid(security_notice) and security_notice.get_parent() != self:
		security_notice.queue_free()
		security_notice = null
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
			username.editable and stage != "complete" and not is_instance_valid(security_notice), return_only)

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
	var cleaned := _clean_username(value)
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
	return cleaned.left(39)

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
	if username.text.strip_edges().trim_prefix("@").is_empty():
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
	if not return_only:
		pilot.guest("Starman")
	stage = "complete"
	cancelled.emit()
