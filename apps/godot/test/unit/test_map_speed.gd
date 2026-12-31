extends GutTest
## What keeps the world map cheap to draw (docs/world-map.md, "Speed"): the shared pictures are fresh and whole, the land's tiles cover the
## view, and moving the camera or a live snapshot redraws only what is new.

func test_the_shared_pictures_are_made_of_the_pictures_there_are_now() -> void:
	var made: Dictionary = MapSheet.data()["madeOf"]
	for file: String in made:
		assert_eq(FileAccess.get_md5("res://" + file), made[file], "%s changed: run pnpm art:sheet" % file)
	for file in DirAccess.get_files_at("res://art/map"):
		if file.ends_with(".webp") and not file.contains("_modern"):
			assert_true(made.has("art/map/" + file), "%s is not in the sheet: run pnpm art:sheet" % file)

func test_a_place_keeps_its_size_in_the_shared_picture() -> void:
	for name: String in ["base_1", "base_4_island", "fortress", "alliance_hq", "farmland_2_vietnam"]:
		var size: Array = MapArt._entry(name)["size"]
		assert_eq(MapSheet.region(MapSheet.PLACES, name).size, Vector2(size[0], size[1]), name)
		assert_true(MapArt.texture(name) is AtlasTexture, name)

func test_every_frame_and_mark_is_there() -> void:
	for i in MapSheet.FRAMES:
		assert_true(MapSheet.has(MapSheet.LIFE, "fire_%d" % i) and MapSheet.has(MapSheet.LIFE, "cloth_%d" % i))
	for i in MapSheet.RAVENS:
		assert_true(MapSheet.has(MapSheet.LIFE, "raven_%d" % i))
	for i in MapSheet.STORKS:
		assert_true(MapSheet.has(MapSheet.LIFE, "stork_%d" % i))
	for need: String in VillageModel.NEED_ICONS.values():
		assert_true(MapSheet.has(MapSheet.PLACES, "icon_" + need), need)

func test_a_latin_name_is_written_from_the_sheet_and_an_arabic_one_is_left_to_the_font() -> void:
	var item := RenderingServer.canvas_item_create()
	var font: Font = MapOverlay.BADGE_TYPEFACE
	assert_true(MapSheet.write(item, font, "[OLV] Echo-Pass_9", Vector2.ZERO, 16.0, Color.WHITE))
	assert_false(MapSheet.write(item, font, "سمير", Vector2.ZERO, 16.0, Color.WHITE))
	RenderingServer.free_rid(item)

func test_the_tiles_of_the_land_cover_the_view() -> void:
	var side := GroundTiles.side_of(2.0)
	assert_eq(side, 256.0)
	var view := Rect2(-300.0, 90.0, 700.0, 900.0)
	var all := Rect2(GroundTiles.rect_of(GroundTiles.cells_in(view, side)[0], side))
	for cell in GroundTiles.cells_in(view, side):
		all = all.merge(GroundTiles.rect_of(cell, side))
		assert_true(GroundTiles.rect_of(cell, side).intersects(view))
	assert_true(all.encloses(view))

func test_a_layer_of_small_things_takes_its_turn_thirty_times_a_second() -> void:
	var beat := MapBeat.new(0.0)
	var view := Rect2(0, 0, 400, 800)
	assert_true(beat.due(0.0, view, 1.0), "the first time")
	assert_false(beat.due(16.0, view, 1.0), "a frame later")
	assert_true(beat.due(34.0, view, 1.0), "the next beat")
	assert_false(beat.due(36.0, Rect2(20, 0, 400, 800), 1.0), "a small step of the camera")
	assert_true(beat.due(38.0, Rect2(200, 0, 400, 800), 1.0), "a leap")
	assert_true(beat.due(39.0, Rect2(200, 0, 400, 800), 1.1), "a zoom")

func test_props_packed_on_another_thread_are_the_ones_a_build_shows() -> void:
	var art := WorldArt.load_art()
	var props: Array = []
	for i in 40:
		props.append({"i": i * 7, "at": Vector2(i % 8 + 0.3, i / 8 + 0.6), "group": "olive", "pick": 0.4, "scale": 1.0, "flip": i % 3 == 0, "lift": 0.0})
	var occupied := {14: true, 21: true}
	var whole: PropLayer = add_child_autofree(PropLayer.new())
	whole.build(64, props, art, occupied)
	var packed := PropLayer.packed([PropLayer.items_for(64, props.slice(0, 13), art), PropLayer.items_for(64, props.slice(13, 30), art), PropLayer.items_for(64, props.slice(30), art)], art.atlas, occupied)
	assert_eq((packed["buffer"] as PackedFloat32Array).size(), 40 * 16)
	var layer: PropLayer = add_child_autofree(PropLayer.new())
	layer.show_packed(packed, art, occupied)
	assert_eq(layer.sorted_sprites, whole.sorted_sprites)
	assert_eq(layer.sprite_count(), whole.sprite_count())
	assert_eq(layer.sprite_count(), 38)
	# A place that is freed shows its props again.
	layer.set_occupied({14: true})
	assert_eq(layer.sprite_count(), 39)
