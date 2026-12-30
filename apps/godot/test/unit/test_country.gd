extends GutTest
## The country as a whole (docs/world-map.md): region names, the coast's shape, the sights, the chart of the far view, the day over the map.

const SIZE := 192
const CELL := 32

var _regions: PackedInt32Array
var _terrain: PackedInt32Array

func before_all() -> void:
	var grid := MapGrid.compute(1954, SIZE, CELL)
	_regions = grid["regions"]
	_terrain = grid["terrain"]

func after_each() -> void:
	Loc.background_id = ""
	TranslationServer.set_locale("en")

func test_every_region_of_the_country_has_a_name_of_its_own_in_both_languages() -> void:
	Loc.background_id = "algeria"
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var seen := {}
		for id in 36:
			var name := Country.name_of(id)
			assert_ne(name, "", "%s r%d" % [lang, id])
			assert_false(seen.has(name), "%s is one region's name" % name)
			seen[name] = true
	assert_eq(Country.name_of(-1), "")
	assert_eq(Country.name_of(36), "", "no name where there is no region")

func test_a_region_says_which_land_it_belongs_to() -> void:
	TranslationServer.set_locale("en")
	assert_eq(Country.place_of(4), "%s, Cimarela" % Country.name_of(4))
	assert_eq(Country.place_of(35), "%s, Tamoura" % Country.name_of(35))
	assert_eq(Country.place_of(-1), "")
	Loc.background_id = "vietnam"
	assert_eq(Country.place_of(4), "%s, Cimarela" % Country.name_of(4), "whoever is playing")

func test_the_regions_middles_lie_in_their_regions() -> void:
	var sites := Country.sites(1954, SIZE, CELL)
	assert_eq(sites.size(), 36)
	var middles := Country.centres(_regions, SIZE, 36)
	for id in 36:
		assert_eq(_regions[int(middles[id].y) * SIZE + int(middles[id].x)], id)

func test_the_coast_has_capes_and_bays_and_never_enters_the_map() -> void:
	for seed: int in [1954, 7, 123456789]:
		var p := Coast.phases(seed)
		for side in 2:
			var least := INF
			var most := 0.0
			for i in range(20, SIZE):
				var out := Coast.out(i, side, p)
				assert_between(out, 0.0, Coast.MOST)
				least = minf(least, out)
				most = maxf(most, out)
			assert_gt(most - least, 1.5, "seed %d side %d is no ruler's line" % [seed, side])
		assert_eq(Coast.out(0.0, 0, p), 0.0, "both edges meet at the top corner")

func test_boats_stay_off_the_land_that_reaches_out() -> void:
	Coast.size = SIZE
	var p := Coast.phases(1954)
	for b: Dictionary in Shores.boats(SIZE, p):
		var side := 0 if b["at"].y < 0.0 else (1 if b["at"].x < 0.0 else 3)
		var along: float = b["at"].x if side == 0 else b["at"].y
		var off: float = b["at"].x - SIZE if side == 3 else -minf(b["at"].x, b["at"].y)
		for step: float in [-1.0, 0.0, 1.0]:
			assert_gt(off, Coast.out(along + step * ShoreView.REACH, side, p) + 1.0)

func test_each_sight_stands_in_its_own_region_on_free_ground() -> void:
	var flags := PackedByteArray()
	flags.resize(SIZE * SIZE)
	var plan := Sights.plan(SIZE, CELL, _regions, _terrain, flags, Coast.phases(1954), {})
	assert_eq(plan.size(), 7)
	for s: Dictionary in plan:
		if s["edge"]:
			assert_lt(float(s["x"]), 1.0, "%s stands on the coast" % s["id"])
			continue
		var want: Array = Sights.INLAND.filter(func(row: Array) -> bool: return row[0] == s["id"])[0]
		var region := _regions[int(s["y"]) * SIZE + int(s["x"])]
		assert_has(want[1], region, s["id"])
		assert_eq(LandLook.of_region(region), LandLook.FIRST, "the sights are Tamoura's")
		if int(want[2]) != LandPlan.MOUNTAIN:
			for i in Sights.tiles(s, SIZE):
				assert_ne(_terrain[i], LandPlan.MOUNTAIN, s["id"])

func test_a_sight_gives_way_to_a_place_that_comes_to_stand_there() -> void:
	var flags := PackedByteArray()
	flags.resize(SIZE * SIZE)
	var plan := Sights.plan(SIZE, CELL, _regions, _terrain, flags, Coast.phases(1954), {})
	var first: Dictionary = plan[0]
	var i := int(first["y"]) * SIZE + int(first["x"])
	assert_eq(Sights.shown(plan, {i: true}, SIZE).size(), plan.size() - 1)
	assert_eq(Sights.at(plan, int(first["x"]), int(first["y"]), SIZE).get("id"), first["id"])
	assert_eq(Sights.at(plan, 0, 0, SIZE), {})
	# Taken from the start: it stands somewhere else.
	var other := Sights.plan(SIZE, CELL, _regions, _terrain, flags, Coast.phases(1954), {i: true})
	assert_false(Sights.tiles(other[0], SIZE).has(i))

func test_the_chart_comes_in_as_the_camera_goes_out() -> void:
	assert_eq(WarMap.share(MapCamera.START_VIEW_ZOOM), 0.0)
	assert_eq(WarMap.share(MapCamera.MIN_VIEW_ZOOM), 1.0)
	assert_true(WarMap.is_far(MapCamera.MIN_VIEW_ZOOM))
	assert_false(WarMap.is_far(0.45))
	assert_eq(WarMap.fort_px({"kind": "patrol", "level": 12}), 0.0, "small posts are not on it")
	assert_gt(WarMap.fort_px({"kind": "garrison", "level": 15}), WarMap.fort_px({"kind": "garrison", "level": 10}))
	assert_gt(WarMap.fort_px({"kind": "fortified_line", "level": 16}), 0.0)

func test_night_is_blue_and_the_chart_keeps_its_light() -> void:
	var night := MapDay.tint({"tint": Color(0.38, 0.43, 0.66), "night": 1.0})
	assert_gt(night.b, night.r * 1.6)
	assert_eq(MapDay.tint({"tint": Color.WHITE, "night": 0.0}), Color.WHITE)
	assert_eq(MapDay.tint({"tint": Color(0.38, 0.43, 0.66), "night": 1.0}, 1.0), Color.WHITE)
	assert_eq(MapDay.mist(0.5), 0.0)
	assert_gt(MapDay.mist(0.99), 0.9)
	assert_almost_eq(MapDay.mist(0.9999), MapDay.mist(0.0), 0.01, "no jump at the turn of the day")

func test_birds_fly_by_day_and_caravans_walk_past_the_edge() -> void:
	var flocks := 0
	for cx in 12:
		if not SkyLife.flock(cx, 3, 5000.0).is_empty():
			flocks += 1
	assert_between(flocks, 3, 12)
	assert_eq(SkyLife.flock(2, 3, 9000.0), SkyLife.flock(2, 3, 9000.0))
	for c: Dictionary in Shores.caravans(SIZE):
		for t in 40:
			var at: Vector2 = ShoreView.caravan_at(c, t * 3.0)["at"]
			assert_gt(maxf(at.x, at.y), float(SIZE), "in the desert, not on the map")
