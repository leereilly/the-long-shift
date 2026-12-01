extends RefCounted

var catalog: Dictionary = {}
var repeated_obstacle := false
var _hits: Dictionary = {}
var _told: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _init(path := "res://data/crash_messages.yaml") -> void:
	_rng.randomize()
	if FileAccess.file_exists(path):
		catalog = parse_yaml(FileAccess.get_file_as_string(path))
	else:
		push_warning("Crash message catalog unavailable: " + path)

static func parse_yaml(text: String) -> Dictionary:
	var result: Dictionary = {}
	var key := ""
	for raw: String in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if not raw.begins_with(" ") and line.ends_with(":"):
			key = line.trim_suffix(":")
			if key.is_empty() or result.has(key):
				push_warning("Invalid or duplicate crash message condition: " + line)
				return {}
			result[key] = []
		elif raw.begins_with(" ") and line.begins_with("- ") and not key.is_empty():
			var scalar := line.trim_prefix("- ").strip_edges()
			var message: String
			if scalar.begins_with("\""):
				var json := JSON.new()
				if json.parse(scalar) != OK or not json.data is String:
					push_warning("Invalid quoted crash message: " + line)
					return {}
				message = json.data
			elif scalar.begins_with("'") and scalar.ends_with("'") and scalar.length() >= 2:
				var inner := scalar.substr(1, scalar.length() - 2)
				if inner.replace("''", "").contains("'"):
					push_warning("Escape YAML apostrophes by doubling them: " + line)
					return {}
				message = inner.replace("''", "'")
			else:
				push_warning("Crash messages must be quoted: " + line)
				return {}
			if not message.strip_edges().is_empty():
				result[key].append(message)
		else:
			push_warning("Unsupported crash message YAML: " + line)
			return {}
	return result

func clear_history() -> void:
	repeated_obstacle = false
	_hits.clear()
	_told.clear()

func select(event: Dictionary, near_dock := false, course := "") -> String:
	var reason: String = event.reason
	var speed := float(event.impact_speed)
	var kind: String = event.get("obstacle_kind", "")
	var identity: String = event.get("obstacle_id", "")
	repeated_obstacle = false
	if reason == "HULL BREACH" and not identity.is_empty():
		var key := course + "/" + identity
		_hits[key] = int(_hits.get(key, 0)) + 1
		repeated_obstacle = int(_hits[key]) > 1
	var condition := "generic"
	if repeated_obstacle:
		condition = "repeat_obstacle"
	elif near_dock and speed > FlightWorld.LANDING_SPEED and reason in ["HULL BREACH", "CARGO LOST"]:
		condition = "fast_dock"
	elif reason == "CARGO LOST":
		condition = "cargo_lost"
	elif reason == "OUT OF FUEL":
		condition = "out_of_fuel"
	elif reason == "HULL BREACH":
		if kind in ["debris", "patrol"]:
			condition = kind
		elif event.get("narrow_edge", false):
			condition = "narrow_edge"
		elif speed <= FlightWorld.LANDING_SPEED and not kind.is_empty():
			condition = "low_speed"
		elif event.get("sideways", false):
			condition = "sideways"
		elif kind == "wall" and speed >= 220.0:
			condition = "high_speed_wall"
	var choices: Array = catalog.get(condition, [])
	if choices.is_empty():
		choices = catalog.get("generic", [])
	if choices.is_empty():
		return FlightWorld.failure_advice(reason, speed, near_dock)
	var obstacle := kind if not kind.is_empty() else "obstacle"
	if kind == "patrol":
		obstacle = "drone"
	elif kind == "debris":
		obstacle = "wreckage"
	# The first quip for a condition on each launch is its headline entry; later
	# ones rotate through the alternatives without repeating the previous line.
	var pick := 0
	if _told.has(condition) and choices.size() > 1:
		pick = _rng.randi_range(0, choices.size() - 2)
		if pick >= int(_told[condition]):
			pick += 1
	_told[condition] = pick
	return str(choices[pick]).replace("{obstacle}", obstacle)
