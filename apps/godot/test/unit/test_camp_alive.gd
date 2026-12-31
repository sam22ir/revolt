extends GutTest
## What moves in the camp by itself, what each upgrade adds, the rain and each land's own flag (31 Dec 2026).

const NOW := 1_793_800_000_000
const LANDS: Array[String] = ["algeria", "vietnam", "island"]

func after_each() -> void:
	CampArt.use_land(LandLook.FIRST)

func test_every_upgrade_shows_something_new() -> void:
	for land in LANDS:
		CampArt.use_land(land)
		for id in CampLayout.BUILDINGS:
			assert_eq(CampArt.grown(id, 1)["pieces"], [], "%s of %s is plain at first" % [id, land])
			for level in range(2, 11):
				var pieces: Array = CampArt.grown(id, level)["pieces"]
				for p: Dictionary in pieces:
					assert_true(load(p["picture"]) is Texture2D, p["picture"])
					assert_true(Rect2(Vector2.ZERO, CampLayout.WORLD).grow(1.0).encloses(p["rect"]), "%s of %s, level %d lies in the camp" % [id, land, level])
				if CampArt.look_for(level) == CampArt.look_for(level - 1):
					assert_gt(pieces.size(), CampArt.grown(id, level - 1)["pieces"].size(), "%s of %s has something new at level %d" % [id, land, level])
				else:
					assert_gte(pieces.size(), mini(level - 2, 1), "%s of %s keeps what it had at level %d" % [id, land, level])

func test_the_picture_shows_the_gains_of_the_level() -> void:
	var picture := CampPicture.new()
	add_child_autofree(picture)
	picture.build()
	var levels := {}
	for id in CampLayout.BUILDINGS:
		levels[id] = 1
	picture.set_state(levels, [], NOW, {})
	var gains := func() -> int: return picture.find_child("hero_hall", true, false).get_node("Gains").get_child_count()
	assert_eq(gains.call(), 0)
	levels["hero_hall"] = 2
	picture.set_state(levels, [], NOW, {})
	assert_eq(gains.call(), 1, "the same look, and yet something new")

func test_a_lantern_under_a_roof_is_dark_and_a_gained_lamp_shines() -> void:
	var levels := {}
	for id in CampLayout.BUILDINGS:
		levels[id] = 10
	var bare := CampLight.lamps({}, {"built": []}).size()
	assert_eq(bare, CampPlaces.spots("lanterns").size(), "nothing stands: every lantern shines")
	for land in LANDS:
		CampArt.use_land(land)
		var lamps := CampLight.lamps(levels, {"built": CampLayout.BUILDINGS})
		for lamp: Array in lamps:
			if not CampPlaces.spots("lanterns").has(lamp[0]):
				continue
			for id in CampLayout.BUILDINGS:
				assert_false(Geometry2D.is_point_in_polygon(lamp[0], CampArt.outline(id, 4)), "%s of %s covers the lantern at %s" % [id, land, lamp[0]])
		assert_gt((CampArt.grown("hq", 10)["lamps"] as PackedVector2Array).size(), 0)

func test_the_boat_under_way_keeps_to_the_water() -> void:
	for land: String in CampScenery.FERRY:
		CampArt.use_land(land)
		var mask := CampArt.water().get_image()
		if mask.is_compressed():
			mask.decompress()
		var seen := 0
		var before := {}
		for s in range(0, 600):
			var f := CampScenery.ferry(NOW + s * 500, land)
			if not f.is_empty():
				seen += 1
				var at: Vector2 = f["at"]
				if Rect2(Vector2.ZERO, CampLayout.WORLD).grow(-6.0).has_point(at):
					var wet := false
					for dx in range(-5, 6, 5):
						for dy in range(-5, 6, 5):
							wet = wet or mask.get_pixelv(Vector2i(at) + Vector2i(dx, dy)).r > 0.3
					assert_true(wet, "%s: the boat at %s is on the water" % [land, at])
				if not before.is_empty():
					assert_lt((before["at"] as Vector2).distance_to(at), 12.0, "it does not jump")
			before = f
		assert_gt(seen, 100)
		assert_lt(seen, 600, "sometimes it is away")

func test_the_mill_turns_as_a_wheel_seen_from_above() -> void:
	assert_true(CampScenery.turned(0.0).is_equal_approx(Transform2D.IDENTITY))
	var quarter := CampScenery.turned(PI / 2.0) * Vector2(100, 0)
	assert_almost_eq(quarter.y, 100.0 * CampScenery.UPRIGHT, 0.01, "upright it is as much shorter as everything upright is")
	CampArt.use_land("island")
	assert_false(CampArt.mill().is_empty())
	CampArt.use_land("algeria")
	assert_true(CampArt.mill().is_empty())
	assert_eq(CampArt.boats(), [])

func test_birds_fly_by_day_and_not_in_the_rain() -> void:
	var most := 0
	for i in 60:
		most = maxi(most, CampScenery.birds(NOW + i * 9000, "island").size())
	assert_between(most, 3, 7)
	for i in 60:
		assert_eq(CampScenery.birds(NOW + i * 9000, "island", 1.0), [])
		assert_eq(CampScenery.birds(NOW + i * 9000, "island", 0.0, 1.0), [])

func test_it_rains_sometimes_more_by_the_river_than_in_the_mountains() -> void:
	var wet := {}
	for land in LANDS:
		wet[land] = 0
		for i in 6000:
			var r := CampWeather.rain(NOW + i * 20_000, land)
			assert_between(r, 0.0, 1.0)
			wet[land] += 1 if r > 0.5 else 0
	assert_gt(wet["algeria"], 0)
	assert_gt(wet["vietnam"], wet["algeria"])
	assert_lt(float(wet["vietnam"]) / 6000.0, 0.25, "mostly dry, everywhere")
	assert_eq(CampWeather.rain(NOW, "vietnam"), CampWeather.rain(NOW, "vietnam"))

func test_the_rain_is_heard_and_the_birds_hush() -> void:
	var view := {"centre": Vector2(400, 400), "zoom": 1.0}
	assert_eq(SoundModel.beds(view, {})["rain"], 0.0)
	var wet := SoundModel.beds(view, {"rain": 1.0})
	assert_gt(wet["rain"], 0.5)
	assert_eq(wet["birds"], 0.0)

func test_each_land_flies_its_own_flag() -> void:
	var seen := {}
	for land in LANDS:
		CampArt.use_land(land)
		var visual := CampPicture._building("hq", 1)
		for part in visual.get_children():
			if part is FlagPart:
				seen[(part as FlagPart).texture.resource_path] = land
		visual.free()
	assert_eq(seen.size(), 3)

func test_the_mill_stands_clear_of_the_hill_and_the_farm() -> void:
	CampArt.use_land("island")
	var hub: Vector2 = CampArt.mill()["hub"]
	# The hill's slope ends left of here on the level the mill stands on (camp_plan_isla.py).
	assert_gt(hub.x, 527.0)
	for look in [1, 2, 3, 4]:
		assert_false(Geometry2D.is_point_in_polygon(hub, CampArt.outline("farm", look)))
