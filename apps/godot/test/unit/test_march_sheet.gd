extends GutTest
## MarchSheet: the rows and hero places follow the base, Send is on only for a march the rules allow, a refusal shows under it, and a march
## that left closes the sheet. Runs on a fake Api; the server's verdict is the reply it is given.

class FakeApi:
	extends RefCounted
	var token := "t"
	var posted: Array = []
	var replies: Array = []
	## The lookouts' advice; null for a server that has none. Asked by itself whenever the sheet opens, so it is not among `posted`.
	var best: Variant = null
	func get_json(_path: String) -> Dictionary:
		await (Engine.get_main_loop() as SceneTree).process_frame
		return {"ok": false, "status": 0, "data": null}
	func post_json(path: String, body: Variant = {}) -> Dictionary:
		if path == "/v1/scout/best":
			await (Engine.get_main_loop() as SceneTree).process_frame
			return {"ok": best != null, "status": 200 if best != null else 404, "data": best}
		posted.append(body)
		await (Engine.get_main_loop() as SceneTree).process_frame
		return replies.pop_front() if not replies.is_empty() else {"ok": false, "status": 0, "data": null}

const NPC := {"id": "n1", "kind": "patrol", "level": 1, "x": 13, "y": 14, "region": 1}

func _state(marches: Array = []) -> Dictionary:
	return {"resources": {}, "levels": {"hero_hall": 2}, "lastUpdated": 1, "troops": {"infantry": 10},
		"heroes": {"owned": {"hill_commander": {"level": 1, "shards": 0}, "dock_foreman": {"level": 2, "shards": 0}}, "pity": 0}, "marches": marches}

func _sheet(state: Dictionary, api := FakeApi.new()) -> Array:
	var session := Session.new(api, Clock.new())
	session.apply({"state": state, "now": 5})
	var sheet: MarchSheet = add_child_autofree(MarchSheet.new())
	sheet.setup(session)
	sheet.open(NPC, Vector2i(10, 10))
	return [sheet, session, api]

func _texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)

func _button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null

func _tap(on: Control) -> void:
	var at := on.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
		await wait_process_frames(2)

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_it_opens_with_nothing_picked_and_send_off() -> void:
	var pair := _sheet(_state())
	var sheet: MarchSheet = pair[0]
	assert_true(sheet.is_open())
	assert_true(_button(sheet, Loc.t("march.send")).disabled)
	assert_true(_texts(sheet).has(Loc.t("reason.no_troops")), "the first reason is named")
	assert_true(_texts(sheet).has(Loc.t("march.atHome", {"count": "10"})))
	assert_true(_texts(sheet).has("—"), "no travel time without troops")

func test_stepping_a_count_gives_the_travel_time_and_carry_and_turns_send_on() -> void:
	var sheet: MarchSheet = _sheet(_state())[0]
	sheet._set_count("infantry", 2)
	assert_false(_button(sheet, Loc.t("march.send")).disabled)
	var want := Fmt.duration(MarchModel.travel_ms(10, 10, 13, 14, {"infantry": 2}))
	assert_true(_texts(sheet).has(want), "5 tiles at 2 a minute")
	assert_true(_texts(sheet).has("40"), "two infantry carry 40")

func test_a_count_never_goes_past_what_is_at_home_or_below_zero() -> void:
	var sheet: MarchSheet = _sheet(_state())[0]
	sheet._set_count("infantry", 99)
	assert_eq(sheet._counts["infantry"], 10)
	sheet._set_count("infantry", -5)
	assert_eq(sheet._counts["infantry"], 0)
	sheet._set_count("infantry", sheet._home("infantry"))
	assert_eq(sheet._counts["infantry"], 10)
	assert_true((sheet._rows["infantry"]["more"] as Button).disabled)

func test_all_slots_in_use_turns_send_off_with_that_reason() -> void:
	var sheet: MarchSheet = _sheet(_state([{}, {}]))[0]
	sheet._set_count("infantry", 1)
	assert_true(_button(sheet, Loc.t("march.send")).disabled)
	assert_true(_texts(sheet).has(Loc.t("reason.too_many_marches")))

func test_a_place_offers_the_free_heroes_and_a_hero_fills_one_place() -> void:
	var sheet: MarchSheet = _sheet(_state())[0]
	sheet._open_picker(0)
	assert_true(sheet._picker.visible)
	assert_eq(sheet._picker.rows().size(), 3, "two heroes and nobody")
	(sheet._picker.rows()[0] as ListRow).pressed.emit()
	assert_false(sheet._picker.visible)
	var lead := String(sheet._picks[0])
	assert_ne(lead, "")
	assert_true(_texts(sheet).has(Loc.t("hero.%s.name" % lead)))
	assert_true(_texts(sheet).any(func(t: String) -> bool: return t.begins_with(Loc.t("march.heroBonus", {"attack": "", "defense": ""}).substr(0, 8))), "the bonus line shows")
	sheet._open_picker(1)
	assert_eq((sheet._picker.rows()[0] as ListRow).find_children("*", "Button", true, false).size(), 0, "the lead cannot be taken again")
	sheet._on_picked(lead)
	assert_eq(sheet._picks[1], "", "nor by any other way")
	sheet._open_picker(0)
	(sheet._picker.rows()[2] as ListRow).pressed.emit()
	assert_eq(sheet._picks[0], "", "nobody again")

func test_a_hero_already_out_is_not_offered() -> void:
	var out := {"heroes": {"lead": "hill_commander", "deputies": [], "levels": {}}}
	var sheet: MarchSheet = _sheet(_state([out]))[0]
	sheet._open_picker(0)
	assert_eq(sheet._picker.rows().size(), 2, "the one hero left and nobody")

func test_with_no_hero_to_send_the_places_cannot_be_tapped() -> void:
	var state := _state()
	state["heroes"]["owned"] = {}
	var sheet: MarchSheet = _sheet(state)[0]
	for slot: Button in sheet._slots:
		assert_true(slot.disabled)

func _sized(sheet: MarchSheet) -> void:
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.size = Vector2(1080, 1770)
	await wait_process_frames(3)

func test_real_taps_pick_a_hero_count_troops_and_send() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": true, "status": 200, "data": {"ok": true, "state": _state([{}]), "now": 9}}]
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	await _sized(sheet)
	await _tap(sheet._rows["infantry"]["more"])
	await _tap(sheet._rows["infantry"]["max"])
	await _tap(sheet._rows["infantry"]["less"])
	assert_eq(sheet._counts["infantry"], 9)
	sheet.scroll.scroll_vertical = 100000
	await wait_process_frames(3)
	await _tap(sheet._slots[0])
	assert_true(sheet._picker.visible)
	await wait_process_frames(2)
	await _tap(sheet._picker.rows()[0])
	assert_false(sheet._picker.visible)
	assert_ne(sheet._picks[0], "")
	await _tap(sheet._submit)
	await wait_until(func() -> bool: return not sheet.is_open(), 5.0)
	assert_eq(int(api.posted[0]["troops"]["infantry"]), 9)
	assert_not_null(api.posted[0]["heroes"])

func test_a_tap_beside_the_picker_changes_nothing() -> void:
	var sheet: MarchSheet = _sheet(_state())[0]
	sheet._picks[0] = "hill_commander"
	sheet._open_picker(0)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	sheet._picker._gui_input(tap)
	assert_false(sheet._picker.visible)
	assert_eq(sheet._picks[0], "hill_commander")

func test_back_closes_it() -> void:
	var sheet: MarchSheet = _sheet(_state())[0]
	sheet.back_button().pressed.emit()
	assert_false(sheet.is_open())

func test_every_kind_of_send_fits_the_width_of_a_phone_and_keeps_its_buttons_in_view() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		for mode in ["march", "rally_start", "rally_join", "harvest"]:
			var state := _state()
			state["troops"] = {"infantry": 12345}
			var session := Session.new(FakeApi.new(), Clock.new())
			session.apply({"state": state, "now": 5})
			var sheet: MarchSheet = add_child_autofree(MarchSheet.new())
			sheet.setup(session)
			var rally := {"id": "r1", "gatherUntil": 60000.0, "arriveAt": 90000.0}
			var target := {"id": "quarry:0", "kind": "quarry", "level": 1, "x": 13, "y": 14, "occupied": false, "mine": false} if mode == "harvest" else NPC
			sheet.open(target, Vector2i(10, 10), mode, rally)
			sheet._picks = ["hill_commander", "dock_foreman", ""]
			sheet._refresh()
			await _sized(sheet)
			var room := 1080.0 - 2.0 * HudTheme.px(PageBackdrop.MARGIN - 2.0)
			assert_lte(sheet.column.get_combined_minimum_size().x, room, "%s %s" % [lang, mode])
			assert_lte(sheet._submit.get_global_rect().end.y, 1770.0, "%s %s" % [lang, mode])
			assert_gt(sheet.scroll.size.y, 600.0, "there is room to scroll in: %s %s" % [lang, mode])

func test_send_posts_the_march_and_closes_the_sheet_when_it_leaves() -> void:
	var api := FakeApi.new()
	var after := _state([{"id": "m1"}])
	after["troops"] = {"infantry": 8}
	api.replies = [{"ok": true, "status": 200, "data": {"ok": true, "state": after, "now": 9}}]
	var pair := _sheet(_state(), api)
	var sheet: MarchSheet = pair[0]
	var sent := [0]
	sheet.sent.connect(func() -> void: sent[0] += 1)
	sheet._set_count("infantry", 2)
	sheet._picks[0] = "hill_commander"
	sheet._on_send()
	await wait_until(func() -> bool: return not sheet.is_open(), 5.0)
	assert_eq(sent[0], 1)
	assert_eq(api.posted.size(), 1)
	var body: Dictionary = api.posted[0]
	assert_eq(body["type"], "march")
	assert_eq(body["target"], "n1")
	assert_eq(int(body["troops"]["infantry"]), 2)
	assert_eq(body["heroes"], {"lead": "hill_commander", "deputies": []})
	assert_eq(int((pair[1] as Session).state["troops"]["infantry"]), 8, "the troops at home are the server's")

func test_a_march_without_heroes_sends_null_heroes() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": true, "status": 200, "data": {"ok": true, "state": _state([{}]), "now": 9}}]
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	sheet._set_count("infantry", 1)
	sheet._on_send()
	await wait_until(func() -> bool: return not sheet.is_open(), 5.0)
	assert_null(api.posted[0]["heroes"])

func test_a_refusal_stays_open_and_names_its_reason() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": true, "status": 200, "data": {"ok": false, "reason": "target_gone", "state": _state(), "now": 9}}]
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	sheet._set_count("infantry", 1)
	sheet._on_send()
	await wait_until(func() -> bool: return _texts(sheet).has(Loc.t("reason.target_gone")), 5.0)
	assert_true(sheet.is_open())
	assert_false(_button(sheet, Loc.t("march.send")).disabled, "it can be tried again")
	sheet._set_count("infantry", 2)
	assert_false(_texts(sheet).has(Loc.t("reason.target_gone")), "changing the troops clears the old refusal")

func test_a_reply_that_is_an_error_reads_as_unreachable() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": false, "status": 500, "data": null}]
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	sheet._set_count("infantry", 1)
	sheet._on_send()
	await wait_until(func() -> bool: return _texts(sheet).has(Loc.t("reason.unreachable")), 5.0)
	assert_true(_texts(sheet).has(Loc.t("reason.unreachable")))

func test_a_second_press_while_one_is_out_sends_nothing() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": true, "status": 200, "data": {"ok": true, "state": _state([{}]), "now": 9}}]
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	sheet._set_count("infantry", 1)
	sheet._on_send()
	sheet._on_send()
	await wait_until(func() -> bool: return not sheet.is_open(), 5.0)
	assert_eq(api.posted.size(), 1)

func test_cancel_closes_it() -> void:
	var sheet: MarchSheet = _sheet(_state())[0]
	var closed := [0]
	sheet.closed.connect(func() -> void: closed[0] += 1)
	_button(sheet, Loc.t("march.cancel")).pressed.emit()
	assert_false(sheet.is_open())
	assert_eq(closed[0], 1)

func test_the_troops_at_home_shrinking_pulls_the_count_down() -> void:
	var pair := _sheet(_state())
	var sheet: MarchSheet = pair[0]
	sheet._set_count("infantry", 10)
	var smaller := _state()
	smaller["troops"]["infantry"] = 3
	(pair[1] as Session).apply({"state": smaller, "now": 9})
	assert_eq(sheet._counts["infantry"], 3)

func test_a_number_typed_past_what_is_at_home_reads_as_the_most_at_once() -> void:
	var sheet: MarchSheet = _sheet(_state())[0]
	var field: LineEdit = sheet._rows["infantry"]["field"]
	sheet._typed("infantry", field, "400")
	assert_eq(field.text, "10")
	assert_eq(sheet._counts["infantry"], 10)
	sheet._typed("infantry", field, "3")
	assert_eq(sheet._counts["infantry"], 3)

func _rally_sheet(mode: String, api := FakeApi.new()) -> Array:
	var session := Session.new(api, Clock.new())
	session.apply({"state": _state(), "now": 5})
	var sheet: MarchSheet = add_child_autofree(MarchSheet.new())
	sheet.setup(session)
	var rally := {"id": "r1", "leader": "L", "target": {"npcId": "n1", "kind": "patrol", "level": 1, "x": 13, "y": 14}, "gatherUntil": 60000.0,
		"arriveAt": 90000.0, "returnAt": 120000.0, "participants": 1, "maxParticipants": 5, "joined": false}
	sheet.open(NPC, Vector2i(10, 10), mode, rally if mode == "rally_join" else {})
	return [sheet, session, api]

func test_a_rally_sheet_has_no_heroes_and_names_its_own_title_and_button() -> void:
	var sheet: MarchSheet = _rally_sheet("rally_start")[0]
	assert_eq(sheet._slots.size(), 0)
	assert_false(_texts(sheet).has(Loc.t("march.heroes")))
	assert_eq(sheet.title_text(), Loc.t("rally.startTitle"))
	assert_true(_texts(sheet).has(Loc.t("rally.gatherTime")))
	assert_not_null(_button(sheet, Loc.t("rally.start")))
	var join: MarchSheet = _rally_sheet("rally_join")[0]
	assert_eq(join.title_text(), Loc.t("rally.joinTitle"))
	assert_not_null(_button(join, Loc.t("rally.join")))
	assert_false(_texts(join).has(Loc.t("rally.gatherTime")))

func test_starting_a_rally_shows_the_fixed_speed_leg_from_your_camp() -> void:
	var sheet: MarchSheet = _rally_sheet("rally_start")[0]
	sheet._set_count("infantry", 1)
	assert_true(_texts(sheet).has(Fmt.duration(float(RallyModel.leg_ms(10, 10, 13, 14)))), "5 tiles at the rally's 2 a minute, whatever the troops")
	sheet._set_count("infantry", 3)
	assert_true(_texts(sheet).has(Fmt.duration(float(RallyModel.leg_ms(10, 10, 13, 14)))))

func test_joining_shows_the_rallys_own_leg() -> void:
	var sheet: MarchSheet = _rally_sheet("rally_join")[0]
	sheet._set_count("infantry", 2)
	assert_true(_texts(sheet).has(Fmt.duration(30000.0)), "the rally leaves at 60 s and arrives at 90 s")

func test_start_rally_sends_the_target_troops_and_the_gathering_time() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": true, "status": 200, "data": {"ok": true, "state": _state([{}]), "now": 9}}]
	var sheet: MarchSheet = _rally_sheet("rally_start", api)[0]
	await _sized(sheet)
	await _tap(sheet._gather_buttons[300000])
	sheet._set_count("infantry", 4)
	sheet._on_send()
	await wait_until(func() -> bool: return not sheet.is_open(), 5.0)
	var body: Dictionary = api.posted[0]
	assert_eq([body["type"], body["target"], int(body["troops"]["infantry"]), body["gather"]], ["rally_start", "n1", 4, 300000])
	assert_true(body["gather"] is int, "a whole number, as the server compares it exactly")
	assert_false(body.has("heroes"))

func test_join_rally_sends_the_rally_and_the_troops_and_a_refusal_names_its_reason() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": true, "status": 200, "data": {"ok": false, "reason": "rally_closed", "state": _state(), "now": 9}}]
	var sheet: MarchSheet = _rally_sheet("rally_join", api)[0]
	sheet._set_count("infantry", 2)
	sheet._on_send()
	await wait_until(func() -> bool: return _texts(sheet).has(Loc.t("reason.rally_closed")), 5.0)
	var body: Dictionary = api.posted[0]
	assert_eq([body["type"], body["rally"], int(body["troops"]["infantry"])], ["rally_join", "r1", 2])
	assert_true(sheet.is_open())

func _advice(needed := 8) -> Dictionary:
	return {"tactic": "ambush", "heroes": {"lead": "hill_commander", "deputies": ["dock_foreman"]}, "troops": {"infantry": 9}, "needed": needed,
		"forecast": {"verdict": "likely_victory", "lost": null, "wounded": null, "chance": null, "nextLevel": 3}, "watchtower": 1, "now": 6}

func test_the_lookouts_fill_the_sheet_when_it_opens_and_send_is_ready() -> void:
	var api := FakeApi.new()
	api.best = _advice()
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	await wait_until(func() -> bool: return int(sheet._counts["infantry"]) == 9, 5.0)
	assert_eq(sheet._picks, ["hill_commander", "dock_foreman", ""])
	assert_eq(sheet._tactic, "ambush")
	assert_false(sheet._submit.disabled)
	assert_has(_texts(sheet), Loc.t("march.bestNote"))
	assert_has(_texts(sheet), Loc.t("forecast.likely_victory"))
	await wait_seconds(MarchSheet.FORECAST_WAIT_S + 0.2)
	assert_eq(api.posted.size(), 0, "their answer brought the forecast: nothing more is asked")

func test_what_the_player_changed_first_is_kept_and_best_brings_the_advice_back() -> void:
	var api := FakeApi.new()
	api.best = _advice()
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	sheet._set_count("infantry", 3)
	await wait_until(func() -> bool: return not sheet._best.is_empty(), 5.0)
	assert_eq(int(sheet._counts["infantry"]), 3)
	assert_eq(sheet._picks, ["", "", ""])
	_button(sheet, Loc.t("march.best")).pressed.emit()
	assert_eq(int(sheet._counts["infantry"]), 9)
	assert_eq(sheet._picks[0], "hill_commander")

func test_a_target_that_is_too_strong_says_how_many_fighters_it_takes() -> void:
	var api := FakeApi.new()
	api.best = _advice(300)
	var sheet: MarchSheet = _sheet(_state(), api)[0]
	await wait_until(func() -> bool: return not sheet._best.is_empty(), 5.0)
	assert_has(_texts(sheet), Loc.t("march.tooStrong", {"count": Fmt.amount("en", 300), "home": Fmt.amount("en", 10)}))

func test_advice_that_is_not_advice_is_left_alone() -> void:
	for bad: Variant in [null, {}, {"tactic": "dance", "heroes": null, "troops": {}, "needed": 1}, {"tactic": "night", "heroes": {"lead": 3}, "troops": {}, "needed": 1}]:
		assert_false(MarchModel.is_best(bad), str(bad))
	assert_true(MarchModel.is_best({"tactic": "night", "heroes": null, "troops": {}, "needed": 1}))
