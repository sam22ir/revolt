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
	return plan["soldiers"].filter(func(s: Dictionary) -> bool: return s["side"] == side)

func _down(list: Array) -> int:
	return list.filter(func(s: Dictionary) -> bool: return float(s["down"]) >= 0.0).size()

func test_real_reports_play_and_end_as_the_server_said() -> void:
	for path: String in ["captured-march-report", "captured-rally-report"]:
		var r := _report(path)
		var plan := BattleModel.plan(r)
		assert_eq(plan["win"], r["result"] == "victory", path)
		assert_between(float(plan["seconds"]), 10.0, 20.0, "short")
		assert_eq(plan.hash(), BattleModel.plan(r).hash(), "the same every time")

func test_who_is_seen_is_who_was_sent() -> void:
	var r := _made(90, 4, 20, 170, 170, "victory")
	r["sent"] = {"infantry": 90, "scout": 60, "saboteur": 50}
	r["lost"] = {"infantry": 4, "saboteur": 2}
	r["wounded"] = {"infantry": 20, "scout": 6}
	r["heroes"] = ["mountain_guide", "line_breaker", "field_medic"]
	var ours := _side(BattleModel.plan(r), "ours")
	var count := func(kind: String) -> int: return ours.filter(func(s: Dictionary) -> bool: return s["kind"] == kind).size()
	assert_eq(count.call("champion"), 3, "every hero who went")
	assert_gt(count.call("fighter"), count.call("marksman"))
	assert_gt(count.call("marksman"), 0)
	assert_gt(count.call("sapper"), 0)
	for s: Dictionary in ours:
		if s["kind"] == "champion":
			assert_false(s["falls"], "heroes come home")
	# A few are drawn one for one; a larger army looks larger.
	for n in range(1, 11):
		assert_eq(_side(BattleModel.plan(_made(n, 0, 0, n, n, "victory")), "theirs").size(), n)
	var uneven := BattleCast.sides(300, 30)
	assert_gt(uneven.x, uneven.y * 4)
	assert_eq(BattleCast.sides(5000, 1).y, 1)
	assert_eq(BattleCast.share({"infantry": 990, "scout": 1}, 8), {"infantry": 7, "scout": 1}, "nobody who was sent is left out")

func test_the_falls_follow_the_numbers_of_each_kind() -> void:
	var plan := BattleModel.plan(_made(100, 10, 20, 50, 50, "victory"))
	assert_eq(_down(_side(plan, "theirs")), _side(plan, "theirs").size(), "all of them beaten")
	assert_between(_down(_side(plan, "ours")), 1, _side(plan, "ours").size() - 1)
	assert_eq(_down(_side(BattleModel.plan(_made(30, 0, 0, 7, 7, "victory")), "ours")), 0, "nobody hurt, nobody falls")
	assert_eq(_down(_side(BattleModel.plan(_made(2000, 1, 0, 7, 7, "victory")), "ours")), 1, "one is never rounded away")
	var r := _made(40, 0, 0, 30, 30, "victory")
	r["sent"] = {"infantry": 40, "scout": 20}
	r["wounded"] = {"scout": 9}
	for s: Dictionary in _side(BattleModel.plan(r), "ours"):
		if float(s["down"]) >= 0.0:
			assert_eq(s["troop"], "scout", "only those who were hurt")
			assert_true(s["rises"], "the wounded get up when it is over")

func test_no_fight_is_shown_where_there_was_none() -> void:
	assert_eq(BattleModel.plan(_made(30, 0, 0, 0, 0, "target_gone")), {})
	assert_eq(BattleModel.plan({}), {})
	assert_false(BattleModel.can_show({"result": "victory", "sent": "x"}))

func test_every_moment_of_every_plan_can_be_drawn() -> void:
	var cases := []
	for how: Array in [["", ""], ["ambush", "moving"], ["night", "camped"], ["assault", "dug_in"]]:
		for result: String in ["victory", "defeat"]:
			var r := _made(60, 12, 20 if result == "victory" else 48, 75, 75 if result == "victory" else 33, result)
			r["sent"] = {"infantry": 30, "scout": 15, "saboteur": 15}
			r["lost"] = {"infantry": 6, "scout": 3, "saboteur": 3}
			r["wounded"] = {"infantry": 10, "scout": 5, "saboteur": 5} if result == "victory" else {"infantry": 24, "scout": 12, "saboteur": 12}
			r["tactic"] = how[0]
			r["posture"] = how[1]
			r["target"] = {"kind": "garrison" if how[0] != "ambush" else "convoy", "level": 9, "x": 5, "y": 5}
			cases.append(r)
	var sweep := _made(80, 4, 9, 60, 60, "victory")
	sweep["sweep"] = {"choice": "defend", "stolen": {}}
	cases.append(sweep)
	for r: Dictionary in cases:
		var plan := BattleModel.plan(r)
		var label := "%s %s %s" % [plan["place"], plan["tactic"], r["result"]]
		for s: Dictionary in plan["soldiers"]:
			assert_eq(float(s["down"]) >= 0.0, s["falls"], "%s: who should fall, falls" % label)
			if s["falls"]:
				assert_between(float(s["down"]), float(plan["fight_at"]), float(plan["end_at"]), label)
			var t := 0.0
			while t < float(plan["seconds"]):
				var p := BattleModel.pose(plan, s, t)
				if not (p["at"] as Vector2).is_finite() or not FigureLibrary.clips_of(s["kind"]).has(p["clip"]) or float(p["alpha"]) < 0.0 or float(p["alpha"]) > 1.0:
					fail_test("%s: %s at %.1f: %s" % [label, s["kind"], t, p])
					return
				t += 0.25
		for list: String in ["shots", "blasts", "throws", "blows", "smokes"]:
			var last := -1.0
			for e: Dictionary in plan[list]:
				assert_gte(float(e["at"]), last, "%s: %s in order" % [label, list])
				last = float(e["at"])

func test_they_shoot_from_behind_cover() -> void:
	var plan := BattleModel.plan(_made(60, 5, 12, 60, 60, "victory"))
	assert_gt((plan["shots"] as Array).size(), 30)
	assert_gt((plan["covers"] as Array).size(), 8)
	assert_true((plan["shots"] as Array).any(func(s: Dictionary) -> bool: return s["what"] == "chip"), "some strike the cover")
	for s: Dictionary in plan["shots"]:
		var up: bool = (s["to"] as Vector2).y < (s["from"] as Vector2).y
		if float(s["at"]) < float(plan["charge_at"]):
			assert_eq(up, s["side"] == "ours", "ours fire up the field, theirs down it")
	# In the firefight nobody stands about in the open: they are down, up to fire, or on the way to the next cover.
	for s: Dictionary in plan["soldiers"]:
		var p := BattleModel.pose(plan, s, float(plan["fight_at"]) + 1.5)
		assert_has(["crouch", "shoot", "reload", "fall", "hit", "throw", "walk"], p["clip"], s["kind"])
		if s["side"] == "ours" and float(s["down"]) < 0.0:
			var behind := (plan["covers"] as Array).any(func(c: Dictionary) -> bool: return (c["at"] as Vector2).distance_to(p["at"]) < 120.0)
			assert_true(behind, "near something to hide behind")

func test_an_ambush_waits_and_a_dug_in_enemy_is_already_behind_cover() -> void:
	var r := _made(60, 2, 5, 40, 40, "victory")
	r["tactic"] = "ambush"
	r["posture"] = "moving"
	r["target"] = {"kind": "convoy", "level": 5, "x": 5, "y": 5}
	var plan := BattleModel.plan(r)
	for s: Dictionary in _side(plan, "ours"):
		assert_eq(BattleModel.pose(plan, s, 1.0)["clip"], "crouch", "ours lie in wait")
	assert_true(_side(plan, "theirs").all(func(s: Dictionary) -> bool: return BattleModel.pose(plan, s, 1.0)["clip"] == "walk"), "theirs walk into it")
	r["tactic"] = "assault"
	r["posture"] = "dug_in"
	plan = BattleModel.plan(r)
	for s: Dictionary in _side(plan, "theirs"):
		assert_eq(BattleModel.pose(plan, s, 0.5)["clip"], "crouch")

func test_the_scene_plays_through_and_says_what_it_cost() -> void:
	var scene := BattleScene.new()
	scene.theme = HudTheme.build()
	add_child_autofree(scene)
	watch_signals(scene)
	assert_false(scene.open(_made(30, 0, 0, 0, 0, "target_gone")))
	var r := _made(60, 12, 48, 75, 33, "defeat")
	r["loot"] = {"food": 40}
	assert_true(scene.open(r))
	for i in 260:
		scene._process(0.1)
	assert_true(scene.is_over())
	assert_string_contains(scene._words.text, "12")
	assert_true(scene._loot.visible)
	scene._again.pressed.emit()
	assert_false(scene.is_over(), "from the beginning")
	scene._hud._skip.pressed.emit()
	for i in 20:
		scene._process(0.1)
	assert_true(scene.is_over(), "skipped to who held the ground")
	scene._more.pressed.emit()
	assert_signal_emitted_with_parameters(scene, "report_requested", ["r60-75"])
	assert_false(scene.is_open())

func test_every_ground_has_all_that_the_land_says() -> void:
	assert_eq(BattlePlaces.ids().size(), 8)
	for ground: String in BattlePlaces.grounds():
		for path: String in BattleGround.pictures(ground):
			assert_true(ResourceLoader.exists(path), path)
		var g := BattlePlaces.facts(ground)
		var land := BattlePlaces.land_of(ground)
		assert_true(ResourceLoader.exists(BattleWild.sheet_path(land)), land)
		for line: String in g["cover"]:
			for piece: String in g["cover"][line]:
				assert_true(BattleStage.pieces()["pieces"].has(piece), piece)
		for tree: Array in g["trees"]:
			assert_true(BattleWild.stock(land)["pieces"].has(tree[0]), "%s in %s" % [tree[0], ground])
		for tuft: Array in g["grass"]:
			assert_true(BattleWild.stock(land)["pieces"].has(BattleWild.tuft(tuft[1], g["air"])), ground)
		assert_lt(float(g["theirs"]), float(g["mid"]))
		assert_lt(float(g["mid"]), float(g["ours"]))
		assert_eq(bool(g.get("blast") != null), g.has("after"), "%s: what blows up is seen blown up" % ground)
	for piece: String in BattleGround.CRATERS:
		assert_true(BattleStage.pieces()["pieces"].has(piece), piece)

func test_every_land_has_its_own_ground_where_it_differs() -> void:
	for land: String in ["vietnam", "island"]:
		for place: String in ["pass", "road", "post", "fort", "camp", "forest"]:
			var own := BattlePlaces.key(place, land)
			assert_eq(own, "%s_%s" % [place, land])
			assert_eq(BattlePlaces.land_of(own), land)
			for line: String in ["theirs", "mid", "ours"]:
				assert_eq(BattlePlaces.facts(own)[line], BattlePlaces.facts(place)[line])
		assert_eq(BattlePlaces.key("fortress", land), "fortress", "the same dark walls everywhere")
	assert_eq(BattlePlaces.key("pass", LandLook.FIRST), "pass")
	var r := _made(60, 5, 5, 40, 40, "victory")
	r["target"] = {"kind": "patrol", "level": 3, "x": 5, "y": 5}
	assert_eq(BattleModel.plan(r, {"land": "island", "terrain": "plain", "down": 0.9})["ground"], "pass_island", "only the first land has dunes")

func test_a_blast_bends_the_trees_away_and_they_come_to_rest() -> void:
	var plan := {"blasts": [{"at": 10.0, "pos": Vector2(300, 400), "gate": false}]}
	var still := {"blasts": []}
	for side: float in [-1.0, 1.0]:
		var at := Vector2(300 + 120 * side, 400)
		var pushed := BattleWild.lean(plan, at, 10.1, 1.0) - BattleWild.lean(still, at, 10.1, 1.0)
		assert_gt(pushed * side, 0.03, "away from it")
		assert_almost_eq(BattleWild.lean(plan, at, 12.0, 1.0), BattleWild.lean(still, at, 12.0, 1.0), 0.0001)
	for i in 50:
		assert_lt(absf(BattleWild.lean(still, Vector2(i * 15, i * 20), i * 0.7, 1.0)), 0.06, "a wind, not a storm")

func test_twice_as_fast_takes_half_as_long() -> void:
	var took := []
	for fast: bool in [false, true]:
		BattleScene._fast = fast
		var scene := BattleScene.new()
		scene.theme = HudTheme.build()
		add_child_autofree(scene)
		scene.open(_made(30, 1, 2, 20, 20, "victory"))
		var n := 0
		while not scene.is_over() and n < 400:
			scene._process(0.1)
			n += 1
		took.append(n)
	BattleScene._fast = false
	assert_lt(int(took[1]), int(took[0]) * 0.65)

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
	assert_true(BattleModel.plan(r)["held"], "at home it is the army that comes")

func test_the_bars_end_on_the_reports_own_numbers() -> void:
	var r := _made(60, 5, 12, 75, 33, "defeat")
	r["sent"] = {"infantry": 40, "scout": 20}
	r["lost"] = {"infantry": 3, "scout": 2}
	r["wounded"] = {"infantry": 8, "scout": 4}
	var plan := BattleModel.plan(r)
	assert_eq(BattleModel.standing(plan, "ours", 0.0), 60)
	assert_eq(BattleModel.standing(plan, "theirs", 0.0), 75)
	assert_eq(BattleModel.standing(plan, "ours", 99.0), 43)
	assert_eq(BattleModel.standing(plan, "theirs", 99.0), 42)
	assert_eq(BattleModel.standing(plan, "ours", 99.0, "infantry"), 29)
	assert_eq(BattleModel.standing(plan, "ours", 99.0, "scout"), 14)

func test_only_saboteurs_open_a_gate_and_the_officer_falls_last() -> void:
	for with_them: bool in [true, false]:
		for result: String in ["victory", "defeat"]:
			var r := _made(200, 10, 20, 120, 120 if result == "victory" else 30, result)
			if with_them:
				r["sent"] = {"infantry": 150, "saboteur": 50}
			r["target"] = {"kind": "garrison", "level": 10, "x": 5, "y": 5}
			var plan := BattleModel.plan(r)
			assert_eq((plan["blasts"] as Array).any(func(b: Dictionary) -> bool: return b["gate"]), result == "victory" and with_them)
			var chief: Dictionary = _side(plan, "theirs")[0]
			assert_eq(chief["kind"], "officer")
			if result == "victory":
				for s: Dictionary in _side(plan, "theirs"):
					assert_lte(float(s["down"]), float(chief["down"]))
			assert_eq(_side(plan, "ours")[0]["kind"], "champion")

func test_the_camera_never_shows_the_edge_of_the_picture() -> void:
	for place: String in BattlePlaces.ids():
		var plan := BattleModel.plan(_made(60, 5, 12, 60, 60, "victory")).merged({"place": place, "ground": place, "held": place == "camp"}, true)
		var keys := BattleCamera.keys(plan)
		for screen: Vector2 in [Vector2(1080, 2400), Vector2(720, 1280), Vector2(1600, 1200)]:
			for i in 40:
				var view := BattleCamera.view(keys, i * 0.5, screen, BattlePlaces.world(place), Vector2(20, -20))
				var box := view * Rect2(Vector2.ZERO, BattlePlaces.world(place))
				assert_true(box.grow(0.5).encloses(Rect2(Vector2.ZERO, screen)), "%s on %s" % [place, screen])

func test_what_it_cost_reads_in_every_language() -> void:
	for lang: String in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for key: String in ["watch", "won", "lost", "fallen", "wounded", "unhurt", "home", "report", "again"]:
			assert_ne(Loc.t("battle." + key), "battle." + key, lang)
		for key: String in ["charge", "gate", "skip", "spotted", "ambush", "cover", "hold", "forward"]:
			assert_ne(Loc.t("fight." + key), "fight." + key, lang)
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
