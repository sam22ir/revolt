extends GutTest
## MapGround: everything on the map stands on real squares, the same ones the server keeps free, and is drawn to fit them.

func test_the_tile_that_names_a_place_and_its_squares() -> void:
	var at := Vector2i(10, 20)
	assert_eq([1, 2, 3, 4, 5].map(func(n: int) -> Rect2i: return MapGround.squares(at, n)), [Rect2i(10, 20, 1, 1), Rect2i(10, 20, 2, 2), Rect2i(9, 19, 3, 3), Rect2i(9, 19, 4, 4), Rect2i(8, 18, 5, 5)])
	assert_eq(MapGround.gap(Rect2i(0, 0, 2, 2), Rect2i(3, 0, 2, 2)), 1)
	assert_eq(MapGround.gap(Rect2i(0, 0, 2, 2), Rect2i(1, 1, 2, 2)), -1)

func test_every_kind_has_a_size() -> void:
	var size := func(kind: String, it := {}) -> int: return MapGround.span_of(kind, it)
	assert_eq([size.call("base"), size.call("base", {"tents": true}), size.call("neighbour"), size.call("hq"), size.call("ally", {"building": "academy"}), size.call("ally", {"building": "lantern_2"}), size.call("village"), size.call("site"), size.call("freed"), size.call("sight"), size.call("sight", {"edge": true})],
		[2, 1, 2, 3, 2, 1, 2, 1, 5, 4, 0])
	assert_eq(range(1, 17).map(func(level: int) -> int: return MapGround.npc_span(level)), [1, 1, 1, 1, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 3, 5])

## A picture hardly reaches over the rim of its squares, and never looks lost on them.
func test_every_picture_fits_its_squares() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapArt.DATA_PATH))
	var seen := 0
	for name: String in data:
		var span := MapArt.span_of_piece(name)
		if span == 0:
			continue
		seen += 1
		var share := MapArt.rect(name, Vector2.ZERO).size.x / (span * Iso.TILE_W)
		assert_between(share, MapArt.FILLS[0] - 0.01, MapArt.FILLS[1] + 0.01, "%s on %d squares" % [name, span])
	assert_gt(seen, 60)
	for name: String in ["alliance_hq", "alliance_hq_2", "alliance_hq_3"]:
		assert_lt(MapArt.rect(name, Vector2.ZERO).size.x, 3.0 * Iso.TILE_W, name)
	assert_lt(MapArt.rect("fortress", Vector2.ZERO).size.x, 5.0 * Iso.TILE_W)

func test_a_column_halts_before_the_walls() -> void:
	var path := PackedVector2Array([Vector2(0.5, 10.5), Vector2(5.5, 10.5), Vector2(10.5, 10.5)])
	var cut := MarchMarkers.to_edge(path, MapGround.squares(Vector2i(10, 10), 3))
	assert_almost_eq(cut[-1].x, 8.88, 0.06)
	assert_eq(MarchMarkers.to_edge(path, Rect2i(10, 10, 1, 1)), path, "a single square is walked onto")

func test_columns_go_round_what_stands_in_their_way() -> void:
	var size := 24
	var flat := PackedInt32Array()
	flat.resize(size * size)
	var none := PackedByteArray()
	none.resize(size * size)
	var g := RoutePath.grid_for(size, flat, none)
	var village := {"id": "v", "kind": "smiths", "x": 11, "y": 10, "need": "food", "day": 1}
	var round_ := {}
	RoutePath.go_round(g, round_, MapPlaces.all({"villages": [village]}))
	assert_eq(round_.size(), 4)
	for at: Vector2i in g.get_id_path(Vector2i(4, 10), Vector2i(19, 10)):
		assert_false(MapGround.of("village", village).has_point(at), "%s" % at)
	RoutePath.go_round(g, round_, [])
	assert_eq([round_.size(), g.get_point_weight_scale(Vector2i(11, 10))], [0, 1.0], "it left, and the land costs what it did")

func test_the_server_says_where_the_sights_are() -> void:
	var none := PackedInt32Array()
	var sights := Sights.plan(192, 32, none, none, PackedByteArray(), Coast.phases(7), {}, [{"id": "ksar", "x": 40, "y": 50}, {"id": "nothing", "x": 1, "y": 1}])
	var inland := sights.filter(func(s: Dictionary) -> bool: return not s["edge"])
	assert_eq(inland.size(), 1)
	assert_eq(MapPlaces.ground(MapPlaces.of_sights(inland)[0]), MapGround.squares(Vector2i(40, 50), 4), "the squares the server keeps free")
