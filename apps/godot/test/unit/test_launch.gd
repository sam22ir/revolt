extends GutTest
## The start: how the bar fills, what a failure is called, and the land a new player chooses or goes back from.

func test_the_bar_slows_down_before_the_end_of_its_stage() -> void:
	var v := 0.0
	var last := 1.0
	for i in 200:
		var next := LaunchProgress.step(v, "game", 0.1)
		assert_between(next, v, LaunchProgress.ENDS["game"])
		assert_lte(next - v, last + 0.0001)
		last = next - v
		v = next
	assert_gt(v, LaunchProgress.ENDS["game"] * 0.99)
	assert_gt(LaunchProgress.step(v, "server", 0.5), v)
	assert_eq(LaunchProgress.step(0.9, "game", 1.0), 0.9, "never back")

func test_frames_of_any_length_get_as_far() -> void:
	var small := 0.0
	for i in 20:
		small = LaunchProgress.step(small, "server", 0.05)
	assert_almost_eq(small, LaunchProgress.step(0.0, "server", 1.0), 0.0001)

func test_failures_have_their_own_words() -> void:
	assert_eq([0, 429, 500, 503, 404].map(func(s: int) -> String: return LaunchTrouble.kind(s)), ["offline", "crowded", "server", "server", "refused"])
	assert_eq(LaunchTrouble.code({"result": 2, "status": 0}), "2-0")

func test_the_land_is_answered_or_gone_back_from() -> void:
	var c: LandChoice = add_child_autofree(LandChoice.new())
	c.open(["algeria", "vietnam"])
	watch_signals(c)
	c.pick("vietnam")
	c.begin_button().pressed.emit()
	assert_signal_emitted_with_parameters(c, "answered", ["vietnam"])
	c.back_button().pressed.emit()
	assert_signal_emitted_with_parameters(c, "answered", [null])

func test_the_first_scene_is_the_small_one() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/start.tscn")
	# What it needs must stay light: none of the game's screens may hang on it, or the phone stands frozen again.
	for file: String in DirAccess.get_files_at("res://scripts/launch"):
		if file.ends_with(".gd"):
			for heavy: String in ["SettingsPage", "WorldMap", "BaseScreen", "Session.new", "preload("]:
				assert_false(FileAccess.get_file_as_string("res://scripts/launch/" + file).contains(heavy), "%s in %s" % [heavy, file])
