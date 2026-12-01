class_name FlightGoals
extends RefCounted

static func for_run(world: FlightWorld, record: Dictionary, entries: Array = [], username := "") -> Dictionary:
	if world.practice:
		return {"headline": "PRACTICE COMPLETE", "next": "Try a normal flight to save a record and unlock the next course."}
	if world.endless:
		var previous := int(record.get("previous_score", 0))
		return {"headline": "PERSONAL BEST +%d" % (roundi(world.points) - previous) if record.get("new_best", false) else "SHIFT ENDED",
			"next": "NEXT TARGET / %d POINTS" % (maxi(previous, roundi(world.points)) + 1)}
	var time := float(world.ticks) / 120.0
	var previous := float(roundi(float(record.get("previous_time", 0.0)) * 120.0)) / 120.0
	var headline := "FLIGHT COMPLETE / NEXT FLIGHT READY" if record.get("next_unlocked", false) else "FLIGHT COMPLETE"
	if previous > 0.0 and time < previous:
		headline = "%.3fs FASTER THAN YOUR BEST" % (previous - time)
	elif previous > 0.0 and time > previous:
		headline = "%.3fs BEHIND YOUR BEST" % (time - previous)
	elif previous > 0.0:
		headline = "MATCHED YOUR BEST"
	var gap := INF
	var next := "RACE YOUR GHOST / Can you find another 0.050s?"
	if previous > 0.0 and time >= previous:
		gap = time - previous + 1.0 / 120.0
		next = "RACE YOUR GHOST / %.3fs to a new personal best" % gap
	for entry: Dictionary in entries:
		if str(entry.get("username", "")).to_lower() == username.to_lower():
			continue
		var ticks := CampaignScores.completion_ticks(entry)
		var rival_gap := time - float(ticks - 1) / 120.0
		if ticks > 0 and ticks < world.ticks and rival_gap < gap:
			gap = rival_gap
			next = "BEAT @%s / %.3fs faster (cached top 10)" % [str(entry.username), gap]
	return {"headline": headline, "next": next}
