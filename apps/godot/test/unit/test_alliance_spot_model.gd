extends GutTest
## AllianceSpotModel: the spot rules as the server states them (golden fixtures, spot_checks) and the tiles the map lights up.

func _square(cx: int, cy: int, r: int) -> Dictionary:
	var out := {}
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r:
				out[AllianceSpotModel.key(cx + dx, cy + dy)] = true
	return out

func test_spot_checks_match_the_rules_fixtures() -> void:
	var parsed := JSON.new()
	assert_eq(parsed.parse(FileAccess.get_file_as_string("res://data/alliance-fixtures.json")), OK)
	var cases: Array = parsed.data["spot_checks"]
	assert_eq(cases.size(), 9)
	for c: Dictionary in cases:
		var territory := {}
		for t: Array in c["territory"]:
			territory[AllianceSpotModel.key(int(t[0]), int(t[1]))] = true
		var blocked := {}
		for t: Array in c["blocked"]:
			blocked[AllianceSpotModel.key(int(t[0]), int(t[1]))] = true
		var got := AllianceSpotModel.check(int(c["x"]), int(c["y"]), int(c["size"]), territory, blocked)
		assert_eq(got, String(c["reason"]), "spot %s,%s" % [c["x"], c["y"]])

func test_a_tile_touching_the_territory_diagonally_is_connected() -> void:
	var territory := _square(10, 10, 2)
	assert_eq(AllianceSpotModel.check(13, 11, 192, territory, {}), "", "a diagonal neighbour of the disc counts")
	assert_eq(AllianceSpotModel.check(13, 13, 192, territory, {}), "not_connected", "two tiles off the disc's edge does not")
	assert_eq(AllianceSpotModel.check(14, 10, 192, territory, {}), "not_connected")

func test_valid_tiles_are_the_connected_free_tiles_on_the_map() -> void:
	var territory := _square(1, 1, 1)
	var valid := AllianceSpotModel.valid_tiles(3, territory, {AllianceSpotModel.key(2, 2): true})
	# Territory 3x3 corner-anchored on a 3x3 map: the disc of radius 1 is a plus shape, its corners are off-disc tiles.
	assert_false(valid.has(Vector2i(2, 2)), "a blocked tile is never valid")
	assert_false(valid.has(Vector2i(3, 1)), "off the map is never valid")
	assert_true(valid.has(Vector2i(0, 0)), "a corner tile next to the territory is valid")
	assert_eq(valid[0], Vector2i(0, 0), "sorted by row then column")

func test_blocked_set_holds_hqs_npcs_bases_and_own_builds() -> void:
	var snap := {
		"hqs": [{"x": 4, "y": 4, "mine": true}],
		"npcs": [{"x": 9, "y": 9}],
		"bases": [{"x": 20, "y": 20}],
		"sites": [],
	}
	var blocked := AllianceSpotModel.blocked_set(snap, [{"x": 30, "y": 30}])
	assert_true(blocked.has("4,4"))
	assert_true(blocked.has("9,9"))
	assert_true(blocked.has("21,21"), "a base covers its 2 by 2 square")
	assert_true(blocked.has("30,30"))
	assert_true(blocked.has("6,6"), "a hall stands on three by three squares and leaves room round them")
	assert_false(blocked.has("7,7"))
	assert_true(blocked.has("32,32"), "a building stands on two by two and leaves room round them")
	assert_false(blocked.has("33,33"))
	assert_false(AllianceSpotModel.blocked_set({}, [{"building": "lantern_1", "x": 30, "y": 30}], "academy").has("32,32"), "a lantern takes one")
	var far := AllianceSpotModel.blocked_set({"allied": [{"building": "academy", "x": 50, "y": 50, "level": 1, "tag": "FAR", "mine": false}, {"building": "academy", "x": 70, "y": 70, "level": 1, "tag": "US", "mine": true}]}, [])
	assert_true(far.has("51,51"), "another alliance's building")
	assert_false(far.has("70,70"), "one's own comes with the alliance's view")

func test_every_square_of_a_building_is_checked() -> void:
	var territory := _square(10, 10, 2)
	assert_eq(AllianceSpotModel.check(9, 9, 192, territory, {}, 2), "")
	assert_eq(AllianceSpotModel.check(9, 9, 192, territory, {"10,10": true}, 2), "tile_taken", "the last of its squares is taken")
	assert_eq(AllianceSpotModel.check(13, 10, 192, territory, {}, 1), "")
	assert_eq(AllianceSpotModel.check(13, 10, 192, territory, {}, 2), "not_connected", "its far side leaves the ground")
	var valid := AllianceSpotModel.valid_tiles(192, territory, {}, 2)
	assert_true(valid.has(Vector2i(7, 9)), "a corner outside, and its squares touch")
	assert_true(AllianceSpotModel.lit_squares(valid, 2).has(Vector2i(8, 10)))
