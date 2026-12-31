extends GutTest
## The guide's pictures: the loot piles show only while they are to be taken, and the pointer marks what a step points at
## until the builders are at work on it.

var _scene: GuideScene

func before_each() -> void:
	_scene = GuideScene.new()
	_scene.size = Vector2(375, 700)
	add_child_autofree(_scene)
	# The pictures stand in the base's layer, so the scene needs a base view with one.
	var view: BaseView = autofree(BaseView.new())
	view.layer = CanvasLayer.new()
	add_child_autofree(view.layer)
	_scene.attach_world(view)

func after_each() -> void:
	CampArt.use_land(LandLook.FIRST)
	TranslationServer.set_locale("en")

func _buttons() -> Array[Button]:
	var out: Array[Button] = []
	for item: String in GuideModel.LOOT:
		out.append(_scene._loot[item])
	return out

func test_the_loot_piles_show_only_while_they_are_to_be_taken() -> void:
	_scene.show_guide({"stage": "loot", "loot": ["crates"]})
	var visible_piles := 0
	for b in _buttons():
		if b.visible:
			visible_piles += 1
	assert_eq(visible_piles, 2, "two piles left")
	_scene.show_guide({"stage": "hq", "loot": ["crates", "sacks", "strongbox"]})
	for b in _buttons():
		assert_false(b.visible, "no pile after the loot step")

func test_the_pointer_marks_the_plot_of_a_build_step_and_only_that() -> void:
	_scene.show_guide({"stage": "hq", "loot": []}, {"hq": 0})
	assert_true(_scene._pointer.visible)
	assert_eq(_scene._pointer_of, "hq")
	_scene.show_guide({"stage": "supplies", "loot": []}, {"farm": 1, "armory": 0})
	assert_eq(_scene._pointer_of, "armory", "the first unbuilt of the supplies")
	_scene.show_guide({"stage": "raid", "loot": []}, {})
	assert_false(_scene._pointer.visible, "the raid has no plot to point at")
	_scene.show_guide({"stage": "loot", "loot": []}, {})
	assert_false(_scene._pointer.visible)

func test_nothing_is_pointed_at_while_the_builders_are_at_work() -> void:
	_scene.show_guide({"stage": "hq", "loot": []}, {"hq": 0}, 0, true)
	assert_false(_scene._pointer.visible)
	assert_false(_scene._ring.visible)
	_scene.show_guide({"stage": "hq", "loot": []}, {"hq": 0}, 0, false)
	assert_true(_scene._pointer.visible)
	assert_true(_scene._ring.visible)

func test_the_whole_spot_takes_the_tap_until_its_card_is_up() -> void:
	watch_signals(_scene)
	_scene.show_guide({"stage": "wall", "loot": []}, {"watchtower": 0})
	assert_true(_scene._target_tap.visible)
	assert_gte(_scene._target_tap.size.y, HudTheme.px(UiKit.TAP))
	_scene._target_tap.pressed.emit()
	assert_signal_emitted_with_parameters(_scene, "target_pressed", ["watchtower"])
	_scene.taps_off = true
	_scene._place()
	assert_false(_scene._target_tap.visible)

func test_the_arrow_stands_over_the_pile_not_in_it() -> void:
	_scene.show_guide({"stage": "loot", "loot": []})
	for item: String in GuideModel.LOOT:
		var shape := (_scene._arrows[item] as Node2D).get_child(0) as Node2D
		assert_lt(shape.position.y, -GuideScene.loot_height(item), item)

func test_the_piles_stand_inside_the_painted_camp_apart_from_each_other_and_from_the_plots() -> void:
	var world := Rect2(Vector2.ZERO, CampLayout.world())
	var items: Array = GuideModel.LOOT
	for i in items.size():
		var box := CampArt.supply_rect(items[i])
		assert_true(world.encloses(box), "%s is on the painted camp" % items[i])
		assert_true(box.has_point(CampArt.supply_at(items[i])))
		for j in range(i + 1, items.size()):
			assert_false(box.intersects(CampArt.supply_rect(items[j])), "%s and %s do not overlap" % [items[i], items[j]])
		for id: String in CampLayout.buildings():
			assert_false(Geometry2D.is_point_in_polygon(CampArt.supply_at(items[i]), CampArt.place_outline(id)), "%s is clear of the place of the %s" % [items[i], id])

func test_a_pile_is_the_size_of_the_camps_own_things_and_its_tap_is_larger() -> void:
	for item: String in GuideModel.LOOT:
		var box := CampArt.supply_rect(item).size
		assert_lt(box.x, 85.0, "%s: no wider than a mule and its load" % item)
		assert_lt(box.y, 75.0, item)
	assert_gte(GuideScene.LOOT_TAP.x, HudTheme.px(UiKit.TAP))

func test_a_picture_lands_where_it_was_painted() -> void:
	_scene.show_guide({"stage": "loot", "loot": []})
	for item: String in GuideModel.LOOT:
		var p := _scene._piles[item] as Sprite2D
		var drawn := Rect2(CampArt.supply_at(item) + p.offset * p.scale, p.texture.get_size() * p.scale)
		assert_almost_eq(drawn.position, CampArt.supply_rect(item).position, Vector2(0.01, 0.01))
		assert_almost_eq(drawn.size, CampArt.supply_rect(item).size, Vector2(0.01, 0.01))

func test_the_piles_follow_the_land_the_player_chooses_so_each_is_taken_where_it_is_seen() -> void:
	# The camp is built before the land is chosen: the piles of the first land must not stay behind.
	_scene.show_guide({"stage": "loot", "loot": []})
	for land: String in ["vietnam", "island", LandLook.FIRST]:
		assert_true(CampArt.use_land(land), land)
		_scene.show_guide({"stage": "loot", "loot": ["sacks"]})
		await wait_process_frames(2)
		for item: String in ["crates", "strongbox"]:
			var pile := _scene._piles[item] as Sprite2D
			var arrow := _scene._arrows[item] as Node2D
			assert_true(pile.visible and arrow.visible, "%s in %s" % [item, land])
			assert_eq(pile.get_meta("world"), CampArt.supply_at(item), "%s in %s" % [item, land])
			assert_eq(arrow.get_meta("world"), CampArt.supply_at(item), "%s in %s" % [item, land])
			var tap := _scene._loot[item] as Button
			assert_true(Rect2(tap.position, tap.size).has_point(_scene._screen_of(CampArt.supply_at(item))), "%s in %s" % [item, land])
		assert_false((_scene._piles["sacks"] as Sprite2D).visible, "a pile already taken stays taken")
	assert_eq(_scene._pinned.size(), 6, "no picture of another land's piles is left")
