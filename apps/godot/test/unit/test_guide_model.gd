extends GutTest
## The guided opening's model: parsing the server's guide, what each tap may send, the step's locale keys in every language.

func after_each() -> void:
	TranslationServer.set_locale("en")
	Loc.background_id = ""

func _guide(stage: String, loot: Array = []) -> Dictionary:
	return {"stage": stage, "loot": loot}

func test_parse_accepts_the_server_shape_and_rejects_anything_else() -> void:
	assert_eq(GuideModel.parse({"stage": "supplies", "loot": ["trees", "dirt"]}), _guide("supplies", ["trees", "dirt"]))
	assert_eq(GuideModel.parse({"stage": "done", "loot": []}), _guide("done"))
	assert_eq(GuideModel.parse(null), {}, "a missing guide is not shown")
	assert_eq(GuideModel.parse({"stage": "nope", "loot": []}), {}, "an unknown stage")
	assert_eq(GuideModel.parse({"stage": "loot", "loot": ["gold"]}), {}, "an unknown pile")
	assert_eq(GuideModel.parse({"stage": "loot", "loot": "trees"}), {}, "loot must be a list")
	assert_eq(GuideModel.parse({"stage": "loot"}), {}, "loot is required")
	assert_eq(GuideModel.parse({"stage": "loot", "loot": ["trees", "trees"]}), _guide("loot", ["trees"]), "a repeated pile counts once")

func test_an_empty_guide_is_not_active_and_the_finished_one_is_not_either() -> void:
	assert_false(GuideModel.is_active({}))
	assert_false(GuideModel.is_active(_guide("done")))
	assert_true(GuideModel.is_active(_guide("loot")))

func test_loot_is_tapped_only_on_the_loot_step_and_once() -> void:
	var g := _guide("loot", ["trees"])
	assert_false(GuideModel.can_tap_loot(g, "trees"), "already collected")
	assert_true(GuideModel.can_tap_loot(g, "stones"))
	assert_false(GuideModel.can_tap_loot(_guide("hq", ["trees", "stones", "dirt", "water_can"]), "stones"), "the loot step is over")
	assert_false(GuideModel.can_tap_loot(g, "gold"))
	assert_eq(GuideModel.loot_left(g), ["stones", "dirt", "water_can"] as Array[String])

func test_the_house_is_tapped_only_on_its_step() -> void:
	assert_true(GuideModel.can_tap_house(_guide("hq")))
	assert_false(GuideModel.can_tap_house(_guide("loot")))
	assert_false(GuideModel.can_tap_house(_guide("done")))

func test_the_intents_match_the_server_contract() -> void:
	assert_eq(GuideModel.loot_intent("water_can"), {"type": "guide_loot", "item": "water_can"})
	assert_eq(GuideModel.next_intent(_guide("garrison")), {"type": "guide_next", "step": "garrison"})
	assert_eq(GuideModel.skip_intent(), {"type": "guide_skip"})

func test_steps_are_passed_in_order() -> void:
	var g := _guide("supplies")
	assert_true(GuideModel.passed(g, "hq"))
	assert_true(GuideModel.passed(g, "housing"))
	assert_false(GuideModel.passed(g, "supplies"), "the current step is not passed yet")
	assert_false(GuideModel.passed(g, "wall"))
	assert_true(GuideModel.passed(_guide("done"), "raid"), "a finished guide has passed every step")

func test_step_numbers_and_progress_vars() -> void:
	assert_eq(GuideModel.step_number(_guide("loot")), 1)
	assert_eq(GuideModel.step_number(_guide("raid")), GuideModel.total())
	assert_eq(GuideModel.progress_vars(_guide("wall")), {"step": 5, "total": 7})

func test_every_step_has_its_title_and_reason_in_every_language() -> void:
	for lang in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for step: String in GuideModel.STEPS:
			var g := _guide(step)
			assert_ne(Loc.t(GuideModel.title_key(g)), GuideModel.title_key(g), "%s title for %s" % [lang, step])
			assert_ne(Loc.t(GuideModel.reason_key(g)), GuideModel.reason_key(g), "%s reason for %s" % [lang, step])
		for step in ["housing", "supplies", "wall", "garrison", "raid"]:
			var key := GuideModel.action_key(_guide(step))
			assert_ne(Loc.t(key), key, "%s action for %s" % [lang, step])
	for item: String in GuideModel.LOOT:
		assert_ne(Loc.t("guide.loot.%s" % item), "guide.loot.%s" % item, "loot name for %s" % item)

func test_the_card_has_no_action_on_the_tap_steps() -> void:
	assert_eq(GuideModel.action_key(_guide("loot")), "")
	assert_eq(GuideModel.action_key(_guide("hq")), "")
	assert_eq(GuideModel.action_key(_guide("done")), "")
