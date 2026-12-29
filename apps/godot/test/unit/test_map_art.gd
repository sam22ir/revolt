extends GutTest
## The map's pieces: every post, site and camp has a picture that loads and stands round its footprint.

func _names() -> Array:
	var out: Array = ["alliance_hq", "fortress", "fortress_free"]
	for kind: String in ["patrol", "convoy", "outpost", "garrison"]:
		for size in range(1, 4):
			out.append("%s_%d" % [kind, size])
	for look in range(1, 5):
		out.append(MapArt.camp_piece(look))
	for sight: Array in Sights.INLAND + Sights.COASTAL:
		out.append("sight_" + String(sight[0]))
	for kind: String in ["farmland", "quarry"]:
		for level in range(1, 4):
			out.append(MapArt.site(kind, level))
	return out

func test_every_piece_loads_at_the_size_its_data_says() -> void:
	for name: String in _names():
		assert_true(MapArt.has(name), name)
		var rect := MapArt.rect(name, Vector2(1000, 500))
		assert_almost_eq(MapArt.texture(name).get_size().aspect(), rect.size.aspect(), 0.01, name)
		assert_true(rect.has_point(Vector2(1000, 500)), "%s is round its centre" % name)

func test_every_post_the_rules_know_has_a_picture() -> void:
	for row: Dictionary in Balance.data()["npcLevels"]:
		assert_true(MapArt.has(MapArt.npc_piece(row["kind"], int(row["level"]))), "%s %d" % [row["kind"], int(row["level"])])

func test_a_stronger_post_is_a_larger_picture() -> void:
	for kind: String in ["patrol", "convoy", "outpost", "garrison"]:
		var wide := [5, 10, 15].map(func(level: int) -> float: return MapArt.rect(MapArt.npc_piece(kind, level), Vector2.ZERO).size.x)
		assert_lt(wide[0], wide[1], kind)
		assert_lt(wide[1], wide[2], kind)
	var boss := MapArt.rect(MapArt.npc_piece("garrison", 15), Vector2.ZERO).size.x
	for name: String in _names():
		if name != "garrison_3" and not name.begins_with("sight_") and not name.begins_with("fortress"):
			assert_lt(MapArt.rect(name, Vector2.ZERO).size.x, boss, "%s is smaller than the last fort" % name)

func test_a_camp_grows_with_its_command_post_as_the_rules_say() -> void:
	assert_eq([0, 3, 4, 6, 7, 9, 10].map(MapArt.look_of), [1, 1, 2, 2, 3, 3, 4])
	assert_eq(MapArt.camp_piece(9), "base_4")

func test_an_odd_site_level_still_has_a_picture() -> void:
	assert_eq(MapArt.site("quarry", 0), "quarry_1")
	assert_eq(MapArt.site("quarry", 9), "quarry_3")
	assert_false(MapArt.has("nothing"))
