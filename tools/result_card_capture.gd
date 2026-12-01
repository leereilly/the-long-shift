extends SceneTree

# Renders sample share cards through the same in-game path as SAVE SHARE CARD.
# godot --path . --rendering-method gl_compatibility --script res://tools/result_card_capture.gd -- OUTPUT_DIR

func _initialize() -> void:
	_run.call_deferred()

func _fail(message: String) -> void:
	push_error("RESULT CARD CAPTURE: " + message)
	quit(1)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_fail("Pass one output directory after --.")
		return
	if DisplayServer.get_name() == "headless":
		_fail("Share cards require a real graphical renderer.")
		return
	var output := args[0]
	var host := Node.new()
	root.add_child(host)
	var levels := Campaign.all()
	var flight := FlightWorld.new()
	flight.reset(levels[6], false, false, 1982)
	flight.ticks = roundi(41.275 * 120.0)
	var endless := FlightWorld.new()
	endless.reset(Campaign.endless_level(), false, true, 1982)
	endless.elapsed = 96.42
	endless.points = 18420.0
	ResultCard.output_dir = output
	# The flight card shows a sample avatar; the endless card shows the no-avatar initials fallback.
	for card: Dictionary in [ResultCard.details(flight, false, 6, "octocat", _sample_avatar()),
			ResultCard.details(endless, true, 0, "octocat")]:
		var image: Image = await ResultCard.render(host, card)
		if image == null or image.get_size() != ResultCard.SIZE:
			_fail("Card did not render at 1200x630.")
			return
		var message := ResultCard.save(image, str(card.filename))
		if not message.begins_with("Share card saved: "):
			_fail(message)
			return
		print("RESULT_CARD_OK " + str(card.filename))
	quit()

# A deterministic GitHub-style identicon, so samples need no network or third-party art.
func _sample_avatar() -> Texture2D:
	var image := Image.create(96, 96, false, Image.FORMAT_RGB8)
	image.fill(Color("#f0e6d6"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 583231
	for y in range(5):
		for x in range(3):
			if rng.randf() < 0.55:
				for column: int in [x, 4 - x]:
					image.fill_rect(Rect2i(8 + column * 16, 8 + y * 16, 16, 16), Color("#c0392b"))
	return ImageTexture.create_from_image(image)
