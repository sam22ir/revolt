extends GutTest
## The live camp's models: each level maps to its look (the same mapping as the 2D camp), an unbuilt building shows its plot (the
## HQ its house), and the export wrote every model the mapping can name, with the layout that places them.

func test_levels_map_to_the_2d_looks() -> void:
	assert_eq(CampLiveModel.building_model("barracks", 1), "camp_live/buildings/barracks_1")
	assert_eq(CampLiveModel.building_model("barracks", 3), "camp_live/buildings/barracks_2")
	assert_eq(CampLiveModel.building_model("barracks", 6), "camp_live/buildings/barracks_3")
	assert_eq(CampLiveModel.building_model("barracks", 9), "camp_live/buildings/barracks_4")
	assert_eq(CampLiveModel.building_model("barracks", 10), "camp_live/buildings/barracks_4")

func test_level_zero_is_a_plot_and_the_hq_a_house() -> void:
	assert_eq(CampLiveModel.building_model("armory", 0), "camp_live/plots/armory")
	assert_eq(CampLiveModel.building_model("hq", 0), "camp_live/house/hq")
	assert_eq(CampLiveModel.building_model("hq", 1), "camp_live/buildings/hq_1")

func test_every_model_the_mapping_can_name_was_exported() -> void:
	var models := CampLiveModel.all_building_models()
	assert_eq(models.size(), CampLayout.BUILDINGS.size() * 5 + 1)
	for model in models:
		assert_true(FileAccess.file_exists(CampLiveModel.path(model)), model)
	for kind in ["pine", "crate", "barrel"]:
		assert_true(FileAccess.file_exists(CampLiveModel.path(CampLiveModel.ROOT + "props/" + kind)), kind)

func test_the_layout_places_every_building_and_plot() -> void:
	var camp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/camp_live_layout.json"))
	for id in CampLayout.BUILDINGS:
		assert_true(camp["buildings"].has(id), id)
		assert_eq(camp["buildings"][id]["pos"].size(), 2, id)
		assert_true(camp["plots"].has(id), id)
		assert_eq(camp["buildings"][id]["looks"].size(), 4, id)
	assert_eq(camp["house"]["pos"].size(), 2)
	assert_false(camp["terrain"].is_empty())
	for t in camp["terrain"]:
		assert_true(FileAccess.file_exists(CampLiveModel.path(t["model"])), t["model"])
