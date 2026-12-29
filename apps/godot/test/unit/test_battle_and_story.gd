extends GutTest
## The battle picture (scripts/battle) tells what the server's report says, and Kaddour's story talk (scripts/people/story_talk.gd).

func after_each() -> void:
	TranslationServer.set_locale("en")

func _report(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % path))["reports"][0]

func _made(sent: int, lost: int, wounded: int, foes: int, killed: int, result: String) -> Dictionary:
	return {"id": "r%d-%d" % [sent, foes], "result": result, "sent": {"infantry": sent}, "lost": {"infantry": lost}, "wounded": {"infantry": wounded}, "survivors": {"infantry": sent - lost - wounded},
		"defenders": {"infantry": foes}, "defendersKilled": {"infantry": killed}, "rounds": 3, "heroes": ["mountain_guide"]}

func _side(plan: Dictionary, side: String) -> Array:
	return plan["fighters"].filter(func(f: Dictionary) -> bool: return f["side"] == side)

func _fallen(list: Array) -> int:
	return list.filter(func(f: Dictionary) -> bool: return float(f["falls"]) >= 0.0).size()

func test_real_reports_play_and_end_as_the_server_said() -> void:
	for path: String in ["captured-march-report", "captured-rally-report"]:
		var r := _report(path)
		var plan := BattleModel.plan(r)
		assert_eq(plan["win"], r["result"] == "victory", path)
		assert_between(float(plan["seconds"]), 6.0, 13.0, "short")
		assert_eq(plan, BattleModel.plan(r), "the same every time")

func test_the_figures_follow_the_numbers() -> void:
	var plan := BattleModel.plan(_made(100, 10, 20, 50, 50, "victory"))
	assert_eq(_fallen(_side(plan, "theirs")), _side(plan, "theirs").size(), "all of them beaten")
	assert_between(_fallen(_side(plan, "ours")), 1, _side(plan, "ours").size() - 1)
	assert_eq(_fallen(_side(BattleModel.plan(_made(30, 0, 0, 7, 7, "victory")), "ours")), 0, "nobody hurt, nobody falls")
	assert_eq(_fallen(_side(BattleModel.plan(_made(2000, 1, 0, 7, 7, "victory")), "ours")), 1, "one is never rounded away")
	assert_eq(_side(BattleModel.plan(_made(1, 0, 0, 1, 1, "victory")), "ours").size(), 1)
	for n in range(1, 5000, 37):
		assert_between(BattleModel.drawn(n), 1, BattleModel.MAX_DRAWN)

func test_no_fight_is_shown_where_there_was_none() -> void:
	assert_eq(BattleModel.plan(_made(30, 0, 0, 0, 0, "target_gone")), {})
	assert_eq(BattleModel.plan({}), {})
	assert_false(BattleModel.can_show({"result": "victory", "sent": "x"}))

func test_every_moment_can_be_drawn_and_falls_happen_during_the_fight() -> void:
	var plan := BattleModel.plan(_made(60, 12, 48, 75, 33, "defeat"))
	for f: Dictionary in plan["fighters"]:
		if float(f["falls"]) >= 0.0:
			assert_between(float(f["falls"]), float(plan["fight_at"]), float(plan["end_at"]))
		for i in 130:
			var p := BattleModel.pose(plan, f, i * 0.1)
			assert_true((p["at"] as Vector2).is_finite())
			assert_has(FigureLibrary.clips_of(f["kind"]), p["clip"])
			assert_between(float(p["alpha"]), 0.0, 1.0)

func test_the_scene_plays_through_and_says_what_it_cost() -> void:
	var scene := BattleScene.new()
	scene.theme = HudTheme.build()
	add_child_autofree(scene)
	watch_signals(scene)
	assert_false(scene.open(_made(30, 0, 0, 0, 0, "target_gone")))
	assert_true(scene.open(_made(60, 12, 48, 75, 33, "defeat")))
	for i in 140:
		scene._process(0.1)
	assert_true(scene.is_over())
	assert_string_contains(scene._words.text, "12")
	scene._more.pressed.emit()
	assert_signal_emitted_with_parameters(scene, "report_requested", ["r60-75"])
	assert_false(scene.is_open())
	for place: String in BattlePlaces.ids():
		assert_true(ResourceLoader.exists(BattlePlaces.path(place)), place)

func test_each_kind_of_fight_has_its_own_ground() -> void:
	var r := _made(60, 5, 5, 40, 40, "victory")
	for want: Array in [["convoy", "road"], ["outpost", "post"], ["garrison", "fort"], ["fortified_line", "fortress"], ["patrol", "pass"]]:
		r["target"] = {"kind": want[0], "level": 3, "x": 5, "y": 5}
		assert_eq(BattlePlaces.of(r), want[1])
		assert_eq(BattleModel.plan(r)["place"], want[1])
		assert_ne(Loc.t("fight.place." + String(want[1])), "fight.place." + String(want[1]))
	assert_eq(BattlePlaces.of(r, {"terrain": "forest", "down": 0.9}), "forest")
	assert_eq(BattlePlaces.of(r, {"terrain": "plain", "down": 0.9}), "desert")
	r["sweep"] = {"choice": "defend", "stolen": {}}
	assert_eq(BattlePlaces.of(r), "camp")

func test_the_bars_end_on_the_reports_own_numbers() -> void:
	var plan := BattleModel.plan(_made(60, 5, 12, 75, 33, "defeat"))
	assert_eq(BattleModel.standing(plan, "ours", 0.0), 60)
	assert_eq(BattleModel.standing(plan, "theirs", 0.0), 75)
	assert_eq(BattleModel.standing(plan, "ours", 99.0), 43)
	assert_eq(BattleModel.standing(plan, "theirs", 99.0), 42)

func test_a_gate_gives_way_only_to_a_victory_and_the_leader_falls_last() -> void:
	for result: String in ["victory", "defeat"]:
		var r := _made(200, 10, 20, 120, 120 if result == "victory" else 30, result)
		r["target"] = {"kind": "garrison", "level": 10, "x": 5, "y": 5}
		var plan := BattleModel.plan(r)
		assert_eq((plan["blasts"] as Array).any(func(b: Dictionary) -> bool: return b["gate"]), result == "victory")
		var chief: Dictionary = _side(plan, "theirs")[0]
		assert_eq(chief["kind"], "officer")
		for f: Dictionary in _side(plan, "theirs"):
			assert_true(float(chief["falls"]) < 0.0 or float(f["falls"]) <= float(chief["falls"]))
		assert_eq(_side(plan, "ours")[0]["kind"], "champion")

func test_what_it_cost_reads_in_every_language() -> void:
	for lang: String in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for key: String in ["watch", "won", "lost", "fallen", "wounded", "unhurt", "home", "report"]:
			assert_ne(Loc.t("battle." + key), "battle." + key, lang)
		assert_false(BattleScene.words(BattleModel.plan(_made(60, 12, 48, 75, 33, "defeat"))).contains("{"), lang)

func _state(chapter: int, hq: int) -> Dictionary:
	return {"story": {"chapter": chapter, "victories": 0}, "levels": {"hq": hq}, "troops": {}, "marches": []}

func test_a_chapter_is_news_once_and_ready_when_its_work_is_done() -> void:
	assert_eq(StoryTalk.state_of({}, "algeria", 0), "")
	assert_eq(StoryTalk.state_of(_state(0, 0), "algeria", 0), "news")
	assert_eq(StoryTalk.state_of(_state(0, 0), "algeria", 1), "", "told")
	assert_eq(StoryTalk.state_of(_state(0, 30), "algeria", 1), "ready")
	assert_eq(StoryTalk.state_of(_state(1, 0), "algeria", 1), "news", "the next chapter")

func test_the_talk_has_the_chapters_own_scenes_and_what_to_do() -> void:
	var pages := StoryTalk.pages(_state(0, 0), "algeria")
	var chapter := StoryModel.current(_state(0, 0), "algeria")
	assert_eq(pages.size(), int(chapter["scenes"]) + 2)
	for p: Dictionary in pages:
		assert_false(String(p["text"]).begins_with("story."), p["text"])
	assert_eq(StoryTalk.pages(_state(0, 30), "algeria").size(), 1)
	assert_eq(StoryTalk.pages(_state(99, 1), "algeria"), [])

func test_the_card_shows_all_the_words_before_it_turns() -> void:
	var card := TalkCard.new()
	add_child_autofree(card)
	watch_signals(card)
	card.open(StoryTalk.pages(_state(0, 0), "algeria"))
	assert_eq(card.page(), 0)
	card.advance()
	assert_eq(card.page(), 0, "the first tap shows the rest")
	card.advance()
	assert_eq(card.page(), 1)
	for i in 20:
		card.advance()
	assert_false(card.is_open())
	assert_signal_emit_count(card, "finished", 1)
