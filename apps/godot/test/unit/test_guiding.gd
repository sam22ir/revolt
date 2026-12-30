extends GutTest
## The guiding UI: the signs under the top bar, how dangerous a target is, where a goal leads, what builders could do next, and what waits
## in the camp.

const NOW := 1_000_000

func after_each() -> void:
	TranslationServer.set_locale("en")

func _levels(hq := 3) -> Dictionary:
	return {"hq": hq, "farm": 2, "armory": 2, "treasury": 2, "barracks": 2, "hero_hall": 1, "watchtower": 1, "infirmary": 1, "academy": 1}

func _by_id(list: Array) -> Dictionary:
	var out := {}
	for s: Dictionary in list:
		out[s["id"]] = s
	return out

# ------------------------------------------------------------------ signs

func test_idle_hands_are_ready_and_what_is_not_there_yet_is_locked() -> void:
	var s := _by_id(SignModel.signs({}, _levels(1), NOW))
	assert_eq(s["upgrade"]["state"], "idle")
	assert_eq([s["upgrade2"]["state"], s["upgrade2"]["level"]], ["locked", Builders.second_from()])
	assert_eq(s["training"]["state"], "idle")
	assert_eq(s["march"]["state"], "idle")
	var none := _levels(1)
	none["barracks"] = 0
	assert_eq(_by_id(SignModel.signs({}, none, NOW))["training"]["state"], "locked")
	assert_eq(_by_id(SignModel.signs({}, _levels(Builders.second_from()), NOW))["upgrade2"]["state"], "idle")

func test_a_running_job_shows_its_time_and_the_alliance_is_asked_first() -> void:
	var state := {"queue": {"building": "farm", "toLevel": 3, "startedAt": NOW - 1000, "endsAt": NOW + 3000}, "training": {"troop": "infantry", "count": 5, "startedAt": NOW, "endsAt": NOW + 60_000}}
	var s := _by_id(SignModel.signs(state, _levels(), NOW, ["upgrade"]))
	assert_eq([s["upgrade"]["state"], s["upgrade"]["left"]], ["help", 3000])
	assert_almost_eq(float(s["upgrade"]["fraction"]), 0.25, 0.001)
	assert_eq(s["training"]["state"], "busy")
	# A job that is over but not yet cleared by the server is not running, whichever way the clock went.
	assert_eq(_by_id(SignModel.signs(state, _levels(), NOW + 90_000))["upgrade"]["state"], "idle")
	assert_eq(float(_by_id(SignModel.signs(state, _levels(), NOW - 9000))["upgrade"]["fraction"]), 0.0)

func test_the_marches_sign_follows_the_next_thing_on_the_road() -> void:
	var out := {"id": "a", "departAt": NOW - 1000, "arriveAt": NOW + 1000, "returnAt": NOW + 5000}
	var back := {"id": "b", "departAt": NOW - 9000, "arriveAt": NOW - 500, "returnAt": NOW + 500}
	var home := {"id": "c", "departAt": NOW - 9000, "arriveAt": NOW - 5000, "returnAt": NOW - 10}
	var s: Dictionary = _by_id(SignModel.signs({"marches": [out, back, home]}, _levels(), NOW))["march"]
	assert_eq([s["state"], s["count"], s["left"]], ["busy", 2, 500])
	assert_almost_eq(float(s["fraction"]), 0.5, 0.001)

func test_a_signs_words_fit_it_in_every_language() -> void:
	for lang in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for case: Dictionary in [{"state": "idle"}, {"state": "help", "left": 9000}, {"state": "locked", "level": 5}, {"state": "busy", "left": 89 * 60_000}, {"state": "busy", "left": 47 * 3_600_000}, {"state": "busy", "left": 40 * 86_400_000}]:
			var one: HudSign = add_child_autofree(HudSign.new("upgrade", "hammer"))
			one.show_sign({"id": "upgrade", "icon": "hammer", "left": 0, "fraction": 0.3, "count": 0, "level": 0}.merged(case, true))
			var l := one._word
			assert_ne(l.text, "")
			assert_lte(l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x, l.size.x, "%s %s" % [lang, l.text])

func test_short_times_round_up() -> void:
	assert_eq(SignModel.short_time(400.0), "1 s")
	assert_eq(SignModel.short_time(61_000.0), "2 min")
	assert_eq(SignModel.short_time(100 * 60_000.0), "2 h")

func test_everything_hangs_from_the_beam_in_both_directions() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var top: HudTop = add_child_autofree(HudTop.new())
		top.size.x = 1080.0
		await wait_process_frames(3)
		assert_eq(top.get_combined_minimum_size().y, HudTop.HEIGHT)
		var screen := Rect2(0, 0, 1080, HudTop.HEIGHT + 4.0)
		var chip := Rect2(top.chip.position, top.chip.size)
		assert_true(screen.encloses(chip), lang)
		assert_eq(chip.position.x < 100.0, lang == "en")
		var last := chip
		for id in SignModel.IDS:
			var one: HudSign = top.signs[id]
			var box := Rect2(one.position, one.size)
			assert_true(screen.encloses(box), "%s %s" % [lang, id])
			assert_false(box.grow(-2.0).intersects(last), "%s %s stands clear of its neighbour" % [lang, id])
			assert_gte(minf(box.size.x, box.size.y), HudTheme.px(UiKit.TAP), "a thumb's target")
			last = box
		for id: String in ["food", "materiel", "funds", "support"]:
			var cell: ResourceCell = top.cells[id]
			assert_true(screen.encloses(Rect2(cell.position, cell.size)), id)
			assert_false(Rect2(cell.position, cell.size).intersects(Rect2(top.chip.position + top.chip._medal.position, Vector2(top.chip._medal.size.x, 90.0)).grow(-6.0)), "%s %s is clear of the medallion" % [lang, id])

func test_a_tapped_sign_says_which_and_how_it_stands() -> void:
	var top: HudTop = add_child_autofree(HudTop.new())
	top.set_signs(SignModel.signs({}, _levels(1), NOW))
	watch_signals(top)
	(top.signs["training"] as HudSign).button().pressed.emit()
	assert_signal_emitted_with_parameters(top, "sign_pressed", ["training", "idle"])
	(top.signs["upgrade2"] as HudSign).button().pressed.emit()
	assert_signal_emitted_with_parameters(top, "sign_pressed", ["upgrade2", "locked"])

# ------------------------------------------------------------------ what next

func test_idle_builders_are_sent_to_the_lowest_building_they_can_raise() -> void:
	var rich := {"food": 1e6, "materiel": 1e6, "funds": 1e6, "support": 1e6, "water": 1e6, "fuel": 1e6}
	var next := AdviceModel.next_upgrade(_levels(), rich, null)
	assert_has(["hero_hall", "watchtower", "infirmary", "academy"], next)
	var even := {}
	for id: String in _levels():
		even[id] = 2
	assert_eq(AdviceModel.next_upgrade(even, rich, null), "hq", "it holds the others back")
	assert_ne(AdviceModel.next_upgrade(_levels(), {}, null), "", "with nothing in store, the one that lacks the least")

func test_what_holds_a_building_back_has_a_way_there() -> void:
	assert_eq(AdviceModel.held_by("hq_gate"), "hq")
	assert_eq(AdviceModel.held_by("insufficient"), "")
	var panel: BuildingPanel = add_child_autofree(BuildingPanel.new())
	panel.open_for("farm", "upgrade")
	var levels := _levels(2)
	panel.update_model(BuildingPanelModel.build("farm", levels, {"food": 1e6, "materiel": 1e6, "funds": 1e6}, null, NOW), "")
	watch_signals(panel)
	var go := panel.find_child("GoTo", true, false) as Button
	assert_not_null(go)
	go.pressed.emit()
	assert_signal_emitted_with_parameters(panel, "goto_requested", ["hq"])

func test_every_unfinished_goal_leads_somewhere() -> void:
	for id: String in ["daily_build", "daily_train", "daily_fight", "daily_help", "daily_tactic", "daily_harvest", "daily_village", "daily_hero", "weekly_fight", "weekly_build", "weekly_village", "push_build", "push_train", "push_fight"]:
		assert_false(GoalModel.of_mission(id).is_empty(), id)
	for bg: String in Balance.data()["story"]:
		for chapter: Dictionary in Balance.data()["story"][bg]:
			for o: Dictionary in chapter["objectives"]:
				if not o["kind"] in ["sweeps_survived"]:
					assert_false(GoalModel.of_objective(o).is_empty(), String(o["kind"]))

# ------------------------------------------------------------------ danger

func test_the_estimate_agrees_with_the_rules() -> void:
	# data/display-fixtures.json: what `neededFighters` says with the plan that suits the target and no heroes.
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/display-fixtures.json"))["needed"]
	assert_gt(cases.size(), 10)
	for c: Dictionary in cases:
		var guess := DangerModel.needed_for(int(c["defenders"]), "strong")
		assert_almost_eq(float(guess), float(c["needed"]), maxf(1.0, float(c["needed"]) * 0.03), "level %d" % c["level"])

func test_a_target_is_easy_even_or_hard_by_who_is_at_home() -> void:
	var npc := {"id": "n1", "kind": "patrol", "level": 4, "x": 1, "y": 1}
	var need := int(DangerModel.of(npc, 1, {})["needed"])
	assert_eq(DangerModel.of(npc, need * 2, {})["tone"], "easy")
	assert_eq(DangerModel.of(npc, need, {})["tone"], "even")
	assert_eq(DangerModel.of(npc, need / 2, {})["tone"], "hard")
	assert_eq(DangerModel.of(npc, 0, {})["tone"], "hard", "nobody at home")
	assert_lt(int(DangerModel.of(npc, 10, {"ambush": 1.5, "night": 1.5, "assault": 1.5})["needed"]), need, "good heroes ask for fewer")
	assert_true(DangerModel.of({"id": "f", "kind": "fortified_line", "level": LadderModel.fort_level()}, 100, {}).is_empty(), "a fortress is for alliances")

func test_a_winnable_target_goes_in_one_tap_and_a_hopeless_one_does_not() -> void:
	for home in [500, 3]:
		var panel: TilePanel = add_child_autofree(TilePanel.new())
		panel.home = {"infantry": home}
		panel.show_tile(Vector2i(8, 8))
		panel.update_view({"size": 64, "terrainSeed": 1, "bases": [], "hqs": [], "npcs": [{"id": "n1", "kind": "patrol", "level": 4, "x": 8, "y": 8, "region": 1}]}, "plain", "")
		watch_signals(panel)
		var quick := panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("danger.quick"))
		assert_eq(quick.size(), 1 if home == 500 else 0)
		if home == 500:
			quick[0].pressed.emit()
			assert_signal_emitted(panel, "quick_requested")

# ------------------------------------------------------------------ the camp

func _camp(more := {}) -> Dictionary:
	return {"people": true, "built": ["hq", "farm", "infirmary", "hero_hall"], "looks": {}, "piles": {}}.merged(more, true)

func test_the_camp_shows_what_waits_and_a_tap_finds_it() -> void:
	assert_eq(CampMarks.list(_camp(), NOW), [])
	var all := _camp({"letters": 1, "recruits": 20, "care": true, "piles": {"food": "full"}})
	assert_eq(CampMarks.list(all, NOW).map(func(m: Dictionary) -> String: return m["what"]), ["letter", "recruits", "care"])
	assert_eq(CampMarks.recruits(all, NOW).size(), 5)
	for m: Dictionary in CampMarks.list(all, NOW):
		assert_eq(CampMarks.hit(all, NOW, m["at"]), m["what"])
	assert_eq(CampMarks.hit(all, NOW, CampPlaces.spot("radio")), "radio")
	assert_eq(CampMarks.hit(all, NOW, CampPlaces.piles()["food"]), "pile:food")
	assert_eq(CampMarks.hit(_camp(), NOW, CampPlaces.spot("letter")), "", "no letter, no messenger")
	assert_eq(CampMarks.hit({}, NOW, CampPlaces.spot("radio")), "", "another country's camp has no radio")

func test_rabah_waits_on_the_road_with_a_letter() -> void:
	var here := func(s: Dictionary) -> Vector2: return CampPeople.figures(s, NOW).filter(func(f: Dictionary) -> bool: return f["id"] == "who:rabah")[0]["at"]
	assert_eq(here.call(_camp({"letters": 1})), CampPlaces.spot("letter"))

func test_the_words_exist_in_every_language() -> void:
	for lang in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for key: String in ["goto.building", "goto.village", "goto.go", "goto.look", "danger.easy", "danger.even", "danger.hard", "danger.need", "danger.quick", "danger.choose", "radio.title", "radio.quiet", "paper.name", "paper.share", "paper.keep"]:
			assert_ne(Loc.t(key), key, "%s in %s" % [key, lang])

func test_the_free_regions_line_is_not_on_every_card() -> void:
	var calm := {"text": "x", "danger": false}
	var close := {"text": "x", "danger": true}
	assert_true(TilePanel.tells_region("freed", calm))
	for kind in ["empty", "village", "npc", "site", "own", "neighbour", "hq", "camp"]:
		assert_false(TilePanel.tells_region(kind, calm), kind)
	assert_true(TilePanel.tells_region("own", close), "the army is close: the camp says so")
	assert_false(TilePanel.tells_region("village", close))
	assert_false(TilePanel.tells_region("freed", {}))

func test_training_healing_and_lessons_have_a_bar_over_their_building() -> void:
	var state := {"training": {"startedAt": 0, "endsAt": 1000}, "healing": {"startedAt": 200, "endsAt": 1000}, "study": null}
	var jobs := CampJobs.list(state, 600.0)
	assert_eq(jobs.map(func(j: Dictionary) -> String: return j["building"]), ["barracks", "infirmary"])
	assert_almost_eq(float(jobs[0]["share"]), 0.6, 0.001)
	assert_almost_eq(float(jobs[1]["share"]), 0.5, 0.001)
	assert_eq(float(jobs[1]["left"]), 400.0)
	assert_eq(CampJobs.list(state, 1000.0), [], "over: nothing to show")
	assert_eq(CampJobs.list({}, 0.0), [])
	for j: Dictionary in jobs:
		assert_not_null(HudIcon.load_texture(j["icon"]))
