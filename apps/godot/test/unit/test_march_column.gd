extends GutTest
## The marching column on the world map: who walks and rolls in it, how big each is, the ash-red tint of an enemy column in the
## modern era, and which sheet row a heading picks.

func test_the_colonial_column_is_unchanged() -> void:
	var troops := {"infantry": 30}
	assert_eq(MarchColumn.walkers(troops, 2, false), MarchMarkers.column_for(2), "the porters and mules")
	assert_eq(MarchColumn.walkers({}, 4, false), MarchMarkers.column_for(4))

func test_a_modern_column_carries_its_troops() -> void:
	var walkers := MarchColumn.walkers({"infantry": 10, "sniper": 10, "tank": 1, "truck": 1}, 4, true)
	var kinds := walkers.map(func(w: Array) -> String: return w[0])
	assert_eq(kinds.count("tank"), 1, "one tank leads the column")
	assert_eq(kinds.count("truck"), 1, "the logistics truck trails it")
	assert_eq(kinds.count("sniper"), 2, "snipers and infantry alternate")
	assert_eq(kinds.count("infantry"), 2)
	assert_eq(kinds[0], "tank", "the tank is drawn first, at the front")
	assert_eq(kinds[kinds.size() - 1], "truck", "and the truck last")

func test_a_modern_column_of_only_snipers_or_unknown_troops() -> void:
	var snipers := MarchColumn.walkers({"sniper": 5}, 2, true)
	assert_eq(snipers.map(func(w: Array) -> String: return w[0]), ["sniper", "sniper"])
	var unknown := MarchColumn.walkers({}, 2, true)
	assert_eq(unknown.map(func(w: Array) -> String: return w[0]), ["infantry", "infantry"], "no troops known: infantry")

func test_a_modern_column_walks_no_more_than_four() -> void:
	var walkers := MarchColumn.walkers({"infantry": 500}, 99, true)
	assert_eq(walkers.size(), MarchColumn.MAX_WALKERS)

func test_vehicles_are_bigger_and_have_one_row() -> void:
	assert_gt(MarchColumn.size_of("tank"), MarchColumn.size_of("infantry"))
	assert_gt(MarchColumn.size_of("truck"), MarchColumn.size_of("tank"), "the truck is the longest")
	assert_eq(MarchColumn.frame_for("tank", 4), 0, "a vehicle does not step")
	assert_eq(MarchColumn.frame_for("truck", 5), 0)
	assert_eq(MarchColumn.frame_for("infantry", 4), 4, "walkers keep their step")

func test_an_enemy_column_is_ash_red_in_the_modern_era_only() -> void:
	assert_eq(MarchColumn.tint(false, true), MarchColumn.ASH_RED, "enemy, modern")
	assert_eq(MarchColumn.tint(true, true), Color.WHITE, "ours stay as painted")
	assert_eq(MarchColumn.tint(false, false), Color.WHITE, "colonial enemies keep their colours")
	assert_lt(MarchColumn.ASH_RED.g, 1.0, "the wash takes the green out")

func test_a_heading_picks_the_sheet_row_it_faces() -> void:
	assert_eq(MarchColumn.way_for(Vector2(1, 0)), 0, "right")
	assert_eq(MarchColumn.way_for(Vector2(0, -1)), 2, "away")
	assert_eq(MarchColumn.way_for(Vector2(-1, 0)), 4, "left")
	assert_eq(MarchColumn.way_for(Vector2(0, 1)), 6, "towards the viewer")

func test_every_modern_sheet_loads_with_eight_directions() -> void:
	for kind: String in MarchColumn.MODERN_KINDS:
		var tex := CampLife.sheet(kind)
		assert_not_null(tex, "%s has a sheet" % kind)
		if tex == null:
			continue
		assert_eq(int(tex.get_width()), int(CampLife.CELL.x) * CampLife.WAYS, "%s: eight columns" % kind)
		var rows := int(tex.get_height()) / int(CampLife.CELL.y)
		var want := 1 if MarchColumn.VEHICLES.has(kind) else CampLife.STEPS
		assert_eq(rows, want, "%s: rows" % kind)
