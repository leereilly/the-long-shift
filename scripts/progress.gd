class_name FlightProgress
extends RefCounted

const SAVE_PATH := "user://shift-happens-v1.json"
const DEFAULT_SETTINGS := {"sfx": 0.7, "music": 0.3, "mute": false, "reduced_motion": false,
	"shake": 0.5, "contrast": false, "practice": false, "ghost": true,
	"burn_in": 0.25, "scanlines": 0.5, "motion_blur": 0.25, "curvature": 0.5,
	"color_scheme": "solarflare"}

var data: Dictionary = {"version": 1, "unlocked": 1, "all_levels_unlocked": false, "records": {}, "deaths": 0, "campaign_intro_seen": false,
	"distance": 0.0, "endless_best": 0, "settings": default_settings()}
var error_message := ""
var save_path := SAVE_PATH

static func default_settings() -> Dictionary:
	var settings := DEFAULT_SETTINGS.duplicate()
	settings.merge(CRTProfile.defaults(), true)
	settings.merge(ArcadeAudioProfile.defaults(), true)
	return settings

func load_save() -> void:
	var source_path := save_path
	if save_path == SAVE_PATH and not OS.has_feature("web") and not FileAccess.file_exists(save_path):
		source_path = ProjectSettings.globalize_path("user://").trim_suffix("/").get_base_dir() \
			.path_join("SHIFT HAPPENS").path_join(SAVE_PATH.get_file())
	_load_save_file(source_path)

func _load_save_file(source_path: String) -> void:
	if not FileAccess.file_exists(source_path):
		return
	var file := FileAccess.open(source_path, FileAccess.READ)
	if file == null:
		_fail("Could not open saved progress: %s" % error_string(FileAccess.get_open_error()))
		return
	var parser := JSON.new()
	var result := parser.parse(file.get_as_text())
	if result != OK or not parser.data is Dictionary:
		_fail("Saved progress could not be read. Your existing save has not been overwritten.")
		return
	var loaded: Dictionary = parser.data
	if not _valid_save(loaded):
		_fail("Saved progress has an unsupported format. Your existing save has not been overwritten.")
		return
	data = loaded
	# Undo only the previous HDR upgrade's default bloom, not custom calibration.
	if not data.settings.has("hdr_thrusters") and (
		is_equal_approx(float(data.settings.get("glow_intensity", 0.0)), 0.4)
		and is_equal_approx(float(data.settings.get("glow_radius", 0.0)), 3.0)
		and is_equal_approx(float(data.settings.get("bloom_softness", 0.0)), 0.35)):
		data.settings.glow_intensity = 0.3
		data.settings.glow_radius = 2.0
		data.settings.bloom_softness = 0.25
	if not data.has("campaign_intro_seen"):
		data.campaign_intro_seen = not data.records.is_empty() or int(data.unlocked) > 1
	var defaults := default_settings()
	# Pre-theme saves retain their original amber cabinet.
	if not data.settings.has("color_scheme"):
		data.settings.color_scheme = "defaultamber"
	for key: String in defaults:
		if not data.settings.has(key):
			data.settings[key] = defaults[key]
	var removed_legacy_ghost := false
	var migrated_scores := false
	for record: Dictionary in data.records.values():
		removed_legacy_ghost = record.erase("ghost") or removed_legacy_ghost
		migrated_scores = _migrate_score(record) or migrated_scores
	var archived := false
	for key: String in data.records.keys():
		var record: Dictionary = data.records[key]
		if record.get("layout_revision", "") != Campaign.LAYOUT_REVISION:
			_archive_record(key, record)
			data.records.erase(key)
			archived = true
	if source_path != save_path or removed_legacy_ghost or migrated_scores or archived:
		save()

func _archive_record(key: String, record: Dictionary) -> void:
	if not data.has("record_archive"):
		data.record_archive = {}
	var revision := str(record.get("layout_revision", "original"))
	data.record_archive[revision + "/" + key] = record.duplicate(true)

func record_for(index: int, seed_value := -1) -> Dictionary:
	var key := "%d@%d" % [index, seed_value] if seed_value >= 0 else str(index)
	var record: Dictionary = data.records.get(key, {})
	return record if record.get("layout_revision", "") == Campaign.LAYOUT_REVISION else {}

func _migrate_score(record: Dictionary) -> bool:
	if record.get("score_ruleset") == FlightWorld.CAMPAIGN_RULESET:
		return false
	record["legacy_score"] = record.score
	record.score = 0
	record["score_ruleset"] = FlightWorld.CAMPAIGN_RULESET
	return true

func _valid_save(value: Dictionary) -> bool:
	if value.get("version") != 1 or not value.get("records") is Dictionary or not value.get("settings") is Dictionary:
		return false
	for key: String in ["unlocked", "deaths", "distance", "endless_best"]:
		if not (value.get(key) is float or value.get(key) is int):
			return false
	if int(value.unlocked) < 1 or int(value.unlocked) > Campaign.LEVEL_COUNT:
		return false
	if value.has("campaign_intro_seen") and not value.campaign_intro_seen is bool:
		return false
	if value.has("all_levels_unlocked") and not value.all_levels_unlocked is bool:
		return false
	if value.has("endless_forward_best") and not _nonnegative_number(value.endless_forward_best):
		return false
	if value.has("record_archive") and not value.record_archive is Dictionary:
		return false
	for key: String in value.settings:
		if key == "color_scheme":
			if not FlightPalette.valid(value.settings[key]):
				return false
		elif ArcadeAudioProfile.PARAMETERS.has(key) or key.begins_with("sound_"):
			if not ArcadeAudioProfile.valid(key, value.settings[key]):
				return false
		elif CRTProfile.PARAMETERS.has(key):
			if not CRTProfile.valid(key, value.settings[key]):
				return false
		elif DEFAULT_SETTINGS.has(key):
			var setting: Variant = value.settings[key]
			if DEFAULT_SETTINGS[key] is bool:
				if not setting is bool:
					return false
			elif not (setting is float or setting is int) or not is_finite(float(setting)) or float(setting) < 0.0 or float(setting) > 1.0:
				return false
	for key: String in value.records:
		if not value.records[key] is Dictionary:
			return false
		var record: Dictionary = value.records[key]
		if record.has("layout_revision") and not record.layout_revision is String:
			return false
		if record.has("mastery"):
			if not record.mastery is Dictionary:
				return false
			for earned: Variant in record.mastery.values():
				if not earned is bool:
					return false
		for field: String in ["time", "score", "thrusts", "stars"]:
			if not (record.get(field) is float or record.get(field) is int):
				return false
		if not record.get("medal") in ["NO MEDAL", "BRONZE", "SILVER", "GOLD"] or not record.get("efficient") is bool:
			return false
		if record.has("all_stars_time") and not _nonnegative_number(record.all_stars_time):
			return false
		for field: String in ["ghost", "all_stars_ghost"]:
			if not record.get(field, []) is Array:
				return false
			for frame: Variant in record.get(field, []):
				if not frame is Array or frame.size() != 4:
					return false
				for number: Variant in frame:
					if not (number is int or number is float) or not is_finite(float(number)):
						return false
	return true

func _nonnegative_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0

func save() -> bool:
	if not error_message.is_empty():
		return false
	var temporary := save_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		_fail("Progress could not be saved: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	if file.get_error() != OK:
		_fail("Progress could not be written: %s" % error_string(file.get_error()))
		file.close()
		return false
	file.close()
	var result := DirAccess.rename_absolute(temporary, save_path)
	if result != OK:
		_fail("Progress could not be saved: %s" % error_string(result))
		return false
	return true

func finish(index: int, world: FlightWorld) -> Dictionary:
	if world.practice or world.endless or world.state != FlightWorld.State.COMPLETE:
		return {"new_best": false, "previous_time": 0.0}
	var procedural: bool = world.level.get("procedural", false)
	var key := "%d@%d" % [index, world.course_seed] if procedural else str(index)
	var previous: Dictionary = data.records.get(key, {})
	if not previous.is_empty() and previous.get("layout_revision", "") != Campaign.LAYOUT_REVISION:
		_archive_record(key, previous)
		data.records.erase(key)
		previous = {}
	if not previous.is_empty():
		_migrate_score(previous)
	var mastery: Dictionary = previous.get("mastery", {}).duplicate()
	var earned := world.goals()
	for goal: String in earned:
		mastery[goal] = mastery.get(goal, false) or earned[goal]
	var previous_time := float(previous.get("time", 0.0))
	var new_best := previous.is_empty() or world.elapsed < previous_time
	var all_stars_time := float(previous.get("all_stars_time", 0.0))
	var new_all_stars_best := bool(earned.stars) and (
		not previous.has("all_stars_time") or world.elapsed < all_stars_time)
	var ranks := {"NO MEDAL": -1, "BRONZE": 0, "SILVER": 1, "GOLD": 2}
	var medal := world.medal()
	if not previous.is_empty() and ranks[previous.medal] > ranks[medal]:
		medal = previous.medal
	data.records[key] = {
		"time": world.elapsed if new_best else previous_time,
		"score": maxi(FlightWorld.campaign_score(world.ticks) if world.collected_count() == world.level.stars.size() and world.fixed_tick_run else 0,
			int(previous.get("score", 0))),
		"score_ruleset": FlightWorld.CAMPAIGN_RULESET,
		"layout_revision": Campaign.LAYOUT_REVISION,
		"seed": world.course_seed if procedural else null,
		"thrusts": mini(world.thrust_activations, int(previous.get("thrusts", 2147483647))),
		"stars": maxi(world.collected_count(), int(previous.get("stars", 0))),
		"medal": medal,
		"efficient": world.efficient_medal() or previous.get("efficient", false),
		"mastery": mastery
	}
	if previous.has("legacy_score"):
		data.records[key]["legacy_score"] = previous.legacy_score
	if new_all_stars_best or previous.has("all_stars_time"):
		data.records[key]["all_stars_time"] = world.elapsed if new_all_stars_best else all_stars_time
		data.records[key]["all_stars_ghost"] = [] if procedural else world.trajectory.duplicate(true) if new_all_stars_best else previous.get("all_stars_ghost", [])
	if procedural:
		data.records[str(index)] = data.records[key].duplicate(true)
		var seeds: Array = data.records.keys().filter(func(item: String) -> bool: return item.begins_with(str(index) + "@"))
		if seeds.size() > 32:
			data.records.erase(seeds.front())
	if world.medal() != "NO MEDAL":
		data.unlocked = mini(Campaign.LEVEL_COUNT, maxi(int(data.unlocked), index + 2))
	save()
	return {"new_best": new_best, "new_all_stars_best": new_all_stars_best,
		"previous_time": previous_time, "mastery": mastery}

func is_unlocked(index: int) -> bool:
	return index >= 0 and index < Campaign.LEVEL_COUNT and (
		bool(data.get("all_levels_unlocked", false)) or index < int(data.unlocked))

func unlock_all() -> bool:
	data.all_levels_unlocked = true
	return save()

static func mastery_text(earned: Dictionary) -> String:
	var text := "SAVED"
	for goal: String in ["finish", "stars", "time", "fuel", "burns"]:
		text += " / %s %s" % [goal.to_upper(), "+" if earned.get(goal, false) else "-"]
	for goal: String in ["coast", "brake", "salvage", "smooth"]:
		if earned.get(goal, false):
			text += " / " + goal.to_upper()
	return text

func achievements(index: int) -> Dictionary:
	var record: Dictionary = data.records.get(str(index), {})
	if record.is_empty():
		return {}
	var level: Dictionary = Campaign.all()[index]
	var inferred := {"finish": true, "stars": int(record.stars) >= level.stars.size(),
		"time": float(record.time) <= float(level.par), "fuel": bool(record.efficient),
		"burns": int(record.thrusts) <= int(level.get("burn_target", 3))}
	var saved: Dictionary = record.get("mastery", {})
	for key: String in inferred:
		inferred[key] = inferred[key] or saved.get(key, false)
	return inferred

# Style is a souvenir: it is saved per flight but never affects medals, unlocks or scores.
func record_style(index: int, points: int) -> int:
	var table: Dictionary = data.style if data.get("style") is Dictionary else {}
	var best := maxi(int(table.get(str(index), 0)), points)
	if best != int(table.get(str(index), -1)):
		table[str(index)] = best
		data.style = table
		save()
	return best

func finish_endless(world: FlightWorld) -> Dictionary:
	if not world.endless:
		return {"new_best": false, "previous_score": 0}
	var key := "endless_forward_best"
	var previous := int(data.get(key, 0))
	var eligible := world.endless and not world.practice and world.state == FlightWorld.State.DEAD
	if eligible:
		data[key] = maxi(previous, roundi(world.points))
		save()
	return {"new_best": eligible and roundi(world.points) > previous, "previous_score": previous}

func _fail(message: String) -> void:
	error_message = message
	push_error(message)
