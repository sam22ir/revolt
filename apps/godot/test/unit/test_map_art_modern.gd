extends GutTest
## The modern map pieces (militia patrol, convoy, outpost, fortified line and the player's base): used only in the modern era, and each has its picture and size.

func after_each() -> void:
	CampArt.use_era("liberation")

func test_liberation_keeps_the_camp_pieces() -> void:
	CampArt.use_era("liberation")
	assert_eq(MapArt.npc_piece("patrol"), "patrol")
	assert_eq(MapArt.npc_piece("convoy"), "convoy")

func test_modern_uses_the_militia_pieces_where_they_exist() -> void:
	CampArt.use_era("modern")
	assert_eq(MapArt.npc_piece("patrol"), "patrol_modern")
	assert_eq(MapArt.npc_piece("convoy"), "convoy_modern")
	assert_eq(MapArt.npc_piece("outpost"), "outpost_modern")
	assert_eq(MapArt.npc_piece("fortified_line"), "fortified_line_modern")
	assert_eq(MapArt.npc_piece("base"), "base_modern")

func test_modern_repaints_villages_sites_and_alliance_pieces() -> void:
	CampArt.use_era("liberation")
	assert_eq(MapArt.era_piece("village_smiths"), "village_smiths")
	assert_eq(MapArt.site("farmland", 2), "farmland_2")
	CampArt.use_era("modern")
	assert_eq(MapArt.era_piece("alliance_hq"), "alliance_hq_modern")
	assert_eq(MapArt.era_piece("frontier_tower"), "frontier_tower_modern")
	for kind: String in ["healers", "messengers", "shepherds", "smiths", "weavers"]:
		assert_eq(MapArt.era_piece("village_" + kind), "village_%s_modern" % kind)
	for level in [1, 2, 3]:
		assert_eq(MapArt.site("farmland", level), "farmland_%d_modern" % level)
		assert_eq(MapArt.site("quarry", level), "quarry_%d_modern" % level)

func test_each_modern_piece_has_a_picture_and_a_centre_inside_it() -> void:
	for kind: String in ["patrol_modern", "convoy_modern", "outpost_modern", "fortified_line_modern", "base_modern", "alliance_hq_modern", "frontier_tower_modern", "village_smiths_modern", "farmland_3_modern", "quarry_3_modern"]:
		assert_true(MapArt.has(kind), kind)
		assert_not_null(MapArt.texture(kind), kind)
		var r := MapArt.rect(kind, Vector2.ZERO)
		assert_true(r.has_point(Vector2.ZERO) or Rect2(r.position, r.size).grow(1.0).has_point(Vector2.ZERO), kind)
