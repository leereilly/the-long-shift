class_name FlightProgress
extends RefCounted

const SAVE_PATH := "user://shift-happens-v1.json"
# score_pilot for a saved best whose online owner cannot be known (set before tagging existed).
const UNKNOWN_PILOT := "?"
const DEFAULT_SETTINGS := {"sfx": 0.7, "music": 0.3, "mute": false, "reduced_motion": false,
	"shake": 0.5, "contrast": false, "ghost": true,
	"burn_in": 0.25, "scanlines": 0.5, "motion_blur": 0.25, "curvature": 0.5,
	"color_scheme": "defaultamber", "skip_exit_confirmation": false}

var data: Dictionary = {"version": 1, "unlocked": 1, "all_levels_unlocked": false, "all_levels_locked": false, "records": {}, "deaths": 0, "campaign_intro_seen": false, "pilot_username": "",
	"distance": 0.0, "endless_best": 0, "settings": default_settings()}
var error_message := ""
var save_path := SAVE_PATH

static func default_settings() -> Dictionary:
	var settings := DEFAULT_SETTINGS.duplicate()
	settings.merge(CRTProfile.defaults(), true)
	settings.merge(ArcadeAudioProfile.defaults(), true)
	settings.merge(FlightDepth.defaults(), true)
	settings.merge(BoostBindings.DEFAULTS, true)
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
	data.pilot_username = str(data.get("pilot_username", ""))
	var retired_rewards_removed := data.erase("identity")
	retired_rewards_removed = data.settings.erase("practice") or retired_rewards_removed
	for key: String in data.settings.keys():
		if ArcadeAudioProfile.retired(key):
			retired_rewards_removed = data.settings.erase(key) or retired_rewards_removed
	for table: Dictionary in [data.records, data.get("record_archive", {})]:
		for record: Variant in table.values():
			if record is Dictionary:
				retired_rewards_removed = record.erase("medal") or retired_rewards_removed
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
	var completion_unlocks_changed := false
	var tagged_owners := false
	# Untagged bests on a device that already had a named pilot have unknown owners.
	var legacy_owner := UNKNOWN_PILOT if CampaignScoreProtocol.valid_username(str(data.get("pilot_username", ""))) else ""
	for key: String in data.records:
		var record: Dictionary = data.records[key]
		removed_legacy_ghost = record.erase("ghost") or removed_legacy_ghost
		migrated_scores = _migrate_score(record) or migrated_scores
		if not record.has("score_pilot"):
			record.score_pilot = legacy_owner
			tagged_owners = true
		var index := key.get_slice("@", 0)
		if record.get("layout_revision", "") == Campaign.LAYOUT_REVISION and index.is_valid_int() \
			and int(index) >= 0 and int(index) < Campaign.LEVEL_COUNT:
			var unlocked := mini(Campaign.LEVEL_COUNT, maxi(int(data.unlocked), int(index) + 2))
			completion_unlocks_changed = completion_unlocks_changed or unlocked != int(data.unlocked)
			data.unlocked = unlocked
	var archived := false
	for key: String in data.records.keys():
		var record: Dictionary = data.records[key]
		if record.get("layout_revision", "") != Campaign.LAYOUT_REVISION:
			_archive_record(key, record)
			data.records.erase(key)
			archived = true
	var moved_bests := _migrate_pilot_bests()
	if source_path != save_path or removed_legacy_ghost or migrated_scores or archived or completion_unlocks_changed or retired_rewards_removed or tagged_owners or moved_bests:
		save()

func _archive_record(key: String, record: Dictionary) -> void:
	if not data.has("record_archive"):
		data.record_archive = {}
	var revision := str(record.get("layout_revision", "original"))
	data.record_archive[revision + "/" + key] = record.duplicate(true)

func record_for(index: int, seed_value := -1) -> Dictionary:
	var record: Dictionary = data.records.get(_record_key(index, seed_value), {})
	return record if record.get("layout_revision", "") == Campaign.LAYOUT_REVISION else {}

static func _record_key(index: int, seed_value := -1) -> String:
	return "%d@%d" % [index, seed_value] if seed_value >= 0 else str(index)

func pilot_key() -> String:
	return str(data.get("pilot_username", "")).to_lower()

# The signed-in pilot's own best time, all-stars time and ghost; guests share one slot.
func pilot_record(index: int, seed_value := -1) -> Dictionary:
	var bests: Dictionary = data.get("pilot_bests", {}).get(pilot_key(), {})
	var best: Dictionary = bests.get(_record_key(index, seed_value), {})
	return best if best.get("layout_revision", "") == Campaign.LAYOUT_REVISION else {}

func _set_pilot_record(key: String, best: Dictionary) -> void:
	if not data.get("pilot_bests") is Dictionary:
		data.pilot_bests = {}
	if not data.pilot_bests.get(pilot_key()) is Dictionary:
		data.pilot_bests[pilot_key()] = {}
	data.pilot_bests[pilot_key()][key] = best

# Saves from before per-pilot bests give their times and ghosts to whoever is signed in.
func _migrate_pilot_bests() -> bool:
	if data.get("pilot_bests") is Dictionary:
		return false
	data.pilot_bests = {}
	for key: String in data.records:
		var record: Dictionary = data.records[key]
		var best := {"time": float(record.get("time", 0.0)),
			"layout_revision": str(record.get("layout_revision", ""))}
		if record.has("all_stars_time"):
			best.all_stars_time = float(record.all_stars_time)
			best.all_stars_ghost = record.get("all_stars_ghost", [])
		record.erase("all_stars_ghost")
		_set_pilot_record(key, best)
	return true

# A saved best may go online under a new name only if that pilot, or a guest, set its score.
func claimable_record(index: int, seed_value: int, username: String) -> Dictionary:
	var record := record_for(index, seed_value)
	var owner := str(record.get("score_pilot", UNKNOWN_PILOT))
	return record if owner.is_empty() or owner == username.to_lower() else {}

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
	if value.has("pilot_username") and (not value.pilot_username is String or (
		not value.pilot_username.is_empty() and not CampaignScoreProtocol.valid_username(value.pilot_username))):
		return false
	if value.has("all_levels_unlocked") and not value.all_levels_unlocked is bool:
		return false
	if value.has("all_levels_locked") and not value.all_levels_locked is bool:
		return false
	if value.has("controls_demonstrated") and (not _nonnegative_number(value.controls_demonstrated) \
			or float(value.controls_demonstrated) != floor(float(value.controls_demonstrated)) \
			or int(value.controls_demonstrated) > 7):
		return false
	if value.has("locked_unlocked") and (not _nonnegative_number(value.locked_unlocked) \
			or float(value.locked_unlocked) != floor(float(value.locked_unlocked)) \
			or int(value.locked_unlocked) < 1 or int(value.locked_unlocked) > Campaign.LEVEL_COUNT):
		return false
	if value.has("endless_forward_best") and not _nonnegative_number(value.endless_forward_best):
		return false
	if value.has("record_archive") and not value.record_archive is Dictionary:
		return false
	for key: String in value.settings:
		if BoostBindings.KEYS.has(key):
			if not BoostBindings.valid(value.settings[key]):
				return false
		elif key == "color_scheme":
			if not FlightPalette.valid(value.settings[key]):
				return false
		elif ArcadeAudioProfile.retired(key):
			continue
		elif ArcadeAudioProfile.PARAMETERS.has(key) or key.begins_with("sound_"):
			if not ArcadeAudioProfile.valid(key, value.settings[key]):
				return false
		elif CRTProfile.PARAMETERS.has(key):
			if not CRTProfile.valid(key, value.settings[key]):
				return false
		elif FlightDepth.OPTIONS.has(key):
			if not value.settings[key] is bool:
				return false
		elif DEFAULT_SETTINGS.has(key):
			var setting: Variant = value.settings[key]
			if DEFAULT_SETTINGS[key] is bool:
				if not setting is bool:
					return false
			elif not (setting is float or setting is int) or not is_finite(float(setting)) or float(setting) < 0.0 or float(setting) > 1.0:
				return false
	if BoostBindings.codes(value.settings)[0] == BoostBindings.codes(value.settings)[1]:
		return false
	for key: String in value.records:
		if not value.records[key] is Dictionary:
			return false
		var record: Dictionary = value.records[key]
		if record.has("layout_revision") and not record.layout_revision is String:
			return false
		if record.has("score_pilot") and not record.score_pilot is String:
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
		if not record.get("efficient") is bool:
			return false
		if record.has("all_stars_time") and not _nonnegative_number(record.all_stars_time):
			return false
		for field: String in ["ghost", "all_stars_ghost"]:
			if not _valid_ghost(record.get(field, [])):
				return false
	if value.has("pilot_bests"):
		if not value.pilot_bests is Dictionary:
			return false
		for bests: Variant in value.pilot_bests.values():
			if not bests is Dictionary:
				return false
			for best: Variant in bests.values():
				if not best is Dictionary or not _nonnegative_number(best.get("time")) \
						or not best.get("layout_revision", "") is String \
						or (best.has("all_stars_time") and not _nonnegative_number(best.all_stars_time)) \
						or not _valid_ghost(best.get("all_stars_ghost", [])):
					return false
	return true

func _valid_ghost(frames: Variant) -> bool:
	if not frames is Array:
		return false
	for frame: Variant in frames:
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
	var best := pilot_record(index, world.course_seed if procedural else -1)
	var previous_time := float(best.get("time", 0.0))
	var new_best := best.is_empty() or world.elapsed < previous_time
	var all_stars_time := float(best.get("all_stars_time", 0.0))
	var new_all_stars_best := bool(earned.stars) and (
		not best.has("all_stars_time") or world.elapsed < all_stars_time)
	var device_time := float(previous.get("time", 0.0))
	var run_score: int = FlightWorld.campaign_score(world.ticks) if world.collected_count() == world.level.stars.size() and world.fixed_tick_run else 0
	var previous_score := int(previous.get("score", 0))
	var score_pilot := str(data.get("pilot_username", "")).to_lower() if run_score > previous_score \
		else str(previous.get("score_pilot", UNKNOWN_PILOT if previous_score > 0 else ""))
	data.records[key] = {
		"time": world.elapsed if previous.is_empty() or world.elapsed < device_time else device_time,
		"score": maxi(run_score, previous_score),
		"score_pilot": score_pilot,
		"score_ruleset": FlightWorld.CAMPAIGN_RULESET,
		"layout_revision": Campaign.LAYOUT_REVISION,
		"seed": world.course_seed if procedural else null,
		"thrusts": mini(world.thrust_activations, int(previous.get("thrusts", 2147483647))),
		"stars": maxi(world.collected_count(), int(previous.get("stars", 0))),
		"efficient": world.fuel_efficient() or previous.get("efficient", false),
		"mastery": mastery
	}
	if previous.has("legacy_score"):
		data.records[key]["legacy_score"] = previous.legacy_score
	if bool(earned.stars) or previous.has("all_stars_time"):
		var device_all_stars := float(previous.get("all_stars_time", INF))
		data.records[key]["all_stars_time"] = minf(device_all_stars, world.elapsed) if bool(earned.stars) else device_all_stars
	var pilot_best := {"time": world.elapsed if new_best else previous_time,
		"layout_revision": Campaign.LAYOUT_REVISION}
	if new_all_stars_best or best.has("all_stars_time"):
		pilot_best.all_stars_time = world.elapsed if new_all_stars_best else all_stars_time
		pilot_best.all_stars_ghost = [] if procedural else world.trajectory.duplicate(true) if new_all_stars_best else best.get("all_stars_ghost", [])
	_set_pilot_record(key, pilot_best)
	if procedural:
		var mine: Dictionary = data.pilot_bests[pilot_key()]
		var pilot_seeds: Array = mine.keys().filter(func(item: String) -> bool: return item.begins_with(str(index) + "@"))
		if pilot_seeds.size() > 32:
			mine.erase(pilot_seeds.front())
	if procedural:
		data.records[str(index)] = data.records[key].duplicate(true)
		var seeds: Array = data.records.keys().filter(func(item: String) -> bool: return item.begins_with(str(index) + "@"))
		if seeds.size() > 32:
			data.records.erase(seeds.front())
	data.unlocked = mini(Campaign.LEVEL_COUNT, maxi(int(data.unlocked), index + 2))
	if bool(data.get("all_levels_locked", false)):
		data.locked_unlocked = mini(Campaign.LEVEL_COUNT, maxi(int(data.get("locked_unlocked", 1)), index + 2))
		if index == Campaign.LEVEL_COUNT - 1:
			data.all_levels_locked = false
	save()
	return {"new_best": new_best, "new_all_stars_best": new_all_stars_best,
		"previous_time": previous_time, "mastery": mastery}

func is_unlocked(index: int) -> bool:
	if index < 0 or index >= Campaign.LEVEL_COUNT:
		return false
	if bool(data.get("all_levels_locked", false)):
		return index < int(data.get("locked_unlocked", 1))
	return bool(data.get("all_levels_unlocked", false)) or index < int(data.unlocked)

func is_endless_unlocked() -> bool:
	if bool(data.get("all_levels_locked", false)):
		return false
	if bool(data.get("all_levels_unlocked", false)):
		return true
	for index in range(Campaign.LEVEL_COUNT):
		if record_for(index).is_empty():
			return false
	return true

func unlock_all() -> bool:
	data.all_levels_locked = false
	data.all_levels_unlocked = true
	return save()

func toggle_unlock_all() -> bool:
	var lock_levels := not bool(data.get("all_levels_locked", false)) and is_unlocked(Campaign.LEVEL_COUNT - 1)
	data.all_levels_locked = lock_levels
	data.all_levels_unlocked = not lock_levels
	data.locked_unlocked = 1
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

# Style is a souvenir: it is saved per flight but never affects unlocks or scores.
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
