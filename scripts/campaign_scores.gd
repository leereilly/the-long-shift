class_name CampaignScores
extends Node

signal table_updated(index: int)
signal result_updated(submission_id: String)
signal avatar_updated(username: String)
signal warming_completed(success: bool)

const MAX_PENDING := 8
const RETRY_LIMIT := 3
var environment := ""
var base_url := ""
var tables: Dictionary = {}
var table_errors: Dictionary = {}
var pending: Dictionary = {}
var messages: Dictionary = {}
var warming := false
var _acknowledged_bests: Dictionary = {}
var _table_versions: Dictionary = {}
var avatars: Dictionary = {}
var _avatar_attempted: Dictionary = {}
var _avatar_lookups: Dictionary = {}
var _identity_generation := 0

func ensure_avatar(username: String) -> void:
	var key := username.to_lower()
	if not enabled() or not GitHubPilot.valid_username(username) or _avatar_attempted.has(key) or avatars.has(key):
		return
	_avatar_attempted[key] = true
	var lookup := _create_avatar_lookup()
	add_child(lookup)
	_avatar_lookups[key] = lookup
	lookup.resolved.connect(func(outcome: String, _message: String) -> void:
		if outcome != "valid" or lookup.avatar_status.begins_with("Avatar unavailable"):
			_finish_avatar_lookup(key, lookup))
	lookup.avatar_updated.connect(func() -> void: _finish_avatar_lookup(key, lookup))
	lookup.lookup(username)

func _create_avatar_lookup() -> GitHubPilot:
	return GitHubPilot.new()

func _finish_avatar_lookup(key: String, lookup: GitHubPilot) -> void:
	if not _avatar_lookups.has(key):
		return
	if lookup.avatar != null:
		avatars[key] = lookup.avatar
	_avatar_lookups.erase(key)
	avatar_updated.emit(key)
	lookup.queue_free()

func _ready() -> void:
	environment = str(ProjectSettings.get_setting("scores/environment", "production"))
	if OS.has_feature("web"):
		var selection: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('scores')")
		if selection is String and not selection.is_empty():
			environment = selection
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scores-environment="):
			environment = arg.trim_prefix("--scores-environment=")
	if environment == "offline":
		return
	if environment not in ["staging", "production"]:
		push_error("Unknown score environment: " + environment)
		environment = "offline"
		return
	base_url = str(ProjectSettings.get_setting("scores/" + environment + "_url", "")).trim_suffix("/")
	if not base_url.begins_with("https://") or base_url.contains("?") or base_url.contains("#"):
		push_error("Online scores require a configured HTTPS API base URL.")
		base_url = ""
		return
	warm_tables.call_deferred()

func enabled() -> bool:
	return not base_url.is_empty() and environment in ["staging", "production"]

func ranked_seed(index: int, username: String, practice: bool) -> int:
	if not enabled() or practice or not CampaignScoreProtocol.valid_username(username):
		return -1
	var board := CampaignScoreProtocol.board_at(index)
	return int(board.seed) if board.get("seed") != null else -1

func warm_tables() -> void:
	await refresh_tables()

func refresh_tables() -> bool:
	if not enabled():
		return false
	if warming:
		return await warming_completed
	warming = true
	var versions := _table_versions.duplicate()
	var response := await _request_json("/v1/leaderboards?ruleset=" + FlightWorld.CAMPAIGN_RULESET)
	var body: Variant = response.get("body")
	var success := false
	if int(response.get("code", 0)) in [404, 405]:
		# Older deployed Workers can still serve the existing single-board contract.
		success = true
		for index in range(CampaignScoreBoards.BOARDS.size()):
			if not await refresh_track(index):
				success = false
	elif int(response.get("code", 0)) == 200 and _valid_batch(body):
		var by_level := {}
		for table: Dictionary in body.boards:
			by_level[table.level] = table
		for index in range(CampaignScoreBoards.BOARDS.size()):
			if versions.get(index, 0) == _table_versions.get(index, 0):
				_store_table(index, by_level[CampaignScoreBoards.BOARDS[index].track_id])
		success = true
	else:
		var message := "Invalid leaderboard batch." if int(response.get("code", 0)) == 200 else _error_text(response)
		for index in range(CampaignScoreBoards.BOARDS.size()):
			if versions.get(index, 0) != _table_versions.get(index, 0):
				continue
			table_errors[index] = message
			tables.erase(index)
			table_updated.emit(index)
	warming = false
	warming_completed.emit(success)
	return success

static func _valid_batch(body: Variant) -> bool:
	if not body is Dictionary or body.get("api_version") != 1 or body.get("ruleset") != FlightWorld.CAMPAIGN_RULESET:
		return false
	if body.get("verification") != "unverified" or body.get("identity") != "username_only" or body.get("notice") != CampaignScoreProtocol.NOTICE:
		return false
	var boards: Variant = body.get("boards")
	if not boards is Array or boards.size() != CampaignScoreBoards.BOARDS.size():
		return false
	var seen := {}
	for table: Variant in boards:
		if not table is Dictionary or not table.get("level") is String or seen.has(table.level):
			return false
		var index := -1
		for candidate in range(CampaignScoreBoards.BOARDS.size()):
			if CampaignScoreBoards.BOARDS[candidate].track_id == table.level:
				index = candidate
				break
		if index < 0 or not _valid_table(table, CampaignScoreBoards.BOARDS[index]):
			return false
		seen[table.level] = true
	return true

func _store_table(index: int, body: Dictionary) -> void:
	_table_versions[index] = int(_table_versions.get(index, 0)) + 1
	tables[index] = body.entries.duplicate(true)
	for entry: Dictionary in tables[index]:
		entry.ticks = completion_ticks(entry)
	table_errors.erase(index)
	table_updated.emit(index)

func refresh_track(index: int) -> bool:
	var board := CampaignScoreProtocol.board_at(index)
	if not enabled() or board.is_empty():
		return false
	var version := int(_table_versions.get(index, 0))
	var response := await _request_json("/v1/leaderboards/%s?ruleset=%s&limit=10" % [
		board.track_id, board.ruleset_id])
	if version != int(_table_versions.get(index, 0)):
		return tables.has(index) and not table_errors.has(index)
	var body: Variant = response.get("body")
	if int(response.get("code", 0)) == 200 and _valid_table(body, board):
		_store_table(index, body)
		return true
	var message := _error_text(response)
	if int(response.get("code", 0)) == 200:
		message = "Leaderboard response did not match this track's top-10 contract."
	table_errors[index] = message
	# Stale data must never silently suppress a new submission.
	tables.erase(index)
	table_updated.emit(index)
	return false

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value))

static func completion_ticks(entry: Dictionary) -> int:
	if entry.has("ticks"):
		return int(entry.ticks) if _integer(entry.ticks) else -1
	var score: Variant = entry.get("score")
	if not _integer(score) or score < 1 or score > FlightWorld.CAMPAIGN_MAX_TICKS:
		return -1
	return FlightWorld.CAMPAIGN_MAX_TICKS + 1 - int(score)

static func _valid_table(body: Variant, board: Dictionary) -> bool:
	if not body is Dictionary or body.get("api_version") != 1 or body.get("level") != board.track_id:
		return false
	if body.get("ruleset") != board.ruleset_id or body.get("verification") != "unverified":
		return false
	if body.get("identity") != "username_only" or body.get("notice") != CampaignScoreProtocol.NOTICE:
		return false
	var entries: Variant = body.get("entries")
	if not entries is Array or entries.size() > 10:
		return false
	var previous_ticks := 0
	for index in range(entries.size()):
		var entry: Variant = entries[index]
		if not entry is Dictionary or entry.get("position") != index + 1:
			return false
		if not entry.get("username") is String or not CampaignScoreProtocol.valid_username(entry.username):
			return false
		var ticks := completion_ticks(entry)
		if ticks < 1 or ticks < previous_ticks or ticks > int(board.max_ticks):
			return false
		previous_ticks = ticks
	return true

static func beats_table(ticks: int, entries: Array) -> bool:
	return entries.size() < 10 or ticks < completion_ticks(entries[9])

func submit_run(context: Dictionary, world: FlightWorld) -> String:
	if not enabled():
		return ""
	var body := CampaignScoreProtocol.submission(context, world)
	if body.is_empty():
		return ""
	var id := _enqueue(body)
	if pending.has(id):
		_set_message(id, "Preparing online score...")
		_first_submission.call_deferred(id)
	return id

func _enqueue(body: Dictionary) -> String:
	var id: String = body.submission_id
	if int(body.run.ticks) >= int(_acknowledged_bests.get(_best_key(body), FlightWorld.CAMPAIGN_MAX_TICKS + 1)):
		_set_message(id, "Not submitted: this time does not improve your server-acknowledged best.")
		return id
	if pending.size() >= MAX_PENDING:
		messages[id] = "Online submission queue is full. This run was not sent."
		result_updated.emit(id)
		return id
	# Freeze the serialized body before any asynchronous read or later flight mutation.
	pending[id] = {"body": JSON.stringify(body), "payload": body,
		"index": int(str(body.level).trim_prefix("campaign-")) - 1,
		"attempts": 0, "busy": true, "created_ms": Time.get_ticks_msec(),
		"retry_at_ms": 0}
	return id

# After a username change, batch-refresh tables and enter eligible saved bests.
# records(index, seed) returns the local record for that board's ranked seed (-1 if static).
func resubmit_local_bests(records: Callable, username: String) -> void:
	if not enabled() or not CampaignScoreProtocol.valid_username(username):
		return
	_identity_generation += 1
	var generation := _identity_generation
	var candidates: Array[Dictionary] = []
	for index in range(CampaignScoreBoards.BOARDS.size()):
		var board := CampaignScoreProtocol.board_at(index)
		var seed_value := int(board.seed) if board.get("seed") != null else -1
		var payload := CampaignScoreProtocol.record_submission(index, records.call(index, seed_value), username)
		if not payload.is_empty():
			candidates.append({"index": index, "payload": payload})
	if candidates.is_empty() or not await refresh_tables() or generation != _identity_generation:
		return
	for candidate: Dictionary in candidates:
		var index: int = candidate.index
		var payload: Dictionary = candidate.payload
		if not tables.has(index) or not _improves_table(int(payload.run.ticks), username, tables[index]):
			continue
		var id := _enqueue(payload)
		if pending.has(id):
			await _send(id)
			if generation != _identity_generation:
				return

static func _improves_table(ticks: int, username: String, entries: Array) -> bool:
	for entry: Dictionary in entries:
		if str(entry.username).to_lower() == username.to_lower():
			return ticks < completion_ticks(entry)
	return beats_table(ticks, entries)

func _first_submission(id: String) -> void:
	await _send(id)

func _best_key(payload: Dictionary) -> String:
	return "%s|%s|%s|%s" % [base_url, payload.ruleset, payload.level, str(payload.username).to_lower()]

func retry(id: String) -> void:
	if not pending.has(id):
		return
	var item: Dictionary = pending[id]
	if item.busy or Time.get_ticks_msec() < int(item.retry_at_ms):
		return
	if Time.get_ticks_msec() - int(item.created_ms) >= 86400000:
		_set_message(id, "Retry window expired. This run will not be sent under a new ID.")
		pending.erase(id)
		return
	item.busy = true
	item.attempts = 0
	_send.call_deferred(id)

func can_retry(id: String) -> bool:
	return pending.has(id) and not pending[id].busy and Time.get_ticks_msec() >= int(pending[id].retry_at_ms)

func _send(id: String) -> void:
	var item: Dictionary = pending[id]
	item.attempts += 1
	_set_message(id, "Submitting online score (%s)..." % environment)
	var response := await _request_json("/v1/submissions", HTTPClient.METHOD_POST,
		PackedStringArray(["Content-Type: application/json", "Idempotency-Key: " + id]), item.body)
	var code := int(response.get("code", 0))
	var body: Variant = response.get("body")
	if code == 200 and _valid_receipt(body, item.payload):
		var key := _best_key(item.payload)
		var ticks := FlightWorld.CAMPAIGN_MAX_TICKS + 1 - int(body.best_at_submission.score)
		_acknowledged_bests[key] = mini(ticks, int(_acknowledged_bests.get(key, FlightWorld.CAMPAIGN_MAX_TICKS + 1)))
		_set_message(id, "Online score accepted / " + str(body.outcome).to_upper())
		var index := int(item.index)
		pending.erase(id)
		if body.outcome != "unchanged":
			if _valid_table(body.get("leaderboard"), CampaignScoreProtocol.board_at(index)):
				_store_table(index, body.leaderboard)
			else:
				await refresh_track(index)
		return
	var retryable := code == 0 or code == 429 or code >= 500 or code == 200
	if not retryable:
		_set_message(id, "Score rejected: " + _error_text(response))
		pending.erase(id)
		return
	var delay := maxf(pow(2.0, int(item.attempts) - 1), _retry_after(response.get("headers", PackedStringArray())))
	item.retry_at_ms = Time.get_ticks_msec() + int(delay * 1000)
	if int(item.attempts) < RETRY_LIMIT and delay <= 30.0:
		_set_message(id, "Submission failed: %s. Retrying the same receipt in %.0fs." % [_error_text(response), delay])
		await get_tree().create_timer(delay).timeout
		await _send(id)
		return
	item.busy = false
	_set_message(id, "Submission unavailable: %s. Retry the same receipt after %.0fs." % [_error_text(response), delay])
	_notify_retry_ready(id, delay)

func _notify_retry_ready(id: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if can_retry(id):
		result_updated.emit(id)

static func _valid_receipt(body: Variant, payload: Dictionary) -> bool:
	if not body is Dictionary or body.get("api_version") != 1 or body.get("submission_id") != payload.submission_id:
		return false
	if body.get("verification") != "unverified" or body.get("identity") != "username_only" or body.get("notice") != CampaignScoreProtocol.NOTICE:
		return false
	var best: Variant = body.get("best_at_submission")
	return body.get("outcome") in ["inserted", "improved", "unchanged"] and best is Dictionary \
		and best.get("level") == payload.level and best.get("ruleset") == payload.ruleset \
		and best.get("username") is String and best.username.to_lower() == str(payload.username).to_lower() \
		and _integer(best.get("score")) and best.score >= payload.score and best.score <= FlightWorld.CAMPAIGN_MAX_TICKS

static func _retry_after(headers: PackedStringArray) -> float:
	for header: String in headers:
		if header.to_lower().begins_with("retry-after:"):
			var value := header.substr(header.find(":") + 1).strip_edges()
			if value.is_valid_int():
				return clampf(float(value), 0.0, 86400.0)
	return 0.0

static func _error_text(response: Dictionary) -> String:
	if response.has("error"):
		return str(response.error)
	var body: Variant = response.get("body")
	if body is Dictionary and body.get("error") is Dictionary:
		return str(body.error.get("code", "HTTP %d" % int(response.get("code", 0))))
	return "HTTP %d / unreadable response" % int(response.get("code", 0))

func _set_message(id: String, message: String) -> void:
	messages[id] = message
	result_updated.emit(id)

func _request_json(path: String, method := HTTPClient.METHOD_GET,
		headers := PackedStringArray(), body := "") -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 10.0
	request.body_size_limit = 262144
	add_child(request)
	var error := request.request(base_url + path, headers, method, body)
	if error != OK:
		request.queue_free()
		return {"code": 0, "error": "Could not start HTTP request: " + error_string(error)}
	var response: Array = await request.request_completed
	request.queue_free()
	if int(response[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0, "error": "Network request failed (result %d)." % int(response[0])}
	var parser := JSON.new()
	if parser.parse((response[3] as PackedByteArray).get_string_from_utf8()) != OK:
		return {"code": int(response[1]), "headers": response[2], "error": "API returned invalid JSON."}
	return {"code": int(response[1]), "headers": response[2], "body": parser.data}
