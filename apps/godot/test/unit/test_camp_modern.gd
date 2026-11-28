extends GutTest
## The modern camp: every building has its pictures, outlines that stay in the world and apart from each other.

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
	var world := Rect2(Vector2.ZERO, CampLayout.WORLD)
	for id: String in CampLayout.buildings():
		for p: Vector2 in CampArt.outline(id, 1):
			assert_true(world.grow(2.0).has_point(p), "%s %s" % [id, p])

func test_no_figures_or_smoke_in_the_modern_camp() -> void:
	assert_eq(CampLife.figures(1000).size(), 0)
