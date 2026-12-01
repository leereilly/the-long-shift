extends SceneTree

var passed := 0
var failed := 0

class StubScores extends CampaignScores:
	var requests: Array[Dictionary] = []
	var entries: Array = []
	var read_fails := false
	var post_codes: Array[int] = [200]
	var server_error := "DEPENDENCY_UNAVAILABLE"
	var batch_code := 200
	var batch_mutation := ""
	var receipt_outcome := "inserted"
	var receipt_standings := true
	var receipt_best := 0
	var invalid_standings := false

	func table(level: String) -> Dictionary:
		return {"api_version": 1, "level": level, "ruleset": FlightWorld.CAMPAIGN_RULESET,
			"verification": "unverified", "identity": "username_only",
			"notice": CampaignScoreProtocol.NOTICE, "entries": entries}

	func _ready() -> void:
		environment = "staging"
		base_url = "https://scores.test"

	func _request_json(path: String, method := HTTPClient.METHOD_GET,
			headers := PackedStringArray(), body := "") -> Dictionary:
		requests.append({"path": path, "method": method, "headers": headers, "body": body})
		await get_tree().process_frame
		if method == HTTPClient.METHOD_POST:
			var payload: Dictionary = JSON.parse_string(body)
			var code: int = post_codes.pop_front() if not post_codes.is_empty() else 200
			if code != 200:
				return {"code": code, "body": {"error": {"code": server_error}}}
			var receipt := {"api_version": 1, "submission_id": payload.submission_id,
				"outcome": receipt_outcome, "verification": "unverified", "identity": "username_only",
				"notice": CampaignScoreProtocol.NOTICE, "best_at_submission": {
					"username": payload.username, "level": payload.level, "ruleset": payload.ruleset,
					"score": maxi(receipt_best, payload.score)}}
			if receipt_standings and receipt_outcome != "unchanged":
				receipt.leaderboard = table("campaign-99" if invalid_standings else payload.level)
			return {"code": 200, "body": receipt}
		if read_fails:
			return {"code": 503, "body": {"error": {"code": "READ_BUDGET_EXHAUSTED"}}}
		if path.begins_with("/v1/leaderboards?"):
			var boards: Array = []
			for board: Dictionary in CampaignScoreBoards.BOARDS:
				boards.append(table(board.track_id))
			if batch_mutation == "missing":
				boards.pop_back()
			elif batch_mutation == "duplicate":
				boards[22] = boards[0]
			elif batch_mutation == "wrong_ruleset":
				boards[22].ruleset = "wrong"
			return {"code": batch_code, "body": {"api_version": 1,
				"verification": "unverified", "identity": "username_only", "notice": CampaignScoreProtocol.NOTICE,
				"ruleset": FlightWorld.CAMPAIGN_RULESET, "boards": boards}}
		return {"code": 200, "body": table(path.get_slice("/", 3).get_slice("?", 0))}

class StubAvatar extends GitHubPilot:
	func _request_profile(_username: String) -> Error:
		return OK

	func _request_avatar(_user_id: int) -> Error:
		return OK

class DelayedBatchScores extends StubScores:
	signal batch_ready
	signal release_batch

	func _request_json(path: String, method := HTTPClient.METHOD_GET,
			headers := PackedStringArray(), body := "") -> Dictionary:
		var response := await super._request_json(path, method, headers, body)
		if path.begins_with("/v1/leaderboards?"):
			batch_ready.emit()
			await release_batch
		return response

class StubAvatarScores extends CampaignScores:
	var lookups: Array[GitHubPilot] = []

	func _ready() -> void:
		environment = "staging"
		base_url = "https://scores.test"

	func _create_avatar_lookup() -> GitHubPilot:
		var lookup := StubAvatar.new()
		lookups.append(lookup)
		return lookup

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)

func _run() -> void:
	_test_time_scoring()
	_test_score_migration()
	_test_leaderboard_times()
	_test_every_track_ranked()
	var board: Dictionary = CampaignScoreBoards.BOARDS[0]
	var world := FlightWorld.new()
	world.reset(Campaign.all()[0])
	var context := CampaignScoreProtocol.begin_run(world, 0, "Pilot_7")
	check(not context.is_empty(), "reviewed runtime layout is eligible")
	world.state = FlightWorld.State.COMPLETE
	world.stars_taken.fill(true)
	world.ticks = 7200
	world.elapsed = 60.0
	world.points = 8420.5
	var body := CampaignScoreProtocol.submission(context, world)
	check(body.score == 208801 and body.run.ticks == 7200 and body.seed == null,
		"single-run score uses exact simulation ticks rather than supplied points, with static null seed")
	world.points = NAN
	check(not CampaignScoreProtocol.submission(context, world).is_empty(),
		"campaign submission depends on completion time, not the unrelated points field")
	world.points = 8420.5
	check(body.level == board.track_id and body.layout_hash == board.layout_hash
		and body.client_build == board.client_builds[0] and body.run.stars_collected == 3,
		"payload agrees with the reviewed campaign board")
	check(body.submission_id.length() == 36 and body.submission_id[14] == "4"
		and body.submission_id[19] in "89ab",
		"submission uses a UUIDv4")
	for flag: String in ["practice", "endless"]:
		world.set(flag, true)
		check(CampaignScoreProtocol.submission(context, world).is_empty(), flag + " cannot submit")
		world.set(flag, false)
	world.stars_taken[0] = false
	check(CampaignScoreProtocol.submission(context, world).is_empty(), "missing stars cannot submit")
	world.stars_taken.fill(true)
	world.state = FlightWorld.State.DEAD
	check(CampaignScoreProtocol.submission(context, world).is_empty(), "failed runs cannot submit")
	world.state = FlightWorld.State.COMPLETE
	world.ticks = 216001
	check(CampaignScoreProtocol.submission(context, world).is_empty(), "overlong runs cannot submit")
	world.ticks = 7200
	for name_value: String in ["", "ab", "admin", "a".repeat(25), "bad name", "éclair"]:
		check(not CampaignScoreProtocol.valid_username(name_value), "invalid board name rejected: " + name_value)
	check(CampaignScoreProtocol.valid_username("Pilot_7"), "ASCII underscores are accepted without a GitHub account")
	world.reset(Campaign.all()[22], false, false, 0)
	var procedural := CampaignScoreProtocol.begin_run(world, 22, "Pilot_7")
	check(not procedural.is_empty() and procedural.board.seed == 0,
		"ranked procedural layout matches the published seed-zero board")
	world.reset(Campaign.all()[22], false, false, 42)
	check(CampaignScoreProtocol.begin_run(world, 22, "Pilot_7").is_empty(),
		"another procedural seed cannot claim the ranked layout")
	var ten: Array = []
	for index in range(10):
		ten.append({"position": index + 1, "username": "Pilot_%d" % index,
			"score": 1000 - index, "achieved_at": "2026-11-11T00:00:00.000Z"})
	check(not CampaignScores.beats_table(215010, ten) and CampaignScores.beats_table(215009, ten),
		"a full top ten requires strictly beating tenth place, including legacy responses")
	check(CampaignScores.beats_table(1200, []) and CampaignScores.beats_table(1200, ten.slice(0, 9)),
		"empty slots qualify for a valid time")
	await _test_client(ten)
	await _test_transport()
	await _test_identity_resync(ten)
	await _test_identity_hook()
	_test_record_owners()
	await _test_game_hooks()
	_test_score_avatars()
	await _test_attract()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--payload-output="):
			var file := FileAccess.open(arg.trim_prefix("--payload-output="), FileAccess.WRITE)
			check(file != null, "cross-language fixture can be written")
			if file != null:
				file.store_string(JSON.stringify(body))
				file.close()
	print("Score tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _time_finish(ticks: int, fuel: float, burns: int) -> FlightWorld:
	var level := Campaign.endless_level()
	level.bounds = Rect2(0, 0, 20000, 20000)
	level.start = Vector2(5000, 5000)
	level.exit = Vector2(6000, 5000)
	level.stars = [Vector2(5100, 5000), Vector2(5200, 5000), Vector2(5300, 5000)]
	var world := FlightWorld.new()
	world.reset(level)
	world.stars_taken.fill(true)
	world.position = level.exit
	world.ticks = ticks - 1
	world.elapsed = float(ticks - 1) / 120.0
	world.fuel = fuel
	world.thrust_activations = burns
	world.points = 999999
	world.streak = 5.0
	world.step(1.0 / 120.0, false, false)
	return world

func _test_every_track_ranked() -> void:
	var unranked: Array[String] = []
	for index in range(CampaignScoreBoards.BOARDS.size()):
		var board: Dictionary = CampaignScoreBoards.BOARDS[index]
		var world := FlightWorld.new()
		world.reset(Campaign.all()[index], false, false, int(board.seed) if board.seed != null else 0)
		if CampaignScoreProtocol.begin_run(world, index, "Pilot_7").is_empty():
			unranked.append(board.track_id)
	check(unranked.is_empty(), "every campaign track matches its published leaderboard layout: unranked %s" % [unranked])
	var level: Dictionary = Campaign.all()[1].duplicate(true)
	var with_satellite := CampaignScoreProtocol.layout_hash_of(level)
	level.erase("support_satellite")
	check(with_satellite == CampaignScoreProtocol.layout_hash_of(level),
		"the cosmetic support satellite does not change a track's ranked layout hash")
	level.stars = []
	check(with_satellite != CampaignScoreProtocol.layout_hash_of(level), "gameplay layout changes still change the ranked hash")

func _test_leaderboard_times() -> void:
	var board: Dictionary = CampaignScoreBoards.BOARDS[0]
	var body := {"api_version": 1, "level": board.track_id, "ruleset": board.ruleset_id,
		"verification": "unverified", "identity": "username_only", "notice": CampaignScoreProtocol.NOTICE,
		"entries": [{"position": 1, "username": "FastPilot", "ticks": 1200, "score": 1},
			{"position": 2, "username": "SlowPilot", "ticks": 2400, "score": 2}]}
	check(CampaignScores._valid_table(body, board),
		"leaderboard validation accepts fastest-first times even when legacy points disagree")
	body.entries[0].score = 2
	body.entries[1].score = 1
	body.entries[1].ticks = 1199
	check(not CampaignScores._valid_table(body, board),
		"leaderboard validation rejects a slower run ahead of a faster run")
	body.entries = [{"position": 1, "username": "LegacyPilot", "score": 214801}]
	check(CampaignScores._valid_table(body, board) and CampaignScores.completion_ticks(body.entries[0]) == 1200,
		"old score-only responses remain readable during a staged rollout")
	body.entries[0].ticks = 0
	check(not CampaignScores._valid_table(body, board), "invalid explicit times never fall back to legacy points")
	var ten: Array = []
	for index in range(10):
		ten.append({"position": index + 1, "username": "Pilot_%d" % index,
			"ticks": 1200 + index * 10, "score": 1000 - index})
	check(CampaignScores.beats_table(1289, ten) and not CampaignScores.beats_table(1290, ten)
		and not CampaignScores.beats_table(1291, ten),
		"a full leaderboard accepts only a strictly faster tenth-place time")

func _test_time_scoring() -> void:
	var fast := _time_finish(2400, 1.0, 99)
	var slow := _time_finish(2401, 100.0, 1)
	var same := _time_finish(2400, 100.0, 1)
	check(fast.state == FlightWorld.State.COMPLETE and fast.points == 0,
		"campaign finishes do not retain points or bonuses")
	check(fast.ticks == same.ticks and fast.ticks + 1 == slow.ticks
		and fast.points == same.points and same.points == slow.points,
		"one tick faster wins, regardless of fuel, burns or accumulated bonuses")
	check(FlightWorld.campaign_score(1) == 216000
		and FlightWorld.campaign_score(216000) == 1
		and FlightWorld.campaign_score(216001) == 0,
		"the compatibility submission value covers the ranked tick boundaries")
	var world := FlightWorld.new()
	var level := Campaign.endless_level()
	level.bounds = Rect2(0, 0, 20000, 20000)
	level.start = Vector2(5000, 5000)
	level.stars = [level.start]
	world.reset(level)
	world.step(1.0 / 120.0, false, false)
	check(world.collected_count() == 1 and world.points == 0,
		"campaign pickups remain collectible but cannot add ranked points")
	world.reset(level, false, true)
	world.level.stars = [world.position]
	world.level.star_values = [200.0]
	world.stars_taken = [false]
	world.step(1.0 / 120.0, false, false)
	check(world.points == 200 and world.streak == 1.25,
		"endless retains star points and its streak")

func _test_score_migration() -> void:
	var store := FlightProgress.new()
	store.save_path = "user://score-migration-%d.json" % Time.get_ticks_usec()
	store.data.records["0"] = {"time": 12.0, "score": 439975, "thrusts": 4,
		"stars": 3, "efficient": true,
		"all_stars_time": 12.0, "all_stars_ghost": [[0.05, 220.0, 500.0, 0.0]]}
	store.data.unlocked = 2
	store.data.endless_forward_best = 777
	store.save()
	var loaded := FlightProgress.new()
	loaded.save_path = store.save_path
	loaded.load_save()
	var record: Dictionary = loaded.data.record_archive["original/0"]
	check(record.score == 0 and record.get("legacy_score") == 439975
		and record.get("score_ruleset") == FlightWorld.CAMPAIGN_RULESET,
		"legacy campaign points are archived, not compared or inferred from old elapsed times")
	check(record.time == 12.0 and record.all_stars_ghost.size() == 1
		and loaded.data.unlocked == 2 and loaded.data.endless_forward_best == 777,
		"layout migration archives times and ghosts while preserving unlocks and endless bests")
	var world := _time_finish(2400, 60, 4)
	loaded.finish(0, world)
	loaded.finish(0, _time_finish(3600, 100, 1))
	loaded.load_save()
	record = loaded.data.records["0"]
	check(record.score == 213601 and loaded.data.record_archive["original/0"].legacy_score == 439975,
		"new campaign bests persist separately from original-layout records and slower runs")
	DirAccess.remove_absolute(store.save_path)

func _completed_world() -> FlightWorld:
	var world := FlightWorld.new()
	world.reset(Campaign.all()[0])
	world.state = FlightWorld.State.COMPLETE
	world.stars_taken.fill(true)
	world.ticks = 7200
	world.elapsed = 60.0
	world.points = 5000
	return world

func _wait_idle(client: CampaignScores, id: String) -> void:
	for frame in range(500):
		await process_frame
		if not client.pending.has(id) or not client.pending[id].busy:
			await process_frame
			await process_frame
			return
	check(false, "client completed within the test frame budget")

func _local_record(index: int, score: int) -> Dictionary:
	var board: Dictionary = CampaignScoreBoards.BOARDS[index]
	return {"score": score, "score_ruleset": FlightWorld.CAMPAIGN_RULESET,
		"layout_revision": Campaign.LAYOUT_REVISION, "stars": int(board.required_stars), "seed": board.seed}

func _posts(client: StubScores) -> Array:
	return client.requests.filter(func(request: Dictionary) -> bool:
		return request.method == HTTPClient.METHOD_POST).map(func(request: Dictionary) -> Dictionary:
		return JSON.parse_string(request.body))

func _test_identity_resync(ten: Array) -> void:
	var client := StubScores.new()
	root.add_child(client)
	client.entries = ten
	var records := {0: _local_record(0, 5000), 1: _local_record(1, 990), 22: _local_record(22, 4000)}
	var lookup := func(index: int, seed_value: int) -> Dictionary:
		var board: Dictionary = CampaignScoreBoards.BOARDS[index]
		check(seed_value == (int(board.seed) if board.get("seed") != null else -1),
			"saved bests are read for the published ranked seed")
		return records.get(index, {})
	await client.resubmit_local_bests(lookup, "NewPilot")
	var fetched := {}
	for request: Dictionary in client.requests:
		if request.method == HTTPClient.METHOD_GET:
			fetched[str(request.path).get_slice("/", 3).get_slice("?", 0)] = true
	check(fetched.size() == 1 and client.requests[0].path.begins_with("/v1/leaderboards?"),
		"changing username refreshes all boards in one batch, without post-submission GETs")
	var posts := _posts(client)
	check(posts.size() == 2 and posts[0].level == CampaignScoreBoards.BOARDS[0].track_id
		and posts[1].level == CampaignScoreBoards.BOARDS[22].track_id,
		"saved bests that beat tenth place are submitted after a username change, including the ranked maze")
	check(posts.all(func(post: Dictionary) -> bool: return post.username == "NewPilot"),
		"resubmitted saved bests use the new username")
	check(posts[0].score == 5000 and posts[0].run.ticks == FlightWorld.CAMPAIGN_MAX_TICKS + 1 - 5000
		and posts[0].layout_hash == CampaignScoreBoards.BOARDS[0].layout_hash and posts[1].seed == 0,
		"resubmitted payloads carry the saved time, reviewed layout and ranked seed")
	client.requests.clear()
	var listed := ten.duplicate(true)
	listed[0] = {"position": 1, "username": "newpilot", "score": 7000, "achieved_at": "2026-11-11T00:00:00.000Z"}
	listed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	for index in range(listed.size()):
		listed[index].position = index + 1
	client.entries = listed
	records.clear()
	records.merge({0: _local_record(0, 6000), 2: _local_record(2, 8000)})
	await client.resubmit_local_bests(lookup, "NewPilot")
	posts = _posts(client)
	check(posts.size() == 1 and posts[0].level == CampaignScoreBoards.BOARDS[2].track_id and posts[0].score == 8000,
		"a saved best is only sent when it improves the name's existing leaderboard time")
	client.requests.clear()
	client.entries = []
	records.clear()
	records.merge({0: _local_record(0, 5000)})
	client.resubmit_local_bests(lookup, "FirstPilot")
	await client.resubmit_local_bests(lookup, "SecondPilot")
	posts = _posts(client)
	check(posts.size() == 1 and posts[0].username == "SecondPilot",
		"a newer username change cancels the previous resubmission pass")
	client.requests.clear()
	client.read_fails = true
	await client.resubmit_local_bests(lookup, "ThirdPilot")
	check(_posts(client).is_empty(), "unreadable tables never trigger blind bulk resubmission")
	client.read_fails = false
	client.requests.clear()
	records.clear()
	records.merge({0: _local_record(0, 5000)})
	records[0].score_ruleset = "campaign-flow-v1"
	await client.resubmit_local_bests(lookup, "FourthPilot")
	check(_posts(client).is_empty(), "saved bests from a retired ruleset are never resubmitted")
	client.free()

class IdentityScores extends StubScores:
	var resyncs: Array[String] = []
	var lookups: Array[Callable] = []

	func resubmit_local_bests(records: Callable, username: String) -> void:
		resyncs.append(username)
		lookups.append(records)

func _test_identity_hook() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var game := display.get_node("Source/Game")
	game.progress.save_path = "user://score-identity-%d.json" % Time.get_ticks_usec()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	var stub := IdentityScores.new()
	game.add_child(stub)
	game.scores = stub
	game.progress.data.pilot_username = "OldPilot"
	game.progress.data.records["0"] = _local_record(0, 5000).merged({"score_pilot": "oldpilot"})
	game.progress.data.records["1"] = _local_record(1, 5000).merged({"score_pilot": "newpilot"})
	game.pilot.login = "NewPilot"
	game._save_pilot_identity()
	game._save_pilot_identity()
	game.pilot.login = ""
	game._save_pilot_identity()
	check(stub.resyncs == ["NewPilot"],
		"only a change to a valid new username resyncs leaderboards and saved bests")
	check(stub.lookups[0].call(0, -1).is_empty() and not stub.lookups[0].call(1, -1).is_empty(),
		"a username change never uploads another pilot's saved best under the new name")
	var save_path: String = game.progress.save_path
	display.free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)

func _test_record_owners() -> void:
	var save_path := "user://score-owners-%d.json" % Time.get_ticks_usec()
	var progress := FlightProgress.new()
	progress.save_path = save_path
	var world := _completed_world()
	world.ticks = 7200
	progress.data.pilot_username = "LeeReilly"
	progress.finish(0, world)
	check(progress.data.records["0"].score_pilot == "leereilly", "a saved best remembers the pilot who set its score")
	progress.data.pilot_username = "CallumReilly"
	world.ticks = 7300
	progress.finish(0, world)
	check(progress.claimable_record(0, -1, "CallumReilly").is_empty()
		and not progress.claimable_record(0, -1, "leereilly").is_empty(),
		"a slower run by another pilot leaves the best, and its upload rights, with the original pilot")
	world.ticks = 7100
	progress.finish(0, world)
	check(not progress.claimable_record(0, -1, "CallumReilly").is_empty(), "a faster run passes ownership to its pilot")
	progress.data.pilot_username = ""
	progress.finish(1, _completed_world())
	check(not progress.claimable_record(1, -1, "AnyPilot").is_empty(), "a guest's saved best can be claimed by a new name")
	for named in [true, false]:
		progress.data.pilot_username = "LeeReilly" if named else ""
		progress.data.records["0"].erase("score_pilot")
		progress.save()
		var reloaded := FlightProgress.new()
		reloaded.save_path = save_path
		reloaded.load_save()
		check(reloaded.claimable_record(0, -1, "CallumReilly").is_empty() == named,
			"older untagged bests upload only from a device that never had a named pilot" if named else
			"older untagged bests from a guest-only device stay claimable")
	DirAccess.remove_absolute(save_path)

func _test_client(ten: Array) -> void:
	var client := StubScores.new()
	root.add_child(client)
	await client.warm_tables()
	check(client.tables.size() == 23 and client.requests.size() == 1,
		"startup downloads all 23 campaign tables in one request, never Endless")
	var world := _completed_world()
	var initial := FlightWorld.new()
	initial.reset(Campaign.all()[0])
	var context := CampaignScoreProtocol.begin_run(initial, 0, "Pilot_7")
	client.entries = ten
	world.points = 991
	world.ticks = 215010
	var id := client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.messages[id].contains("accepted") and client.requests[-1].method == HTTPClient.METHOD_POST,
		"leaderboard cutoffs do not suppress legitimate runs; the server decides")
	client.requests.clear()
	client.entries = []
	world.points = 5000
	world.ticks = 211001
	client.post_codes = [503, 200]
	id = client.submit_run(context, world)
	# Mutating the next flight cannot change an in-flight score or receipt.
	world.points = 0
	world.ticks = 1
	await create_timer(1.2).timeout
	await _wait_idle(client, id)
	var posts: Array[Dictionary] = []
	for request: Dictionary in client.requests:
		if request.method == HTTPClient.METHOD_POST:
			posts.append(request)
	check(posts.size() == 2 and posts[0].body == posts[1].body
		and posts[0].headers == posts[1].headers
		and str(posts[0].headers).contains(id),
		"transient retries reuse byte-identical JSON and the same Idempotency-Key UUID")
	check(JSON.parse_string(posts[0].body).score == 5000 and client.messages[id].contains("accepted"),
		"asynchronous submission uses the captured run, not mutable world or saved records")
	client.read_fails = true
	client.receipt_standings = false
	world.points = 6000
	world.ticks = 210001
	id = client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.messages[id].contains("accepted") and client.table_errors.has(0)
		and not client.tables.has(0),
		"lookup failure is surfaced, discards stale suppression data, and still submits")
	client.post_codes = [422]
	world.points = 7000
	world.ticks = 209001
	id = client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.messages[id].contains("rejected") and not client.pending.has(id),
		"terminal API rejection is visible and does not retry blindly")
	world.practice = true
	check(client.submit_run(context, world).is_empty(), "practice never enters the HTTP submission path")
	client.free()

func _test_transport() -> void:
	var client := StubScores.new()
	root.add_child(client)
	client.warm_tables()
	await client.warm_tables()
	check(client.requests.size() == 1 and client.tables.size() == 23, "concurrent warmups share one batch")
	for mutation: String in ["missing", "duplicate", "wrong_ruleset"]:
		client.batch_mutation = mutation
		client.tables.clear()
		await client.warm_tables()
		check(client.tables.is_empty(), "invalid batch is rejected atomically: " + mutation)
	client.batch_mutation = ""
	client.batch_code = 404
	client.requests.clear()
	await client.warm_tables()
	check(client.requests.size() == 24 and client.tables.size() == 23, "older backends fall back to individual reads")
	client.batch_code = 503
	client.requests.clear()
	await client.warm_tables()
	check(client.requests.size() == 1, "batch failure never fans out into 23 retries")
	client.batch_code = 200
	client.requests.clear()
	var world := _completed_world()
	world.ticks = 7200
	var initial := FlightWorld.new()
	initial.reset(Campaign.all()[0])
	var context := CampaignScoreProtocol.begin_run(initial, 0, "Pilot_7")
	var id := client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.requests.size() == 1 and client.tables.has(0), "accepted standings avoid both preflight and follow-up GETs")
	client.requests.clear()
	context.username = "pILOT_7"
	id = client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.requests.is_empty(), "equal server-acknowledged best is skipped case-insensitively")
	world.ticks = 8000
	id = client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.requests.is_empty(), "slower server-acknowledged best is skipped")
	context.username = "OtherPilot"
	client.receipt_outcome = "unchanged"
	client.receipt_best = 216001 - 6000
	id = client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.requests.size() == 1, "another username submits; unchanged receipt causes no GET")
	client.requests.clear()
	world.ticks = 7000
	id = client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.requests.is_empty(), "unchanged receipt remembers the better server best, not the submitted run")
	world.ticks = 5000
	client.receipt_outcome = "improved"
	client.invalid_standings = true
	id = client.submit_run(context, world)
	await _wait_idle(client, id)
	check(client.requests.size() == 2 and client.requests[1].method == HTTPClient.METHOD_GET,
		"invalid attached standings fall back to one GET after an improvement")
	client.free()
	var delayed := DelayedBatchScores.new()
	root.add_child(delayed)
	delayed.warm_tables()
	await delayed.batch_ready
	delayed.entries = [{"position": 1, "username": "OtherPilot", "ticks": 5000}]
	id = delayed.submit_run(context, world)
	await _wait_idle(delayed, id)
	delayed.release_batch.emit()
	check(delayed.tables[0].size() == 1, "late startup batch cannot overwrite newer submission standings")
	var payload := CampaignScoreProtocol.submission(context, world)
	var receipt := {"api_version": 1, "submission_id": payload.submission_id,
		"verification": "unverified", "identity": "username_only", "notice": CampaignScoreProtocol.NOTICE,
		"outcome": "unchanged", "best_at_submission": {"username": "WrongPilot", "level": payload.level,
			"ruleset": payload.ruleset, "score": payload.score}}
	check(not CampaignScores._valid_receipt(receipt, payload), "another username's receipt cannot poison acknowledged bests")
	delayed.free()

func _test_game_hooks() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var game := display.get_node("Source/Game")
	game.progress.save_path = "user://score-hooks-%d.json" % Time.get_ticks_usec()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.data.all_levels_unlocked = true
	game.progress.data.settings.practice = false
	game.scores.environment = "staging"
	game.scores.base_url = "https://scores.test"
	game.pilot.login = "Pilot_7"
	game._launch(22, false)
	check(game.flight_seed == 0 and not game._score_context.is_empty(),
		"normal ranked procedural launch forces seed zero")
	game._on_action("new_maze", 0)
	check(game.flight_seed == 0 and not game._score_context.is_empty(),
		"ranked play cannot bypass the fixed seed with the new-maze action")
	game._on_action("retry", 0)
	check(game.flight_seed == 0 and game.world.level.ranked_campaign,
		"ranked manual retry preserves the published procedural maze")
	game.world.state = FlightWorld.State.DEAD
	game._restart_after_death()
	check(game.flight_seed == 0 and game.world.ticks == 0,
		"ranked crash retry preserves seed and resets exact run ticks")
	game.pilot.login = ""
	game._launch(22, false, 42)
	check(game.flight_seed == 42 and game._score_context.is_empty(),
		"guest procedural play remains unranked and may use other seeds")
	game._on_action("retry", 0)
	check(game.flight_seed == 42, "guest manual retry keeps the maze for practice")
	game._on_action("new_maze", 0)
	check(game.flight_seed != 42, "guest play can explicitly chart a new maze")
	game.pilot.login = "Pilot_7"
	game.progress.data.settings.practice = true
	game._launch(22, false, 42)
	check(game.flight_seed == 0 and not game.world.practice and not game._score_context.is_empty(),
		"retired practice settings cannot bypass the ranked procedural seed")
	game.progress.data.settings.practice = false
	game._launch(0, false)
	check(not game._score_context.is_empty(), "authored campaign layouts also pass the launch-time hash check")
	game.world.state = FlightWorld.State.COMPLETE
	game.world.stars_taken.fill(true)
	game.world.ticks = 120
	game._result_record = {}
	game.ui.results(game.world, {}, false, 0)
	game._score_result_updated("")
	await process_frame
	var captions := ""
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		captions += (label as Label).text + "\n"
	check(not captions.contains(CampaignScoreProtocol.NOTICE) and not captions.contains("STYLE") and not captions.contains("PREVIOUS BEST"),
		"campaign results omit the unverified notice, style grade and previous best")
	check(captions.contains("1.000s") and not captions.contains("TIME SCORE"),
		"campaign results show flight time without a points score")
	check(_buttons_fit(game.ui), "results buttons remain inside the 1440x900 UI with online status")
	var result_actions := ""
	for button: Button in game.ui.buttons:
		result_actions += button.text + "\n"
	check(not result_actions.contains("TOP 10"), "results omit the per-track top-ten button")
	check(not captions.contains("SPEED FIRST") and not captions.contains("SAVED")
		and not captions.contains("NEAR MISSES") and not captions.contains("DRIVING ASSESSMENT"),
		"results omit scoring explanations, mastery and detailed driving telemetry")
	game.ui.game_hud(game.world.level, 0, false, false)
	var hud_captions := ""
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		hud_captions += (label as Label).text + "\n"
	check(not hud_captions.contains("BRONZE") and not hud_captions.contains("SILVER")
		and not hud_captions.contains("GOLD"), "live HUD omits tiered target times")
	var rows: Array = []
	for index in range(10):
		rows.append({"position": index + 1, "username": "Pilot_%02d" % index,
			"ticks": 1200 + index * 120, "score": 5000 - index,
			"achieved_at": "2026-11-11T00:00:00.000Z"})
	game.scores.tables[0] = rows
	game.ui.scores_view(0)
	await process_frame
	check(game.ui.screen == "scores", "results have a separate top-10 table surface")
	var board_captions := ""
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		board_captions += (label as Label).text + "\n"
	check(board_captions.contains("10.000s") and not board_captions.contains("005000"),
		"the leaderboard displays elapsed time instead of legacy points")
	check(_buttons_fit(game.ui), "all ten scores and navigation fit on the leaderboard screen")
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		check(not (label as Label).text.contains(CampaignScoreProtocol.NOTICE),
			"top-10 table omits the community-score disclaimer")
	game._prompt_campaign(0)
	check(game.ui.screen == "game" and game.pilot.login == "Pilot_7" and not game._score_context.is_empty(),
		"a known pilot launches a ranked campaign without another prompt or GitHub lookup")
	await _test_record_celebration(game.ui)
	var save_path: String = game.progress.save_path
	display.free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)

func _test_record_celebration(ui: FlightInterface) -> void:
	var settings := ui.display.settings.duplicate()
	var world := FlightWorld.new()
	world.reset(Campaign.all()[0])
	world.state = FlightWorld.State.COMPLETE
	ui.display.settings.reduced_motion = false
	for record: Dictionary in [{"new_best": true}, {"new_all_stars_best": true}]:
		ui.results(world, record, false, 0)
		await process_frame
		var effect := ui.root.find_child("HighScoreCelebration", true, false) as Control
		var banner := ui.root.find_child("HighScoreBanner", true, false) as Label
		check(effect != null and banner != null and banner.text == "NEW BEST TIME!",
			"new campaign records get a prominent best-time banner and celebration")
		if effect != null:
			check(effect.mouse_filter == Control.MOUSE_FILTER_IGNORE and effect.focus_mode == Control.FOCUS_NONE,
				"record effects never block result navigation")
			effect.set_process(false)
			effect._process(10.0)
			check(not effect.is_processing() and (effect.get("particles") as Array).is_empty()
				and banner.modulate == Color.WHITE and banner.scale == Vector2.ONE,
				"record animation finishes cleanly with a steady, readable banner")
	ui.results(world, {}, false, 0)
	check(ui.root.find_child("HighScoreCelebration", true, false) == null,
		"an ordinary finish does not falsely celebrate a record")
	world.practice = true
	ui.results(world, {"new_best": true}, false, 0)
	check(ui.root.find_child("HighScoreCelebration", true, false) == null,
		"practice cannot trigger a high-score celebration")
	world.practice = false
	world.endless = true
	ui.results(world, {"new_best": true}, true, 0)
	check(ui.root.find_child("HighScoreCelebration", true, false) != null,
		"an Endless personal best also celebrates")
	ui.display.settings.reduced_motion = true
	ui.results(world, {"new_best": true}, true, 0)
	var quiet := ui.root.find_child("HighScoreCelebration", true, false) as Control
	check(quiet != null, "reduced motion retains the high-score recognition")
	if quiet != null:
		check(not quiet.is_processing() and (quiet.get("particles") as Array).is_empty(),
			"reduced motion suppresses flashing, sweeping light and moving confetti")
	ui.clear("title")
	check(ui.root.find_child("HighScoreCelebration", true, false) == null,
		"leaving results removes the celebration immediately")
	ui.display.settings = settings

func _buttons_fit(ui: FlightInterface) -> bool:
	var bounds := Rect2(0, 0, 1440, 900)
	for button: Button in ui.buttons:
		if button.is_visible_in_tree() and not bounds.encloses(button.get_global_rect()):
			print("Out-of-bounds button: ", button.text, " ", button.get_global_rect())
			return false
	return true

func _attract_key(game: Node, key: Key, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	game._input(event)

func _test_score_avatars() -> void:
	var client := StubAvatarScores.new()
	root.add_child(client)
	client.ensure_avatar("octocat")
	client.ensure_avatar("Octocat")
	client.ensure_avatar("Pilot_7")
	check(client.lookups.size() == 1, "avatar lookups deduplicate names and skip non-GitHub handles")
	var lookup := client.lookups[0]
	lookup._profile_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(),
		JSON.stringify({"login": "octocat", "id": 583231}).to_utf8_buffer())
	var portrait := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	portrait.fill(Color.WHITE)
	lookup._avatar_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), portrait.save_png_to_buffer())
	check(client.avatars.has("octocat") and client._avatar_lookups.is_empty(),
		"successful avatars are amber-converted and cached independently of the current pilot")
	client.ensure_avatar("octocat")
	check(client.lookups.size() == 1, "cached avatars do not repeat HTTP lookups on another flight")
	client.ensure_avatar("missing-pilot")
	client.lookups[1]._profile_completed(HTTPRequest.RESULT_SUCCESS, 404, PackedStringArray(), PackedByteArray())
	client.ensure_avatar("missing-pilot")
	check(client.lookups.size() == 2 and not client.avatars.has("missing-pilot")
		and client._avatar_lookups.is_empty(), "failed avatars retain initials and are not requested every ten seconds")
	client.free()

func _test_score_alignment(game: Node, rows: Array) -> void:
	var environment: String = game.scores.environment
	var base_url: String = game.scores.base_url
	game.scores.environment = "production"
	game.scores.base_url = "https://example.invalid"
	for attract: bool in [true, false]:
		var reference: Dictionary = {}
		for count: int in [10, 3, 1, 0]:
			game.scores.tables[1] = rows.slice(0, count)
			if attract:
				game.ui.attract_scores_view(1)
			else:
				game.ui.scores_view(1)
			await process_frame
			await process_frame
			if count == 10:
				var header := game.ui.root.find_child("ScoreHeader", true, false) as HBoxContainer
				var name_label := game.ui.root.find_child("ScoreName01", true, false) as Label
				check(header != null and (header.get_child(0) as Label).text == "RANK"
					and (header.get_child(1) as Label).text == "USERNAME"
					and (header.get_child(2) as Label).text == "FLIGHT TIME",
					"leaderboard headers place username second and time third (attract=%s)" % attract)
				if name_label != null:
					var row := name_label.get_parent() as HBoxContainer
					check(row.get_child(2) == name_label and row.get_child(3) is Label
						and (row.get_child(3) as Label).text == "10.000s",
						"leaderboard values follow the same rank, username, time order (attract=%s)" % attract)
				else:
					check(false, "leaderboard renders a username row (attract=%s)" % attract)
			for node: Node in game.ui.root.find_children("*", "Label", true, false):
				var label := node as Label
				if not label.get_parent() is Container:
					continue
				if count == 10:
					reference[label.text] = label.global_position.y
				elif reference.has(label.text):
					check(is_equal_approx(label.global_position.y, reference[label.text]),
						"%s stays at the same height with %d scores (attract=%s)" % [
							label.text, count, attract])
	game.scores.tables[1] = rows
	game.scores.environment = environment
	game.scores.base_url = base_url
	game.ui.attract_scores_view(1)
	await process_frame
	await process_frame

func _test_attract() -> void:
	ProjectSettings.set_setting("scores/environment", "offline")
	var display := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var game := display.get_node("Source/Game")
	game.progress.save_path = "user://attract-test-%d.json" % Time.get_ticks_usec()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	if not game.has_method("_advance_attract"):
		check(false, "main menu has a timed per-level score attract mode")
		display.free()
		return
	var scores_option: Button
	for button: Button in game.ui.buttons:
		if button.text.ends_with("LEADERBOARDS"):
			scores_option = button
	check(scores_option != null, "the main menu includes a High Scores option")
	if scores_option != null:
		var selection: int = game.ui.buttons.find(scores_option)
		game.ui.focus_option(selection)
		game._key_changed(1, true)
		check(game.screens == ["title", "attract"] and game._attract_track == 0,
			"confirming High Scores opens the first leaderboard immediately")
		game._key_changed(1, true)
		check(game._attract_track == 0, "holding the opening Shift cannot skip the first leaderboard")
		game._key_changed(1, false)
		game._key_changed(0, true)
		game._key_changed(0, false)
		check(game._attract_track == Campaign.LEVEL_COUNT - 1,
			"menu-opened high scores support the existing Shift browsing and wrap")
		_attract_key(game, KEY_ESCAPE)
		check(game.screens == ["title"] and game.ui.selected == selection,
			"leaving menu-opened scores restores focus to High Scores without activating it")
		game.ui.buttons[selection].pressed.emit()
		check(game.screens == ["title", "attract"] and game._attract_track == 0,
			"mouse activation also opens the first leaderboard immediately")
		_attract_key(game, KEY_ESCAPE)
	game.ui.focus_option(2)
	game._advance_attract(9.9)
	check(game.screens.back() == "title", "attract mode waits ten full idle seconds")
	_attract_key(game, KEY_F)
	game._advance_attract(9.9)
	check(game.screens.back() == "title", "even an unmapped key resets menu inactivity")
	game._advance_attract(0.1)
	check(game.screens == ["title", "attract"] and game._attract_track == 0,
		"ten idle seconds opens the first flight without launching gameplay")
	game._advance_attract(9.9)
	check(game._attract_track == 0, "each leaderboard remains for ten seconds")
	game._advance_attract(0.1)
	check(game._attract_track == 1, "idle carousel advances one flight at a time")
	_attract_key(game, KEY_LEFT)
	check(game._attract_track == 0 and game.screens.back() == "attract", "left arrow browses back")
	_attract_key(game, KEY_LEFT, true)
	check(game._attract_track == 0, "key repeat does not skip score screens")
	_attract_key(game, KEY_LEFT)
	check(game._attract_track == 22, "browsing wraps back to the last flight")
	game._key_changed(1, true)
	check(game._attract_track == 0, "right Shift wraps forward without confirming a menu")
	game._key_changed(1, true)
	check(game._attract_track == 0, "duplicate Shift presses are ignored")
	game._key_changed(1, false)
	game._key_changed(0, true)
	check(game._attract_track == 22, "left Shift browses backward")
	game._key_changed(0, false)
	_attract_key(game, KEY_RIGHT)
	check(game._attract_track == 0, "right arrow browses forward")
	game._advance_attract(9.9)
	check(game._attract_track == 0, "manual browsing restarts the ten-second page timer")
	game._advance_attract(0.1)
	check(game._attract_track == 1, "automatic cycling resumes after manual browsing")
	var rows: Array = []
	var portrait := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	portrait.fill(Color.WHITE)
	for index in range(10):
		var username := "Pilot_%02d" % index
		rows.append({"position": index + 1, "username": username,
			"ticks": 1200 + index * 120, "score": 5000 - index})
		game.scores.avatars[username.to_lower()] = GitHubPilot.amber_avatar(portrait)
	game.scores.tables[1] = rows
	game._score_table_updated(1)
	await process_frame
	await process_frame
	var captions := ""
	var bounds := Rect2(0, 0, 1440, 900)
	for label: Node in game.ui.root.find_children("*", "Label", true, false):
		captions += (label as Label).text + "\n"
		check(bounds.encloses((label as Label).get_global_rect()), "attract text fits the viewport")
	check(captions.contains("Pilot_09") and captions.contains("19.000s")
		and not captions.contains("004991") and not captions.contains("TIME SCORE")
		and not captions.contains(CampaignScoreProtocol.NOTICE),
		"the full top ten shows usernames and times without the community-score disclaimer")
	check(captions.contains("BROWSE MAPS") and not captions.contains("10s")
		and not captions.contains("AUTO ADVANCE"),
		"high scores omit the automatic-advance message")
	var browse := game.ui.root.find_child("ScoreBrowseKeys", true, false) as HBoxContainer
	check(browse != null, "high scores have a dedicated keycap browsing hint")
	if browse != null:
		check(is_equal_approx(browse.get_global_rect().get_center().x, bounds.get_center().x),
			"score browsing hint is horizontally centered")
		var keys: Array[String] = []
		for panel: Node in browse.find_children("*", "PanelContainer", true, false):
			var style := (panel as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
			check(style != null and style.border_width_left > 0 and style.border_width_top > 0
				and style.border_width_right > 0 and style.border_width_bottom > 0,
				"each browsing keycap has a visible border")
			check((panel as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE
				and (panel as Control).focus_mode == Control.FOCUS_NONE,
				"browsing keycaps never intercept input")
			keys.append((panel.get_child(0) as Label).text)
		check(keys == ["LEFT SHIFT", "<-", "->", "RIGHT SHIFT"],
			"both directions show Shift and arrow alternatives, not a simultaneous chord")
	var avatars: Array[Node] = game.ui.root.find_children("ScoreAvatar*", "TextureRect", true, false)
	check(avatars.size() == 10 and avatars[9].texture != null, "all ten ranks display cached avatars")
	await _test_score_alignment(game, rows)
	game._score_table_updated(0)
	check(game._attract_track == 1, "late data from another track cannot switch the page")
	_attract_key(game, KEY_ESCAPE)
	check(game.screens == ["title"] and game.ui.selected == 2,
		"any other key returns to the same menu selection without activating it")
	game._advance_attract(9.9)
	check(game.screens.back() == "title", "returning to the menu resets inactivity")
	game._key_changed(0, true)
	game._advance_attract(10.0)
	check(game.screens.back() == "title", "a held Shift never triggers attract mode")
	game._key_changed(0, false)
	game._lose_focus()
	game._advance_attract(10.0)
	check(game.screens.back() == "title", "an unfocused menu does not start attract mode")
	game._web_key([3, false])
	game._advance_attract(10.0)
	check(game.screens.back() == "attract", "browser focus restoration re-arms the idle timer")
	game._web_key([2, false])
	game._advance_attract(10.0)
	check(game._attract_track == 0, "browser blur freezes automatic score rotation")
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	_attract_key(game, KEY_ENTER)
	game._on_action("settings", 0)
	game._advance_attract(20.0)
	check(game.screens.back() == "settings", "settings are never interrupted by score screens")
	var cached := StubScores.new()
	game.add_child(cached)
	game.scores = cached
	game.screens.assign(["title"])
	game._enter_attract()
	for index in range(50):
		game._browse_attract(1)
	check(cached.requests.is_empty(), "repeated carousel rotations never download leaderboards")
	await process_frame
	await process_frame
	var save_path: String = game.progress.save_path
	display.free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
