extends GutTest
## Army sweeps (the warning, the page with the three orders, the report) and the camp's stories.

class FakeApi:
	extends RefCounted
	var token := "t"
	var posted: Array = []
	var reply := {"ok": true, "status": 200, "data": {"ok": true, "now": 5}}
	func get_json(_path: String) -> Dictionary:
		return {"ok": false, "status": 400, "data": null}
	func post_json(path: String, body: Variant = {}) -> Dictionary:
		posted.append([path, body])
		return reply

const NOW := 1_000_000

func _sweep(choice: Variant = null) -> Dictionary:
	return {"warnAt": NOW - 5000, "arriveAt": NOW + 3_600_000, "force": {"infantry": 40}, "choice": choice, "moveCost": {"food": 360, "funds": 360}, "hideLoss": {"food": 100}, "defeatLoss": {"food": 250, "funds": 90}}

func _state(fighters: int) -> Dictionary:
	return {"levels": {"hq": 3}, "resources": {"food": 500, "funds": 500}, "lastUpdated": NOW, "troops": {"infantry": fighters}, "marches": [], "heroes": {"owned": {}}, "story": {"chapter": 0, "victories": 0}}

func _session(fighters := 30) -> Session:
	var s := Session.new(FakeApi.new(), Clock.new())
	s.apply({"now": NOW, "state": _state(fighters), "sweep": _sweep(), "tale": {"id": "last_flour", "day": 3}})
	return s

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_a_malformed_sweep_is_no_sweep() -> void:
	assert_eq(SweepModel.parse(null), {})
	assert_eq(SweepModel.parse({"warnAt": 1}), {})
	assert_eq(SweepModel.order(SweepModel.parse(_sweep("dance"))), "")
	assert_eq(SweepModel.order(SweepModel.parse(_sweep("hide"))), "hide")

func test_an_answer_without_a_sweep_keeps_the_one_held() -> void:
	var s := _session()
	assert_false(s.sweep.is_empty())
	s.apply({"now": NOW + 1, "state": _state(10)})
	assert_false(s.sweep.is_empty(), "an intent's answer says nothing about it")
	s.apply({"now": NOW + 2, "state": _state(10), "sweep": null, "tale": null})
	assert_eq(s.sweep, {})
	assert_eq(s.tale, {})

func test_the_banner_counts_down_and_says_the_order() -> void:
	assert_string_contains(SweepModel.banner_text(_sweep(), NOW), Fmt.duration(3_600_000))
	assert_string_contains(SweepModel.banner_text(_sweep("hide"), NOW), Loc.t("sweep.hide.done"))
	assert_eq(SweepModel.banner_text(_sweep(), NOW + 3_600_001), "")
	assert_eq(SweepModel.banner_text({}, NOW), "")

func test_the_odds_follow_the_numbers() -> void:
	assert_eq(SweepModel.odds(_sweep(), {"infantry": 60}), "good")
	assert_eq(SweepModel.odds(_sweep(), {"infantry": 36}), "even")
	assert_eq(SweepModel.odds(_sweep(), {"infantry": 10}), "bad")

func test_an_order_is_sent_and_marked() -> void:
	var s := _session()
	var sheet: SweepSheet = add_child_autofree(SweepSheet.new())
	sheet.setup(s)
	sheet.open(NOW, {"food": 500.0, "funds": 100.0})
	assert_true((sheet.find_children("Choose_move", "Button", true, false)[0] as Button).disabled, "it cannot be paid")
	await sheet.choose("defend")
	assert_eq((s.api as FakeApi).posted[0][1], {"type": "sweep_order", "choice": "defend"})
	assert_eq(SweepModel.order(s.sweep), "defend")
	assert_eq(sheet.find_children("Choose_defend", "Button", true, false).size(), 0, "the chosen one has no button")

func test_a_refused_order_says_why() -> void:
	var s := _session()
	(s.api as FakeApi).reply = {"ok": true, "status": 200, "data": {"ok": false, "reason": "no_sweep", "now": 5}}
	var sheet: SweepSheet = add_child_autofree(SweepSheet.new())
	sheet.setup(s)
	sheet.open(NOW, {})
	await sheet.choose("hide")
	assert_eq(sheet._note, "no_sweep")
	assert_eq(SweepModel.order(s.sweep), "")

func test_the_page_closes_when_the_army_has_come() -> void:
	var sheet: SweepSheet = add_child_autofree(SweepSheet.new())
	sheet.setup(_session())
	sheet.open(NOW, {})
	sheet.tick(NOW + 3_600_001, {})
	assert_false(sheet.is_open())

func test_a_sweep_report_reads_as_the_camps_own() -> void:
	var zero := {"infantry": 0}
	var report := {"id": "sweep:a:1", "at": NOW, "target": {"kind": null, "level": 0, "x": 0, "y": 0}, "result": "target_gone", "sent": {"infantry": 9}, "survivors": {"infantry": 9}, "wounded": zero, "lost": zero, "defenders": {"infantry": 40}, "defendersKilled": zero, "rounds": 0, "loot": {}, "sweep": {"choice": "hide", "stolen": {"food": 40}}}
	assert_eq(ReportsModel.row(report)["sweep"], "hide")
	assert_eq(ReportsModel.detail(report)["stolen"], [{"id": "food", "amount": 40}])
	assert_eq(ReportsScreen.result_word("target_gone", "hide"), Loc.t("sweep.report.hid"))
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var page: ReportsScreen = add_child_autofree(ReportsScreen.new())
		page.set_reports([report])
		page.open_report("sweep:a:1")
		assert_true(page.is_report_open())

func test_every_story_asks_and_every_outcome_is_told() -> void:
	for lang: String in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for id: String in Balance.data()["tales"]:
			var ask := TaleModel.ask_page({"id": id, "day": 1}, {})
			assert_eq((ask["choices"] as Array).size(), 2, id)
			assert_true(Picture.has("people/" + String(ask["who"])), id)
			for text: String in [ask["title"], ask["text"], ask["choices"][0]["text"], ask["choices"][1]["text"]]:
				assert_false(text.begins_with("tale."), "%s %s" % [lang, text])
			for o: Dictionary in Balance.data()["tales"][id]["options"]:
				for out: Dictionary in o["outcomes"]:
					var page := TaleModel.result_page({"id": id, "option": o["id"], "outcome": out["id"]})
					assert_false(String(page["text"]).begins_with("tale."), "%s %s" % [lang, page["text"]])

func test_a_choice_that_cannot_be_paid_is_off_and_one_can_always_be_taken() -> void:
	for id: String in Balance.data()["tales"]:
		var ask := TaleModel.ask_page({"id": id, "day": 1}, {})
		assert_true((ask["choices"] as Array).any(func(c: Dictionary) -> bool: return not c["blocked"]), id)

func test_the_talk_card_waits_for_a_choice() -> void:
	var card: TalkCard = add_child_autofree(TalkCard.new())
	watch_signals(card)
	card.open([TaleModel.ask_page({"id": "last_flour", "day": 1}, {"food": 9999.0})])
	card.advance()
	card.advance()
	assert_true(card.is_open(), "a tap does not skip the question")
	(card.find_children("Choice_share", "Button", true, false)[0] as Button).pressed.emit()
	assert_signal_emitted_with_parameters(card, "chosen", ["share"])

func test_whoever_waits_can_be_found_in_the_camp() -> void:
	for id: String in Balance.data()["tales"]:
		assert_has(CampPeople.IDS, TaleModel.who({"id": id, "day": 1}))
