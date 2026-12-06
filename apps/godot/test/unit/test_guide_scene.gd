extends GutTest
## The guide's pictures: the loot piles show only while they are to be taken, the pointer marks the plot a step points at, the
## defenders stand at the wall once its step is passed, and the raid ends with its signal.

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
	for c in _scene.get_children():
		if c is Button:
			out.append(c)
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

func test_a_loot_pile_is_named_in_its_language() -> void:
	assert_eq(_scene.loot_name("strongbox"), Loc.t("guide.loot.strongbox"))
	TranslationServer.set_locale("ar")
	assert_eq(_scene.loot_name("crates"), Loc.t("guide.loot.crates"))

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

func test_the_defenders_stand_at_the_wall_once_its_step_is_passed() -> void:
	_scene.show_guide({"stage": "wall", "loot": []})
	assert_false(_scene._defenders[0].visible)
	_scene.show_guide({"stage": "raid", "loot": []})
	assert_true(_scene._defenders[0].visible)

func test_the_raid_signals_when_the_fight_is_over() -> void:
	watch_signals(_scene)
	var raid := {"held": true, "battle": {"victory": false, "rounds": [{"attackerKilled": {"infantry": 2}, "defenderKilled": {}}],
		"attackerWounded": {"infantry": 0}, "attackerLost": {"infantry": 0}, "attackerSurvivors": {"infantry": 1}, "defenderKilled": {}, "loot": {}}}
	_scene.play_raid(raid, 10)
	await wait_seconds(GuideRaidModel.duration(raid, 10) + 0.5, "the raid plays")
	assert_signal_emitted(_scene, "raid_finished")

func test_a_raid_with_no_battle_plays_nothing() -> void:
	watch_signals(_scene)
	_scene.play_raid({}, 10)
	await wait_seconds(0.2, "nothing plays")
	assert_signal_not_emitted(_scene, "raid_finished")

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
