class_name GitHubPilot
extends Node

signal resolved(outcome: String, message: String)
signal avatar_updated()

var login := ""
var display_name := "Guest"
var avatar: ImageTexture
var avatar_status := ""
var eligible: bool:
	get:
		return not login.is_empty()

var _profile: HTTPRequest
var _avatar: HTTPRequest
var _pending := ""

func _ready() -> void:
	_profile = HTTPRequest.new()
	_profile.timeout = 10.0
	_profile.body_size_limit = 65536
	add_child(_profile)
	_profile.request_completed.connect(_profile_completed)
	_avatar = HTTPRequest.new()
	_avatar.timeout = 10.0
	_avatar.body_size_limit = 2097152
	add_child(_avatar)
	_avatar.request_completed.connect(_avatar_completed)

static func valid_username(value: String) -> bool:
	if value.is_empty() or value.length() > 39 or value.begins_with("-") or value.ends_with("-") or value.contains("--"):
		return false
	for character: String in value:
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-":
			return false
	return true

func guest(name_value := "Guest") -> void:
	_profile.cancel_request()
	_avatar.cancel_request()
	_pending = ""
	login = ""
	display_name = name_value
	avatar = null
	avatar_status = ""

func lookup(value: String) -> void:
	guest()
	_pending = value.strip_edges().trim_prefix("@")
	if not valid_username(_pending):
		_pending = ""
		resolved.emit("invalid", "")
		return
	var error := _request_profile(_pending)
	if error != OK:
		_pending = ""
		resolved.emit("error", "Couldn't contact GitHub. Retry or play as a guest.")

func _request_profile(username: String) -> Error:
	return _profile.request("https://api.github.com/users/" + username,
		PackedStringArray(["Accept: application/vnd.github+json"]))

func _request_avatar(user_id: int) -> Error:
	# The avatar CDN permits browser CORS; github.com/username.png does not.
	return _avatar.request("https://avatars.githubusercontent.com/u/%d?s=96" % user_id)

func _profile_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _pending.is_empty():
		return
	_pending = ""
	if result != HTTPRequest.RESULT_SUCCESS:
		resolved.emit("error", "GitHub lookup timed out or lost its connection. Retry or play as a guest.")
		return
	if code == 404:
		resolved.emit("invalid", "")
		return
	if code == 403 or code == 429:
		resolved.emit("error", "GitHub's public lookup limit was reached. Try later or play as a guest.")
		return
	if code != 200:
		resolved.emit("error", "GitHub returned HTTP %d. Retry or play as a guest." % code)
		return
	var parser := JSON.new()
	if parser.parse(body.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		resolved.emit("error", "GitHub returned an unreadable profile. Retry or play as a guest.")
		return
	var profile: Dictionary = parser.data
	var username: Variant = profile.get("login")
	var user_id: Variant = profile.get("id")
	if not username is String or not valid_username(username) or not (user_id is int or user_id is float):
		resolved.emit("error", "GitHub returned an incomplete profile. Retry or play as a guest.")
		return
	if not is_finite(float(user_id)) or float(user_id) <= 0.0 or float(user_id) != floor(float(user_id)):
		resolved.emit("error", "GitHub returned an invalid profile ID. Retry or play as a guest.")
		return
	login = username
	display_name = "@" + login
	avatar_status = "Loading GitHub avatar..."
	if _request_avatar(int(user_id)) != OK:
		avatar_status = "Avatar unavailable. Your account is still confirmed."
	resolved.emit("valid", "")

func _avatar_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if login.is_empty():
		return
	var image := Image.new()
	var error := ERR_FILE_UNRECOGNIZED
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		if body.size() >= 8 and body[0] == 137 and body[1] == 80 and body[2] == 78 and body[3] == 71:
			error = image.load_png_from_buffer(body)
		elif body.size() >= 2 and body[0] == 255 and body[1] == 216:
			error = image.load_jpg_from_buffer(body)
		elif body.size() >= 12 and body.slice(0, 4).get_string_from_ascii() == "RIFF" and body.slice(8, 12).get_string_from_ascii() == "WEBP":
			error = image.load_webp_from_buffer(body)
	if error != OK or image.is_empty() or image.get_width() > 1024 or image.get_height() > 1024:
		avatar_status = "Avatar unavailable. Your account is still confirmed."
		avatar_updated.emit()
		return
	avatar = amber_avatar(image)
	avatar_status = ""
	avatar_updated.emit()

static func amber_avatar(image: Image) -> ImageTexture:
	var tinted := image.duplicate() as Image
	tinted.resize(96, 96, Image.INTERPOLATE_LANCZOS)
	tinted.convert(Image.FORMAT_RGBA8)
	var shadow := Color("#24180d")
	var highlight := Color("#ffc15a")
	for y in range(96):
		for x in range(96):
			var source := tinted.get_pixel(x, y)
			var luminance := source.r * 0.2126 + source.g * 0.7152 + source.b * 0.0722
			var dither := (0.035 if (x + y) % 2 == 0 else -0.035)
			var color := shadow.lerp(highlight, clampf(roundf((luminance + dither) * 7.0) / 7.0, 0.0, 1.0))
			var edge := 48.0 - Vector2(x + 0.5 - 48.0, y + 0.5 - 48.0).length()
			color.a = source.a * clampf(edge, 0.0, 1.0)
			tinted.set_pixel(x, y, color)
	return ImageTexture.create_from_image(tinted)
