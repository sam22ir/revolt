extends GutTest
## MapFight: the few seconds of a fight on the world map.

func _cast(since: float, won: int, side := 1.0) -> Array:
	return MapFight.cast(since, side, 58.0, 48.0, 5, 4, won)

func _of(all: Array, ours: bool) -> Array:
	return all.filter(func(f: Dictionary) -> bool: return f["ours"] == ours)

func test_every_moment_can_be_drawn() -> void:
	for won: int in [-1, 0, 1]:
		var t := 0.0
		while t <= MarchesModel.FIGHT_MS:
			for f: Dictionary in _cast(t, won):
				assert_has(FigureLibrary.clips_of("raider" if f["ours"] else "sentry"), f["clip"])
				assert_true((f["at"] as Vector2).is_finite())
				assert_between(float(f["alpha"]), 0.0, 1.0)
			t += 190.0

func test_the_two_sides_face_each_other_from_wherever_ours_came() -> void:
	for side: float in [1.0, -1.0]:
		var all := _cast(2000.0, -1, side)
		for f: Dictionary in _of(all, true):
			assert_gt((f["at"] as Vector2).x * side, 48.0, "outside the post")
			assert_eq(f["flip"], side > 0.0, "ours look at the target")
		for f: Dictionary in _of(all, false):
			assert_eq(f["flip"], side < 0.0)

func test_it_goes_on_until_it_is_known_who_won() -> void:
	for f: Dictionary in _cast(MapFight.DECIDED + 1500.0, -1):
		assert_ne(f["clip"], "cheer")
		assert_ne(f["clip"], "fall")
	assert_true(_of(_cast(MapFight.DECIDED + 1200.0, 1), true).all(func(f: Dictionary) -> bool: return f["clip"] == "cheer"))
	assert_true(_of(_cast(MapFight.DECIDED + 600.0, 1), false).all(func(f: Dictionary) -> bool: return f["clip"] == "fall"))
	assert_true(_of(_cast(MapFight.DECIDED + 1200.0, 0), false).all(func(f: Dictionary) -> bool: return f["clip"] == "cheer"))
	assert_true(_of(_cast(MapFight.DECIDED + 1200.0, 0), true).any(func(f: Dictionary) -> bool: return f["clip"] == "walk"), "ours fall back")

func test_a_post_falls_only_when_it_is_decided() -> void:
	assert_eq(MapFight.post(0.0), 1.0)
	assert_eq(MapFight.post(MapFight.DECIDED), 1.0)
	assert_eq(MapFight.post(MarchesModel.FIGHT_MS), 0.0)

func test_more_troops_more_figures() -> void:
	assert_eq(MapFight.figures(1), 3)
	assert_gt(MapFight.figures(100), MapFight.figures(20))
	assert_eq(MapFight.figures(100000), MapFight.MOST)
