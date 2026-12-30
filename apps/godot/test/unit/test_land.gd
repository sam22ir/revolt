extends GutTest
## The world map's land as pure functions: the mountains' terraces, farms, the borders of sea and desert, the minimap's painting.

## A flat map of `size` tiles with a block of mountain from (x0, y0) to (x1, y1), inclusive.
func _block(size: int, x0: int, y0: int, x1: int, y1: int) -> Dictionary:
	var terrain := PackedInt32Array()
	var height := PackedFloat32Array()
	var flags := PackedByteArray()
	terrain.resize(size * size)
	height.resize(size * size)
	flags.resize(size * size)
	for y in size:
		for x in size:
			var inside := x >= x0 and x <= x1 and y >= y0 and y <= y1
			terrain[y * size + x] = LandPlan.MOUNTAIN if inside else LandPlan.PLAIN
			height[y * size + x] = 0.95 if inside else 0.4
	return {"terrain": terrain, "height": height, "flags": flags}

func _rise(m: Dictionary, size: int) -> PackedFloat32Array:
	return LandRelief.rise(m["height"], m["terrain"], size, m["flags"])

func test_a_mountain_climbs_with_its_depth_and_its_faces_stay_on_it() -> void:
	var size := 14
	var up := _rise(_block(size, 3, 3, 9, 9), size)
	assert_eq(up[0], 1.0, "low land")
	assert_eq(up[9 * size + 9], 2.0, "the edge is one step up")
	assert_eq(up[6 * size + 6], 4.0, "the middle is highest")
	# The top of a terrace may only reach as far up the screen as the mountain lies behind it.
	for y in range(3, 10):
		for x in range(3, 10):
			var level := int(up[y * size + x])
			var behind := mini(x, y) - 3 + 1
			assert_lte(LandRelief.LIFT[level] - LandRelief.HILL, LandRelief.TILE_H * behind + 1.0, "(%d, %d) at %d" % [x, y, level])

func test_a_lone_mountain_tile_stays_low() -> void:
	var up := _rise(_block(9, 4, 4, 4, 4), 9)
	assert_eq(up[4 * 9 + 4], 1.0)

func test_nothing_rises_right_in_front_of_a_road() -> void:
	var size := 14
	var m := _block(size, 2, 2, 11, 11)
	var flags: PackedByteArray = m["flags"]
	for x in size:
		flags[6 * size + x] = Geography.GEO_ROAD
	m["flags"] = flags
	var up := _rise(m, size)
	assert_eq(up[6 * size + 6], 1.0, "the road")
	assert_eq(up[7 * size + 6], 1.0, "the row in front of it, whose top would cover it")
	assert_gt(up[9 * size + 6], 1.5, "farther down the screen it climbs again")

func test_a_mountain_comes_down_before_the_sea() -> void:
	var size := 10
	var up := _rise(_block(size, 0, 0, 9, 9), size)
	assert_eq(up[5], 1.0, "the first row by the sea")
	assert_gt(up[9 * size + 9], 1.5, "but it runs on into the desert")

func test_a_mountain_hides_what_stands_close_behind_it() -> void:
	var size := 16
	var m := _block(size, 4, 4, 12, 12)
	var none := PackedByteArray()
	none.resize(size * size)
	var flat := PackedFloat32Array()
	flat.resize(size * size)
	var relief := LandRelief.Sampler.new(GroundField.land(size, m["height"], m["terrain"], flat, none, none, m["flags"]), size)
	assert_true(relief.seen(Vector2(14.5, 14.5), 1), "in front of it")
	assert_false(relief.seen(Vector2(3.9, 3.9), 1), "right behind it")
	assert_true(relief.seen(Vector2(1.0, 1.0), 1), "far behind it")
	assert_eq(relief.flat_level(Vector2(8.5, 8.5), 0.3), 4)
	assert_eq(relief.flat_level(Vector2(3.95, 8.5), 0.3), 0, "on an edge there is no level ground")

func test_a_farm_has_its_house_and_only_stands_on_fertile_plain() -> void:
	var size := 36
	var g := LandPlan.Ground.new()
	g.size = size
	g.terrain.resize(size * size)
	g.flags.resize(size * size)
	g.fertility.resize(size * size)
	g.fertility.fill(0.8)
	var pieces := {}
	for y in size:
		for x in size:
			var piece := LandPlan.farm_piece(g, x, y)
			if piece != "":
				pieces[piece] = pieces.get(piece, 0) + 1
	assert_gt(pieces.get("farm", 0), 3)
	assert_gt(pieces.get("wheat", 0), 3)
	g.fertility.fill(0.1)
	for y in size:
		for x in size:
			assert_eq(LandPlan.farm_piece(g, x, y), "", "no farm on bare sand")

func test_the_coast_is_greener_than_the_deserts_edge() -> void:
	var flat := PackedFloat32Array()
	flat.resize(100)
	flat.fill(0.5)
	var none := PackedFloat32Array()
	none.resize(100)
	var out := GroundField.with_weather(flat, 10, none)
	assert_gt(out[0], 0.55)
	assert_lt(out[99], 0.45)
	var all := none.duplicate()
	all.fill(1.0)
	var wet := GroundField.with_weather(flat, 10, all)
	assert_almost_eq(wet[0], wet[99], 0.001, "where it rains it rains all over")
	assert_gt(wet[99], 0.5)

func test_boats_sail_on_the_sea_and_palms_stand_in_the_desert() -> void:
	Coast.size = 64
	var boats := Shores.boats(64)
	assert_gt(boats.size(), 4)
	for b: Dictionary in boats:
		assert_true(minf(b["at"].x, b["at"].y) < -2.0 or b["at"].x > 66.0, "off the coast")
	for p: Dictionary in Shores.desert_props(64):
		assert_gt(p["at"].y, 64.0, "past the last row")
		assert_between(p["at"].x, 0.0, 66.0, "never in the sea")

func test_the_minimaps_painting_has_a_px_for_every_tile() -> void:
	var size := 12
	var m := _block(size, 4, 4, 8, 8)
	var g := LandPlan.Ground.new()
	g.size = size
	g.terrain = m["terrain"]
	g.flags = m["flags"]
	g.flags[0] = Geography.GEO_WADI
	g.fertility.resize(size * size)
	var picture := MapPicture.of(g)
	assert_eq(picture.get_size(), Vector2i(size, size))
	assert_eq(picture.get_pixel(0, 0).to_html(false), MapPicture.WATER.to_html(false))
	assert_ne(picture.get_pixel(4, 4), picture.get_pixel(8, 8), "a mountain has a lit side and a shaded one")

func test_the_lamps_are_lit_only_at_night_and_only_in_view() -> void:
	var map := WorldMap.new()
	add_child_autofree(map)
	await map.build({"size": 64, "terrainSeed": 1954, "now": 0, "liberations": [], "marches": [], "sites": [], "hqs": [], "npcs": [],
		"bases": [{"x": 30, "y": 30, "tag": "AAA", "mine": true, "alliance": null}, {"x": 5, "y": 50, "tag": "BBB", "mine": false, "alliance": null}]})
	var here := Rect2(Iso.tile_to_world(30, 30) - Vector2(300, 300), Vector2(600, 600))
	map.lights().tick(1000.0, here, 1.0)
	await wait_frames(2)
	assert_eq(map.lights().drawn, 1)
	map.lights().tick(1000.0, here, 0.0)
	await wait_frames(2)
	assert_eq(map.lights().drawn, 0)
