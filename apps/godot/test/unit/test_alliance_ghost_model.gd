extends GutTest
## AllianceGhostModel: the placement ghost's validity (the spot rules), its default tile (the valid tile nearest the HQ), the snap of a
## release, the tint and the refusal's locale key.

func _territory() -> Dictionary:
	var out := {}
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			out[AllianceSpotModel.key(10 + dx, 10 + dy)] = true
	return out

func _valid() -> Array[Vector2i]:
	return AllianceSpotModel.valid_tiles(40, _territory(), {"12,10": true})

func test_the_ghost_is_valid_inside_the_territory_and_refused_with_a_reason() -> void:
	var t := _territory()
	var blocked := {"12,10": true}
	assert_true(AllianceGhostModel.valid(Vector2i(10, 10), 40, t, blocked))
	assert_eq(AllianceGhostModel.reason(Vector2i(12, 10), 40, t, blocked), "tile_taken")
	assert_eq(AllianceGhostModel.reason(Vector2i(30, 30), 40, t, blocked), "not_connected")
	assert_eq(AllianceGhostModel.reason(Vector2i(-1, 0), 40, t, blocked), "off_map")
	assert_false(AllianceGhostModel.valid(AllianceGhostModel.NO_TILE, 40, t, blocked), "no tile is never valid")

func test_the_default_tile_is_the_valid_tile_nearest_the_hq() -> void:
	assert_eq(AllianceGhostModel.default_tile(Vector2i(10, 10), _valid()), Vector2i(10, 10), "the HQ's own tile is valid")
	assert_eq(AllianceGhostModel.default_tile(Vector2i(20, 10), _valid()), Vector2i(13, 10), "nearest valid to the east")
	assert_eq(AllianceGhostModel.default_tile(Vector2i(0, 0), [] as Array[Vector2i]), AllianceGhostModel.NO_TILE, "no valid tile")

func test_a_release_snaps_to_the_nearest_valid_tile() -> void:
	var valid := _valid()
	assert_eq(AllianceGhostModel.snap(Vector2i(13, 10), valid), Vector2i(13, 10), "a valid tile stays")
	var snapped := AllianceGhostModel.snap(Vector2i(12, 10), valid)
	assert_true(valid.has(snapped), "a blocked tile snaps onto a valid one")
	assert_eq(AllianceGhostModel.snap(Vector2i(12, 10), [] as Array[Vector2i]), AllianceGhostModel.NO_TILE)

func test_the_tint_is_green_when_valid_and_red_when_refused() -> void:
	var ok := AllianceGhostModel.tint(true)
	var bad := AllianceGhostModel.tint(false)
	assert_gt(ok.g, ok.r, "green")
	assert_gt(bad.r, bad.g, "red")

func test_the_reason_key_is_empty_when_valid_and_a_locale_key_otherwise() -> void:
	assert_eq(AllianceGhostModel.reason_key(""), "")
	assert_eq(AllianceGhostModel.reason_key("tile_taken"), "alliance.buildings.spotReason.tile_taken")
	assert_eq(AllianceGhostModel.reason_key("not_connected"), "alliance.buildings.spotReason.not_connected")
