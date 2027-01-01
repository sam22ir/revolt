extends GutTest
## The folders in visuals/ (visuals/README.md): every figure can be drawn and fits the phone's memory, and every building's scene is in
## step with the pictures and the tap outlines the rest of the game uses.

const BATTLE: Array[String] = ["fighter", "marksman", "sapper", "champion", "legion", "officer"]

func _folders(path: String) -> Array:
	var out := []
	for entry in ResourceLoader.list_directory(path):
		if entry.ends_with("/"):
			out.append(entry.trim_suffix("/"))
	return out

func test_every_folder_is_a_figure_the_game_can_draw() -> void:
	var folders := _folders(FigureLibrary.ROOT)
	assert_gt(folders.size(), 9)
	for id: String in folders:
		assert_true(FigureLibrary.has(id), "%s: render it with `pnpm art:figure %s`" % [id, id])

func test_every_sheet_is_the_size_its_settings_say() -> void:
	for id: String in FigureLibrary.ids():
		for name: String in FigureLibrary.clips_of(id):
			var c := FigureLibrary.clip(id, name)
			var want: Vector2 = c["cell"] * Vector2((c["ways"] as Array).size(), int(c["frames"]))
			assert_eq(FigureLibrary.texture(id, name).get_size(), want, "%s/%s: figure.json changed since it was rendered" % [id, name])
			assert_true(want.x <= 4096.0 and want.y <= 4096.0, "%s/%s: too big for some phones" % [id, name])
			assert_true(Rect2(Vector2.ZERO, c["cell"]).has_point(c["foot"]), "%s/%s: the feet are in the cell" % [id, name])
			if name == "walk" and int(c["frames"]) > 1 and String(c["path"]).begins_with(FigureLibrary.ROOT):
				assert_gt(float(c["stride"]), 0.0, "%s walks somewhere" % id)

func test_the_figures_stay_in_the_memory_budget() -> void:
	var total := 0.0
	var battle := 0.0
	for id: String in FigureLibrary.ids():
		var mb := FigureLibrary.megabytes(id)
		assert_lte(mb, FigureLibrary.BUDGET_ONE_MB, "%s takes %.1f MB: fewer frames or directions" % [id, mb])
		if id in BATTLE:
			# Only the battle picture shows them, and it lets go of them when it closes.
			battle += mb
		elif String(FigureLibrary.clip(id, "")["path"]).begins_with(FigureLibrary.ROOT):
			total += mb
	gut.p("figures: %.1f MB, the battle's %.1f MB" % [total, battle])
	assert_lte(battle, FigureLibrary.BUDGET_BATTLE_MB, "the battle's")
	assert_lte(total, FigureLibrary.BUDGET_MB, "all together")

func test_a_missing_clip_or_direction_falls_back_instead_of_failing() -> void:
	assert_eq(FigureLibrary.clip_name("guard", "dance"), "walk")
	assert_eq(FigureLibrary.column([2, 5, 6], 5), 1)
	assert_eq(FigureLibrary.column([2, 5, 6], 4), 1, "the nearest")
	assert_eq(FigureLibrary.column([1, 6], 0), 0, "round the circle")
	assert_false(FigureLibrary.has("nobody"))
	assert_eq(FigureLibrary.talk_of("nobody"), "")

func test_a_walk_follows_the_distance_not_the_clock() -> void:
	var c := FigureLibrary.clip("pack", "walk")
	var stride := float(c["stride"])
	assert_eq(FigureLibrary.frame_walked("pack", 0.0), 0)
	assert_eq(FigureLibrary.frame_walked("pack", stride * 0.51), int(c["frames"]) / 2)
	assert_eq(FigureLibrary.frame_walked("pack", stride * 7.0 + 0.01), 0, "every cycle is the same")
	assert_between(FigureLibrary.frame_walked("pack", -3.0), 0, int(c["frames"]) - 1, "a clock that steps back")

func test_everyone_who_talks_has_lines() -> void:
	for id: String in FigureLibrary.ids():
		var pool := FigureLibrary.talk_of(id)
		if pool != "":
			assert_true(CampTalk.COUNT.has(pool), "%s says '%s'" % [id, pool])

func test_every_look_has_a_scene_that_matches_its_picture() -> void:
	for id: String in CampLayout.BUILDINGS:
		for look in range(1, 5):
			var path := "res://visuals/buildings/%s/look_%d.tscn" % [id, look]
			assert_true(ResourceLoader.exists(path), path)
			var visual := (load(path) as PackedScene).instantiate() as BuildingVisual
			add_child_autofree(visual)
			assert_eq(visual.body().texture, CampArt.body(id, look), path)
			var rect := CampArt.body_rect(id, look)
			assert_almost_eq(visual.body().position + CampArt.base(id, look)[1], rect.position, Vector2.ONE * 0.1, "%s: the tap outline follows the data, so the picture stays where it is" % path)
			assert_lte(visual.sways.size(), BuildingVisual.MAX_SWAYS, path)
			visual.tick(1000)

func test_the_flag_waves_and_the_hearth_goes_out() -> void:
	var hq := (load("res://visuals/buildings/hq/look_1.tscn") as PackedScene).instantiate() as BuildingVisual
	add_child_autofree(hq)
	var flag := hq.get_node("Flag") as FlagPart
	var seen := {}
	for t in range(0, 1200, 50):
		hq.tick(t)
		seen[flag.frame] = true
	assert_eq(seen.size(), flag.hframes)
	var farm := (load("res://visuals/buildings/farm/look_1.tscn") as PackedScene).instantiate() as BuildingVisual
	add_child_autofree(farm)
	farm.tick(0, false)
	assert_false((farm.get_node("Smoke") as SmokePart).visible)
	farm.tick(0, true)
	assert_true((farm.get_node("Smoke") as SmokePart).visible)

func test_smoke_rises_fades_and_starts_again() -> void:
	var young := SmokePart.puff(0, 0)
	var old := SmokePart.puff(0, 5400)
	assert_lt(old["at"].y, -40.0, "it has risen")
	assert_gt(old["radius"], young["radius"], "it has swelled")
	assert_lt(old["alpha"], SmokePart.COLOR.a * 0.2, "it has faded")
	assert_almost_eq(float(SmokePart.puff(0, 6000)["alpha"]), 0.0, 0.001, "and starts again")
