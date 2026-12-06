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

func test_a_scaffold_follows_the_look_being_upgraded() -> void:
	assert_eq(CampLiveModel.scaffold_model("barracks", 1), "camp_live/scaffolds/barracks_1")
	assert_eq(CampLiveModel.scaffold_model("barracks", 3), "camp_live/scaffolds/barracks_2")
	assert_eq(CampLiveModel.scaffold_model("barracks", 9), "camp_live/scaffolds/barracks_4")
	# A plot and the HQ's house are raising the first look.
	assert_eq(CampLiveModel.scaffold_model("armory", 0), "camp_live/scaffolds/armory_1")
	assert_eq(CampLiveModel.scaffold_model("hq", 0), "camp_live/scaffolds/hq_1")

func test_every_scaffold_the_mapping_can_name_was_exported_and_is_in_the_layout() -> void:
	var models := CampLiveModel.all_scaffold_models()
	assert_eq(models.size(), CampLayout.BUILDINGS.size() * 4)
	for model in models:
		assert_true(FileAccess.file_exists(CampLiveModel.path(model)), model)
	var camp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/camp_live_layout.json"))
	for id in CampLayout.BUILDINGS:
		for look in range(1, 5):
			var entry: Dictionary = camp["buildings"][id]["looks"][str(look)]["scaffold"]
			assert_eq(entry["model"], "camp_live/scaffolds/%s_%d" % [id, look])
			assert_lt(int(entry["tris"]), 900, "%s_%d is over the scaffold budget" % [id, look])

func test_a_scaffold_stands_round_the_building_it_was_built_for() -> void:
	for id in CampLayout.BUILDINGS:
		for look in range(1, 5):
			var building := _box("camp_live/buildings/%s_%d" % [id, look])
			var scaffold := _box("camp_live/scaffolds/%s_%d" % [id, look])
			var name := "%s_%d" % [id, look]
			# Both files are centred on the same anchor, so the scaffold's ground footprint holds the building's and its poles top it.
			var around := Rect2(scaffold.position.x, scaffold.position.z, scaffold.size.x, scaffold.size.z).grow(0.1)
			var inside := Rect2(building.position.x, building.position.z, building.size.x, building.size.z)
			assert_true(around.encloses(inside), name + ": the scaffold's footprint holds the building's")
			assert_gt(scaffold.end.y, building.end.y, name + ": the poles top the building")

## The box of all the meshes of a model, in the model's own space (its root is not moved).
func _box(model: String) -> AABB:
	var scene := load(CampLiveModel.path(model)) as PackedScene
	var root := scene.instantiate() as Node3D
	add_child_autofree(root)
	var box := AABB()
	var first := true
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var world := mesh.global_transform * mesh.get_aabb()
		box = world if first else box.merge(world)
		first = false
	return box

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
