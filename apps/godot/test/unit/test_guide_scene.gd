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
		assert_lt(shape.position.y, -GuideArt.still_height(GuideScene.LOOT_STILL[item]) * GuideScene.LOOT_SCALE, item)

func test_the_piles_stand_inside_the_painted_camp_apart_from_each_other_and_from_the_plots() -> void:
	var world := Rect2(Vector2.ZERO, CampLayout.world())
	var items: Array = GuideModel.LOOT
	for i in items.size():
		var at: Vector2 = GuideScene.LOOT_AT[items[i]]
		assert_true(world.has_point(at), "%s is on the painted camp" % items[i])
		for j in range(i + 1, items.size()):
			assert_gt(at.distance_to(GuideScene.LOOT_AT[items[j]]), 120.0, "%s and %s do not overlap" % [items[i], items[j]])
		for id: String in CampLayout.buildings():
			assert_gt(at.distance_to(CampLayout.plot_centre(id)), 90.0, "%s is clear of the %s plot" % [items[i], id])
