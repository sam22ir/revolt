extends GutTest
## The guide's pictures: the loot piles and the house show only on their steps, and the raid ends with its signal.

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
	_scene.show_guide({"stage": "loot", "loot": ["trees"]})
	var visible_piles := 0
	for b in _buttons():
		if b.visible and b.text != Loc.t("building.hq.name"):
			visible_piles += 1
	assert_eq(visible_piles, 3, "three piles left")
	_scene.show_guide({"stage": "hq", "loot": ["trees", "stones", "dirt", "water_can"]})
	for b in _buttons():
		if b.text != Loc.t("building.hq.name"):
			assert_false(b.visible, "no pile on the house step")

func test_the_house_is_tappable_only_on_its_step() -> void:
	_scene.show_guide({"stage": "hq", "loot": []})
	var house: Button = null
	for b in _buttons():
		if b.text == Loc.t("building.hq.name"):
			house = b
	assert_not_null(house)
	assert_false(house.disabled)
	_scene.show_guide({"stage": "housing", "loot": []})
	assert_true(house.disabled)

func test_the_defenders_stand_at_the_wall_once_its_step_is_passed() -> void:
	_scene.show_guide({"stage": "wall", "loot": []})
	assert_false(_scene._defenders[0].visible)
	_scene.show_guide({"stage": "garrison", "loot": []})
	assert_true(_scene._defenders[0].visible)

func test_the_raid_signals_when_the_wall_holds() -> void:
	watch_signals(_scene)
	_scene.play_raid()
	await wait_seconds(GuideRaidModel.beats()[-1]["at"] + GuideRaidModel.STEP_S + 0.5, "the raid plays")
	assert_signal_emitted(_scene, "raid_finished")
