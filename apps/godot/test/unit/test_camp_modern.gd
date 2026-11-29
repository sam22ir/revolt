extends GutTest
## The modern camp (the walled town): every building has its pictures and a tap outline that stays in the world and can be hit.

func before_each() -> void:
	CampArt.use_era("modern")

func after_each() -> void:
	CampArt.use_era("liberation")

func test_modern_camp_has_eleven_buildings() -> void:
	assert_eq(CampLayout.buildings().size(), 11)
	assert_has(CampLayout.buildings(), "well")
	assert_has(CampLayout.buildings(), "oil_depot")

func test_liberation_camp_keeps_nine() -> void:
	CampArt.use_era("liberation")
	assert_eq(CampLayout.buildings().size(), 9)

func test_every_building_has_pictures_and_one_look() -> void:
	assert_eq(CampArt.look_for(12), 1)
	for id: String in CampLayout.buildings():
		assert_not_null(CampArt.body(id, 1), id)
		assert_not_null(CampArt.shade(id, 1), id)
		assert_not_null(CampArt.scaffold(id), id)
		assert_not_null(CampArt.card(id, 1), id)
		assert_gt(CampArt.outline(id, 1).size(), 2, id)
		assert_eq(CampArt.base(id, 1).size(), 3, id)

func test_outlines_stay_in_the_world() -> void:
	var world := Rect2(Vector2.ZERO, CampLayout.world())
	for id: String in CampLayout.buildings():
		for p: Vector2 in CampArt.outline(id, 1):
			assert_true(world.grow(2.0).has_point(p), "%s %s" % [id, p])

func test_no_people_or_smoke_in_the_modern_camp_only_vehicles() -> void:
	for f: Dictionary in CampLife.figures(1000):
		assert_true(f.get("vehicle", false), "only vehicles drive the town")

func test_the_town_is_a_wide_picture_and_the_ground_fills_it() -> void:
	assert_eq(CampLayout.world(), CampLayout.WORLD_MODERN)
	assert_gt(CampLayout.world().x, CampLayout.world().y)
	assert_eq(CampArt.cols() * CampArt.rows(), 1)
	assert_eq(CampArt.ground_tile(0, 0).get_size(), CampLayout.world() * 3.0)

func test_pictures_are_one_and_a_half_pixels_per_painting_pixel() -> void:
	for id: String in CampLayout.buildings():
		assert_almost_eq(CampArt.body(id, 1).get_size() / 3.0, CampArt.body_rect(id, 1).size, Vector2.ONE * 0.6, id)

func test_every_building_is_tappable_at_its_middle_and_names_are_on_the_picture() -> void:
	var world := Rect2(Vector2.ZERO, CampLayout.world()).grow(0.5)
	var looks := {}
	for id: String in CampLayout.buildings():
		looks[id] = 1
	for id: String in CampLayout.buildings():
		assert_true(world.has_point(CampLayout.label_at(id, 1)), id)
		var at := CampLayout.point_of(id, 1)
		assert_true(Geometry2D.is_point_in_polygon(at, CampArt.outline(id, 1)), "%s middle is inside" % id)
	# Where outlines overlap the nearer building takes the tap; every building owns the front of its own base line.
	for id: String in CampLayout.buildings():
		var front := CampArt.base(id, 1)[1] - Vector2(0, 14)
		assert_eq(CampLayout.building_at(front, looks), id, "tap just above the front corner of %s" % id)

func test_drawing_order_is_farthest_first() -> void:
	var last := -1.0
	for id: String in CampLayout.buildings():
		var y := CampArt.base(id, 1)[1].y
		assert_gte(y, last - 40.0, id)
		last = y

func test_zoom_limit_follows_the_era() -> void:
	assert_eq(CampLayout.max_zoom(), CampLayout.MAX_ZOOM_MODERN)
	CampArt.use_era("liberation")
	assert_eq(CampLayout.max_zoom(), CampLayout.MAX_ZOOM)
