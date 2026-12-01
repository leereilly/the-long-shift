class_name BoostBindings
extends RefCounted

const DEFAULTS := {"boost_left": "ShiftLeft", "boost_right": "ShiftRight"}
const KEYS := ["boost_left", "boost_right"]

static func valid(code: Variant) -> bool:
	if not code is String:
		return false
	if code in ["ShiftLeft", "ShiftRight"]:
		return true
	if code.begins_with("Key") and code.length() == 4:
		return code[3] in "ABCDEFGIJKLMNOPQRTUVWXYZ"
	return code.begins_with("Digit") and code.length() == 6 and code[5] in "0123456789"

static func codes(settings: Dictionary) -> Array:
	return [settings.get("boost_left", "ShiftLeft"), settings.get("boost_right", "ShiftRight")]

static func key_label(code: String) -> String:
	if code == "ShiftLeft":
		return "LEFT SHIFT"
	if code == "ShiftRight":
		return "RIGHT SHIFT"
	return code.trim_prefix("Key").trim_prefix("Digit")

static func event_code(event: InputEventKey) -> String:
	var key := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_SHIFT:
		return "ShiftLeft" if event.location == KEY_LOCATION_LEFT else "ShiftRight" if event.location == KEY_LOCATION_RIGHT else ""
	if key >= KEY_A and key <= KEY_Z:
		return "Key" + String.chr(key)
	if key >= KEY_0 and key <= KEY_9:
		return "Digit" + String.chr(key)
	return ""

static func describe(text: String, settings: Dictionary) -> String:
	var keys := codes(settings)
	if keys == codes(DEFAULTS):
		return text
	var left := key_label(keys[0])
	var right := key_label(keys[1])
	return text.replace("LEFT / RIGHT SHIFT", left + " / " + right).replace("LEFT SHIFT", left).replace(
		"RIGHT SHIFT", right).replace("L SHIFT", left).replace("R SHIFT", right).replace(
		"BOTH SHIFTS", "BOTH BOOST KEYS").replace("EITHER SHIFT", "EITHER BOOST KEY")
