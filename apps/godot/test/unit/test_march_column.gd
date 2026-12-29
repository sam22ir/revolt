extends GutTest
## The marching column on the world map: who walks and rolls in it, how big each is, the ash-red tint of an enemy column in the
## modern era, and which sheet row a heading picks.

func test_a_band_grows_with_its_troops_and_the_leader_always_walks_ahead() -> void:
	assert_eq(MarchMarkers.figures_for(5), 3)
	assert_gt(MarchMarkers.figures_for(100), MarchMarkers.figures_for(30))
	assert_eq(MarchMarkers.figures_for(5000), MarchMarkers.MAX_FIGURES)
	assert_eq(MarchMarkers.COLUMN_JOINS.size(), MarchMarkers.MAX_FIGURES, "a place in the column for everyone")
	assert_eq(MarchMarkers.COLUMN_JOINS[0], "lead")
	for name: String in MarchMarkers.COLUMN_JOINS:
		var slot: Array = MarchMarkers.COLUMN_SLOTS[name]
		assert_true(name == "lead" or float(slot[1]) > 0.0, "%s walks behind the leader" % name)
		assert_eq((FigureLibrary.clip(slot[0], "walk")["ways"] as Array).size(), FigureLibrary.WAYS, name)

func test_a_march_leaves_by_the_camps_gate_and_goes_round_its_wall() -> void:
	var camp := Vector2i(10, 10)
	var wall := Rect2(10.2, 10.2, 1.6, 1.6)
	for to: Vector2 in [Vector2(30, 12), Vector2(12, 30), Vector2(2, 3), Vector2(3, 2), Vector2(30, 2), Vector2(2, 30)]:
		var straight := PackedVector2Array()
		for i in 41:
			straight.append(Vector2(10.5, 10.5).lerp(to, i / 40.0))
		var path := MarchMarkers.from_gate(straight, camp)
		assert_almost_eq(path[0], Vector2(12.12, 12.12), Vector2(0.01, 0.01), "from the gate, to %s" % to)
		assert_eq(path[path.size() - 1], to)
		for i in path.size() - 1:
			for u in 5:
				assert_false(wall.has_point(path[i].lerp(path[i + 1], u / 4.0)), "outside the wall, to %s" % to)

func test_a_modern_column_carries_its_troops() -> void:
	var walkers := MarchColumn.walkers({"infantry": 10, "sniper": 10, "tank": 1, "truck": 1}, 4)
	var kinds := walkers.map(func(w: Array) -> String: return w[0])
	assert_eq(kinds.count("tank"), 1, "one tank leads the column")
	assert_eq(kinds.count("truck"), 1, "the logistics truck trails it")
	assert_eq(kinds.count("sniper"), 2, "snipers and infantry alternate")
	assert_eq(kinds.count("infantry"), 2)
	assert_eq(kinds[0], "tank", "the tank is drawn first, at the front")
	assert_eq(kinds[kinds.size() - 1], "truck", "and the truck last")

func test_a_modern_column_of_only_snipers_or_unknown_troops() -> void:
	var snipers := MarchColumn.walkers({"sniper": 5}, 2)
	assert_eq(snipers.map(func(w: Array) -> String: return w[0]), ["sniper", "sniper"])
	var unknown := MarchColumn.walkers({}, 2)
	assert_eq(unknown.map(func(w: Array) -> String: return w[0]), ["infantry", "infantry"], "no troops known: infantry")

func test_a_modern_column_walks_no_more_than_four() -> void:
	var walkers := MarchColumn.walkers({"infantry": 500}, 99)
	assert_eq(walkers.size(), MarchColumn.MAX_WALKERS)

func test_vehicles_are_bigger_and_have_one_row() -> void:
	assert_gt(MarchColumn.size_of("tank"), MarchColumn.size_of("infantry"))
	assert_gt(MarchColumn.size_of("truck"), MarchColumn.size_of("tank"), "the truck is the longest")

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

func test_every_kind_a_column_can_hold_has_a_walk_in_eight_directions() -> void:
	for kind: String in MarchColumn.MODERN_KINDS + ["mule", "pack", "guard"]:
		assert_true(FigureLibrary.has(kind), "%s is in the library" % kind)
		var clip := FigureLibrary.clip(kind, "walk")
		assert_eq((clip["ways"] as Array).size(), FigureLibrary.WAYS, "%s: eight directions" % kind)
		assert_eq(int(clip["frames"]) == 1, MarchColumn.VEHICLES.has(kind), "%s: a vehicle does not step" % kind)
