extends GutTest
## The guided opening's model: parsing the server's guide, what each tap may send, which plot a step points at, and when the client
## may send a build step (the checks are the golden fixtures of packages/reference, data/guide-fixtures.json).

const FIXTURES := "res://data/guide-fixtures.json"

func after_each() -> void:
	TranslationServer.set_locale("en")
	Loc.background_id = ""

func _guide(stage: String, loot: Array = []) -> Dictionary:
	return {"stage": stage, "loot": loot}

func _levels(over: Dictionary = {}) -> Dictionary:
	var l := {"hq": 0, "farm": 0, "armory": 0, "barracks": 0, "watchtower": 0}
	l.merge(over, true)
	return l

func test_parse_accepts_the_server_shape_and_rejects_anything_else() -> void:
	assert_eq(GuideModel.parse({"stage": "supplies", "loot": ["crates", "sacks"]}), _guide("supplies", ["crates", "sacks"]))
	assert_eq(GuideModel.parse({"stage": "done", "loot": []}), _guide("done"))
	assert_eq(GuideModel.parse(null), {}, "a missing guide is not shown")
	assert_eq(GuideModel.parse({"stage": "nope", "loot": []}), {}, "an unknown stage")
	assert_eq(GuideModel.parse({"stage": "housing", "loot": []}), {}, "the housing step is gone")
	assert_eq(GuideModel.parse({"stage": "loot", "loot": ["trees"]}), {}, "the old piles are gone")
	assert_eq(GuideModel.parse({"stage": "loot", "loot": ["water_can"]}), {}, "the water can is gone")
	assert_eq(GuideModel.parse({"stage": "loot", "loot": "crates"}), {}, "loot must be a list")
	assert_eq(GuideModel.parse({"stage": "loot"}), {}, "loot is required")
	assert_eq(GuideModel.parse({"stage": "loot", "loot": ["crates", "crates"]}), _guide("loot", ["crates"]), "a repeated pile counts once")

func test_an_empty_guide_is_not_active_and_the_finished_one_is_not_either() -> void:
	assert_false(GuideModel.is_active({}))
	assert_false(GuideModel.is_active(_guide("done")))
	assert_true(GuideModel.is_active(_guide("loot")))

func test_the_steps_are_the_server_order() -> void:
	assert_eq(GuideModel.STEPS, ["loot", "hq", "supplies", "barracks", "train", "wall", "raid"] as Array)
	assert_eq(GuideModel.total(), 7)
	assert_eq(GuideModel.step_number(_guide("loot")), 1)
	assert_eq(GuideModel.step_number(_guide("raid")), GuideModel.total())
	assert_eq(GuideModel.progress_vars(_guide("wall")), {"step": 6, "total": 7})

func test_loot_is_tapped_only_on_the_loot_step_and_once() -> void:
	var g := _guide("loot", ["crates"])
	assert_false(GuideModel.can_tap_loot(g, "crates"), "already collected")
	assert_true(GuideModel.can_tap_loot(g, "sacks"))
	assert_false(GuideModel.can_tap_loot(_guide("hq", ["crates", "sacks", "strongbox"]), "sacks"), "the loot step is over")
	assert_false(GuideModel.can_tap_loot(g, "gold"))
	assert_eq(GuideModel.loot_left(g), ["sacks", "strongbox"] as Array[String])

func test_the_intents_match_the_server_contract() -> void:
	assert_eq(GuideModel.loot_intent("strongbox"), {"type": "guide_loot", "item": "strongbox"})
	assert_eq(GuideModel.next_intent(_guide("barracks")), {"type": "guide_next", "step": "barracks"})
	assert_eq(GuideModel.skip_intent(), {"type": "guide_skip"})

func test_steps_are_passed_in_order() -> void:
	var g := _guide("supplies")
	assert_true(GuideModel.passed(g, "hq"))
	assert_false(GuideModel.passed(g, "supplies"), "the current step is not passed yet")
	assert_false(GuideModel.passed(g, "wall"))
	assert_true(GuideModel.passed(_guide("done"), "raid"), "a finished guide has passed every step")

func test_each_build_step_points_at_its_plot() -> void:
	assert_eq(GuideModel.target(_guide("hq"), _levels()), "hq")
	assert_eq(GuideModel.target(_guide("barracks"), _levels({"hq": 1})), "barracks")
	assert_eq(GuideModel.target(_guide("train"), _levels({"barracks": 1})), "barracks", "training is at the barracks")
	assert_eq(GuideModel.target(_guide("wall"), _levels()), "watchtower")
	assert_eq(GuideModel.target(_guide("raid"), _levels()), "", "the raid has no plot")
	assert_eq(GuideModel.target(_guide("loot"), _levels()), "", "the loot has no plot")
	assert_eq(GuideModel.target({}, _levels()), "", "no guide, no plot")

func test_the_supplies_step_points_at_the_farm_then_the_armory() -> void:
	assert_eq(GuideModel.target(_guide("supplies"), _levels()), "farm")
	assert_eq(GuideModel.target(_guide("supplies"), _levels({"farm": 1})), "armory")
	assert_eq(GuideModel.target(_guide("supplies"), _levels({"farm": 1, "armory": 1})), "armory", "both built: the last one still shows")

func test_a_build_step_is_sent_only_when_the_base_meets_it() -> void:
	assert_false(GuideModel.can_advance(_guide("hq"), _levels(), 0))
	assert_true(GuideModel.can_advance(_guide("hq"), _levels({"hq": 1}), 0))
	assert_false(GuideModel.can_advance(_guide("supplies"), _levels({"farm": 1}), 0), "the armory is not built yet")
	assert_true(GuideModel.can_advance(_guide("supplies"), _levels({"farm": 1, "armory": 1}), 0))
	assert_false(GuideModel.can_advance(_guide("train"), _levels(), GuideModel.RECRUITS - 1))
	assert_true(GuideModel.can_advance(_guide("train"), _levels(), GuideModel.RECRUITS))
	assert_false(GuideModel.can_advance(_guide("wall"), _levels(), 99), "the wall needs the watchtower, not troops")
	assert_false(GuideModel.can_advance(_guide("loot"), _levels({"hq": 1}), 0), "the loot is not a build")
	assert_false(GuideModel.can_advance(_guide("raid"), _levels(), 99), "the raid is fought, not built")
	assert_false(GuideModel.can_advance(_guide("done"), _levels({"hq": 1}), 0))

func test_the_requirements_match_the_golden_fixtures_of_the_rules() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES))
	assert_true(parsed is Dictionary, "guide-fixtures.json missing")
	assert_eq(int(parsed["recruits"]), GuideModel.RECRUITS, "the recruits the train step needs")
	var cases: Array = parsed["cases"]
	assert_gt(cases.size(), 0)
	for c: Dictionary in cases:
		var ok := GuideModel.requirement_met(String(c["step"]), c["levels"], int(c["infantry"]))
		assert_eq(ok, bool(c["ok"]), "%s with %s and %d infantry" % [c["step"], c["levels"], int(c["infantry"])])

func test_every_step_has_its_title_and_reason_in_every_language() -> void:
	for lang in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for step: String in GuideModel.STEPS:
			var g := _guide(step)
			assert_ne(Loc.t(GuideModel.title_key(g)), GuideModel.title_key(g), "%s title for %s" % [lang, step])
			assert_ne(Loc.t(GuideModel.reason_key(g)), GuideModel.reason_key(g), "%s reason for %s" % [lang, step])
		var key := GuideModel.action_key(_guide("raid"))
		assert_ne(Loc.t(key), key, "%s action for the raid" % lang)
		for item: String in GuideModel.LOOT:
			assert_ne(Loc.t("guide.loot.%s" % item), "guide.loot.%s" % item, "%s loot name for %s" % [lang, item])

func test_the_card_has_an_action_only_on_the_raid() -> void:
	for step: String in GuideModel.STEPS:
		var action := GuideModel.action_key(_guide(step))
		assert_eq(action != "", step == "raid", step)
