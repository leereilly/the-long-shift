class_name CampaignScoreProtocol
extends RefCounted

const NOTICE := "Unverified community scores. Names are not authenticated."
const RESERVED := ["admin", "administrator", "moderator", "system", "official"]

static func valid_username(value: String) -> bool:
	if value.length() < 3 or value.length() > 24 or value.to_lower() in RESERVED:
		return false
	for index in range(value.length()):
		var character := value[index]
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
			if index == 0 or not character in "_-":
				return false
	return true

static func board_at(index: int) -> Dictionary:
	if index < 0 or index >= CampaignScoreBoards.BOARDS.size():
		return {}
	return CampaignScoreBoards.BOARDS[index]

static func begin_run(world: FlightWorld, index: int, username: String) -> Dictionary:
	var board := board_at(index)
	if board.is_empty() or board.ruleset_id != FlightWorld.CAMPAIGN_RULESET or not valid_username(username) or world.practice or world.endless:
		return {}
	if world.level.get("procedural", false) and world.course_seed != int(board.seed):
		return {}
	var layout_hash := layout_hash_of(world.level)
	if layout_hash != board.layout_hash:
		return {}
	return {"board": board, "username": username, "layout_hash": layout_hash}

static func submission(context: Dictionary, world: FlightWorld) -> Dictionary:
	if context.is_empty() or world.practice or world.endless or world.state != FlightWorld.State.COMPLETE:
		return {}
	var board: Dictionary = context.board
	if world.collected_count() != int(board.required_stars) or world.ticks < 1 or world.ticks > int(board.max_ticks):
		return {}
	if not world.fixed_tick_run:
		return {}
	if board.ruleset_id != FlightWorld.CAMPAIGN_RULESET:
		return {}
	var score := FlightWorld.campaign_score(world.ticks)
	if score > int(board.max_score):
		return {}
	if board.seed != null and world.course_seed != int(board.seed):
		return {}
	return {
		"submission_id": uuid_v4(), "username": context.username,
		"level": board.track_id, "ruleset": board.ruleset_id,
		"client_build": board.client_builds[0], "layout_hash": context.layout_hash,
		"seed": board.seed, "score": score,
		"run": {"mode": "campaign", "completed": true, "practice": false,
			"stars_collected": world.collected_count(), "ticks": world.ticks}
	}

# Rebuild a submission from a saved local best, e.g. to enter it under a new username.
static func record_submission(index: int, record: Dictionary, username: String) -> Dictionary:
	var board := board_at(index)
	if board.is_empty() or board.ruleset_id != FlightWorld.CAMPAIGN_RULESET:
		return {}
	if record.get("score_ruleset") != board.ruleset_id or record.get("layout_revision") != Campaign.LAYOUT_REVISION:
		return {}
	var score: Variant = record.get("score")
	if not (score is int or score is float) or float(score) != floorf(float(score)):
		return {}
	var ticks := FlightWorld.CAMPAIGN_MAX_TICKS + 1 - int(score)
	if int(score) < 1 or int(score) > int(board.max_score) or ticks < 1 or ticks > int(board.max_ticks):
		return {}
	if int(record.get("stars", 0)) < int(board.required_stars):
		return {}
	if board.seed != null and record.get("seed") != board.seed:
		return {}
	# The saved best must match the layout this board publishes today.
	var world := FlightWorld.new()
	world.reset(Campaign.all()[index], false, false, int(board.seed) if board.seed != null else 0)
	var context := begin_run(world, index, username)
	if context.is_empty():
		return {}
	return {
		"submission_id": uuid_v4(), "username": username,
		"level": board.track_id, "ruleset": board.ruleset_id,
		"client_build": board.client_builds[0], "layout_hash": context.layout_hash,
		"seed": board.seed, "score": int(score),
		"run": {"mode": "campaign", "completed": true, "practice": false,
			"stars_collected": int(board.required_stars), "ticks": ticks}
	}

# Cosmetic level keys that cannot change a run's time are left out of the ranked hash, so
# adding one does not silently unrank a track whose published manifest predates it.
const UNRANKED_LAYOUT_KEYS := ["support_satellite"]

static func layout_hash_of(level: Dictionary) -> String:
	var ranked := level.duplicate(true)
	for key: String in UNRANKED_LAYOUT_KEYS:
		ranked.erase(key)
	return "sha256:" + JSON.stringify(canonical_layout(ranked), "", true, true).sha256_text()

static func uuid_v4() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]

static func canonical_layout(value: Variant) -> Variant:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return value
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return {"type": type_string(typeof(value)), "value": [value.x, value.y]}
		TYPE_RECT2:
			return {"type": "Rect2", "value": [
				value.position.x, value.position.y, value.size.x, value.size.y]}
		TYPE_ARRAY:
			var items: Array = []
			for item: Variant in value:
				items.append(canonical_layout(item))
			return items
		TYPE_DICTIONARY:
			var entries: Dictionary = {}
			for key: Variant in value:
				var normalized_key := str(key)
				assert(not entries.has(normalized_key), "Duplicate normalized layout key")
				entries[normalized_key] = canonical_layout(value[key])
			return entries
		_:
			assert(false, "Unsupported ranked layout value: " + type_string(typeof(value)))
			return null
