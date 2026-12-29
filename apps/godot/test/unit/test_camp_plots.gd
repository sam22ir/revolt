extends GutTest
## A building at level 0 is not built yet: its place is there before it, its name shows without a level,
## it is tapped on its place, it makes nothing and its panel offers the first build with the real cost.

const NOW := 5_000_000

func after_each() -> void:
	TranslationServer.set_locale("en")
	Loc.background_id = ""

func _view() -> BaseView:
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	var view := BaseView.new()
	view.layer = layer
	layer.add_child(view)
	view.build()
	return view

func _levels(level: int, over: Dictionary = {}) -> Dictionary:
	var out := {}
	for id in CampLayout.BUILDINGS:
		out[id] = level
	out.merge(over, true)
	return out

func test_every_building_has_a_place_of_its_own() -> void:
	var seen := {}
	for id in CampLayout.BUILDINGS:
		var picture := CampArt.place(id)
		assert_not_null(picture, id)
		assert_false(seen.has(picture.resource_path), "not another building's: " + id)
		seen[picture.resource_path] = true
		var rect := CampLayout.plot_rect(id)
		assert_almost_eq(picture.get_width() / rect.size.x, 3.0, 0.01, "as sharp as the ground it lies on: " + id)

func test_built_means_level_one_and_up_and_a_missing_building_counts_as_built() -> void:
	assert_false(CampLayout.built({"farm": 0}, "farm"))
	assert_true(CampLayout.built({"farm": 1}, "farm"))
	assert_true(CampLayout.built({}, "farm"), "the base screen shows a missing building as built, as before")

func test_a_place_is_where_its_building_will_stand() -> void:
	for id in CampLayout.BUILDINGS:
		var rect := CampLayout.plot_rect(id)
		var front := CampArt.base(id, 1)[1]
		assert_true(rect.grow(12.0).has_point(front), "it holds the building's front corner: " + id)
		assert_true(rect.intersects(CampArt.body_rect(id, 1)), id)
		assert_true(Geometry2D.is_point_in_polygon(CampLayout.tap_point(id), CampLayout.unbuilt_outline(id)), "its middle takes the tap: " + id)

func test_no_two_places_take_the_same_tap() -> void:
	for a in CampLayout.BUILDINGS:
		for b in CampLayout.BUILDINGS:
			if a != b:
				assert_false(Geometry2D.is_point_in_polygon(CampLayout.tap_point(a), CampLayout.unbuilt_outline(b)), "%s over %s" % [b, a])

func test_a_tap_on_a_plot_hits_it_and_a_tap_on_the_built_walls_does_not() -> void:
	var unbuilt := _levels(1, {"farm": 0})
	var looks := {}
	for id in CampLayout.BUILDINGS:
		looks[id] = CampArt.look_for(int(unbuilt[id]))
	assert_eq(CampLayout.building_at(CampLayout.plot_centre("farm"), looks, unbuilt), "farm", "the plot is the farm's")
	# The top of the farm's walls, high above its foot: a built farm is tapped there, an empty plot is not.
	var roof := Vector2(INF, INF)
	for p in CampArt.outline("farm", 1):
		if p.y < roof.y:
			roof = p
	assert_ne(CampLayout.building_at(roof, looks, unbuilt), "farm", "the walls of an empty plot are not the farm")
	assert_eq(CampLayout.building_at(roof, looks, _levels(1)), "farm", "built: the walls are the farm")

func test_every_place_is_tapped_in_the_camp() -> void:
	var view := _view()
	view.set_state(_levels(0), null, NOW)
	for id in CampLayout.BUILDINGS:
		assert_eq(view.hit_building(CampLayout.tap_point(id)), id)

func test_a_level_zero_building_is_labelled_by_its_name_alone() -> void:
	var view := _view()
	view.set_state(_levels(1, {"farm": 0, "hq": 2}), null, NOW)
	assert_eq(view._labels["farm"].text, Loc.t("building.farm.name"), "no level for a plot")
	assert_string_contains(view._labels["hq"].text, Loc.t("building.hq.name"))
	assert_string_contains(view._labels["hq"].text, "2 ·", "a built HQ keeps its level")

func test_the_level_zero_label_follows_the_language() -> void:
	var view := _view()
	view.set_state(_levels(1, {"farm": 0}), null, NOW)
	TranslationServer.set_locale("ar")
	view.set_state(_levels(1, {"farm": 0}), null, NOW)
	assert_eq(view._labels["farm"].text, Loc.t("building.farm.name"))
	assert_false(view._labels["farm"].text.contains("·"), "no separator on a plot")

func test_a_plot_makes_nothing_and_its_first_build_costs_the_rules_cost() -> void:
	var rates := Balance.production_per_hour({"farm": 0})
	assert_eq(float(rates["food"]), 0.0, "an empty farm makes no food")
	assert_gt(float(Balance.production_per_hour({"farm": 1})["food"]), 0.0, "a built farm does")
	var resources := {"food": 9999, "materiel": 9999, "funds": 9999, "support": 9999}
	var model := BuildingPanelModel.build("farm", _levels(1, {"farm": 0}), resources, null, NOW)
	assert_eq(model["mode"], "next", "the panel offers the build")
	assert_eq(model["next"]["toLevel"], 1)
	assert_eq(model["next"]["durationMs"], int(Balance.data()["buildings"]["farm"]["levels"][0]["durationSec"]) * 1000)
	var materiel := 0.0
	for c: Dictionary in model["next"]["cost"]:
		if c["id"] == "materiel":
			materiel = float(c["amount"])
	assert_eq(materiel, float(Balance.data()["buildings"]["farm"]["levels"][0]["cost"]["materiel"]), "the first build's materiel")
	assert_eq(model["production"]["perHour"], 0.0, "no output at level 0")
