extends GutTest
## The news: what the messenger carries and in what order, when a slip unrolls and when he only counts, the sheet, and the newspaper's front page.

const NOW := 5_000_000

func after_each() -> void:
	TranslationServer.set_locale("en")

func _report(more := {}) -> Dictionary:
	return {"id": "r1", "at": NOW, "result": "victory", "rounds": 3, "target": {"kind": "convoy", "level": 3, "x": 4, "y": 5}, "sent": {"infantry": 40}, "survivors": {"infantry": 30},
		"wounded": {"infantry": 6}, "lost": {"infantry": 4}, "defenders": {"infantry": 34}, "defendersKilled": {"infantry": 34}, "loot": {"food": 300}, "tactic": "ambush", "posture": "moving", "heroes": ["mountain_guide"]}.merged(more, true)

func _ids(list: Array) -> Array:
	return list.map(func(n: Dictionary) -> String: return n["id"])

func _free(desk: NewsDesk) -> void:
	for c: Control in [desk.messenger, desk.word, desk.sheet]:
		c.free()

func _sweep() -> Dictionary:
	return {"warnAt": NOW - 10, "arriveAt": NOW + 600_000, "force": {"infantry": 9}, "moveCost": {}, "hideLoss": {}, "defeatLoss": {}}

func test_the_most_pressing_comes_first() -> void:
	var camp := {"id": "c", "x": 3, "y": 3, "name": 2, "ally": 0}
	var c := {"now": NOW, "report": {"report": _report(), "at": NOW - 100}, "tale": "rabah", "sweep": _sweep(),
		"call": {"npc": {"id": "n9", "x": 7, "y": 8, "level": 4, "until": NOW + 60_000}, "camp": camp, "left_ms": 60_000.0},
		"freed": [{"region": 2, "name": "R", "at": NOW, "until": NOW + 9e6, "tile": Vector2i(1, 2)}], "recruits": 5, "recruits_at": 1}
	var news := NewsModel.news(c)
	assert_eq(_ids(news), ["sweep:%d" % (NOW + 600_000), "report:r1", "call:n9", "freed:2", "recruits:1", "talk:rabah"])
	assert_eq(news.map(func(n: Dictionary) -> bool: return n["slip"]), [true, true, false, true, false, false], "only what matters now unrolls")
	assert_eq(NewsModel.news({"now": NOW}), [])

func test_a_report_grows_old_but_stays_on_the_sheet() -> void:
	var log_ := NewsLog.new()
	var on := {"now": NOW, "report": {"report": _report(), "at": NOW}}
	log_.take(NewsModel.news(on), NOW)
	assert_eq(log_.waiting(), 1)
	on["now"] = NOW + NewsModel.REPORT_MS + 1
	log_.take(NewsModel.news(on), int(on["now"]))
	assert_eq(log_.waiting(), 0)
	assert_eq(log_.over().size(), 1)

func test_what_is_read_no_longer_counts_and_an_army_still_comes() -> void:
	var log_ := NewsLog.new()
	log_.take(NewsModel.news({"now": NOW, "tale": "zohra", "sweep": _sweep()}), NOW)
	assert_eq(log_.waiting(), 2)
	log_.hear_all()
	assert_eq(log_.waiting(), 0)
	assert_eq(log_.danger()["go"], "sweep", "the army is still coming")
	assert_eq(float(log_.danger()["until"]), float(NOW + 600_000))

func test_new_news_is_announced_once() -> void:
	var log_ := NewsLog.new()
	watch_signals(log_)
	for i in 3:
		log_.take(NewsModel.news({"now": NOW + i, "tale": "zohra"}), NOW + i)
	assert_signal_emit_count(log_, "arrived", 1)

func test_slips_come_one_at_a_time_and_never_twice() -> void:
	var desk: NewsDesk = add_child_autofree(NewsDesk.new())
	add_child(desk.messenger)
	desk.tick(NOW, true, {}, [], {"tale": "zohra"})
	assert_true(desk.messenger.visible)
	assert_false(desk.messenger.is_unrolled(), "someone who wants to talk only counts")
	desk.report(_report(), NOW + 10)
	desk.tick(NOW + 10, false, {}, [], {})
	assert_false(desk.messenger.visible, "he steps aside while something is in the way")
	desk.tick(NOW + 20, true, {}, [], {"sweep": _sweep()})
	assert_true(desk.messenger.is_unrolled(), "and says it afterwards")
	desk.messenger.fold()
	desk.tick(NOW + 30, true, {}, [], {"sweep": _sweep()})
	assert_false(desk.messenger.is_unrolled(), "the next one waits")
	desk.tick(NOW + 40 + NewsDesk.SLIP_REST_MS, true, {}, [], {"sweep": _sweep()})
	assert_true(desk.messenger.is_unrolled())
	desk.messenger.fold()
	desk.tick(NOW + 100 + 2 * NewsDesk.SLIP_REST_MS, true, {}, [], {"sweep": _sweep()})
	assert_false(desk.messenger.is_unrolled())
	_free(desk)

func test_the_messenger_is_small_and_his_taps_go_three_ways() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var m: Messenger = add_child_autofree(Messenger.new())
		m.visible = true
		m.place(300.0, 1080.0, lang == "ar")
		m.show_state(3, {"id": "s", "go": "sweep"}, 65_000.0)
		assert_eq(m._count.text, "3")
		assert_true(m._alarm.visible)
		var n := NewsModel.of_report(_report())
		m.unroll(n)
		await wait_seconds(0.5)
		var slip := Rect2(m.position + m._slip.position, m._slip.size)
		assert_true(Rect2(0, 0, 1080, 1920).encloses(slip), "%s: %s" % [lang, slip])
		assert_lt(slip.size.y, HudTheme.px(64.0), "a slip, not a bar")
		watch_signals(m)
		m._slip_tap.pressed.emit()
		assert_signal_emitted_with_parameters(m, "answered", [n])
		assert_false(m.is_unrolled())
		m._alarm.pressed.emit()
		assert_signal_emit_count(m, "answered", 2)
		m._button.pressed.emit()
		assert_signal_emitted(m, "opened")
		m.show_state(0, {}, 0.0)
		assert_false(m._count_box.visible or m._alarm.visible)

func test_a_word_goes_by_itself() -> void:
	var w: Word = add_child_autofree(Word.new())
	w.say("x")
	assert_true(w.visible)
	assert_eq(w.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	await wait_seconds(Word.STAYS_S + 0.7)
	assert_false(w.visible)

func test_the_sheet_lists_what_waits_and_what_was() -> void:
	var sheet: NewsSheet = add_child_autofree(NewsSheet.new())
	var log_ := NewsLog.new()
	sheet.open()
	sheet.update_log(log_, NOW)
	assert_true(_texts(sheet).has(Loc.t("news.quiet")))
	log_.take(NewsModel.news({"now": NOW, "report": {"report": _report(), "at": NOW}}), NOW)
	log_.take(NewsModel.news({"now": NOW + 60_000, "tale": "zohra"}), NOW + 60_000)
	sheet.update_log(log_, NOW + 60_000)
	assert_true(_texts(sheet).has(Loc.t("news.now")) and _texts(sheet).has(Loc.t("news.past")))
	watch_signals(sheet)
	var look := sheet.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("goto.look"))
	look[0].pressed.emit()
	assert_signal_emitted(sheet, "answered")
	assert_false(sheet.is_open())

func _texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)

func test_the_desk_notices_a_batch_that_ended_while_the_game_was_closed() -> void:
	EraSeen.save_seen("", "batch")
	var training := {"training": {"troop": "infantry", "count": 20, "startedAt": NOW, "endsAt": NOW + 1000}}
	var first: NewsDesk = add_child_autofree(NewsDesk.new())
	first.tick(NOW, false, training, [], {})
	assert_eq(first.recruits, 0)
	var later: NewsDesk = add_child_autofree(NewsDesk.new())
	later.tick(NOW + 5000, false, {"training": null}, [], {})
	assert_eq(later.recruits, 20)
	later.greet_recruits()
	later.tick(NOW + 5016, false, {"training": null}, [], {})
	assert_eq(later.recruits, 0)
	for d: NewsDesk in [first, later]:
		_free(d)

func test_a_region_freed_long_ago_is_not_news() -> void:
	var desk: NewsDesk = add_child_autofree(NewsDesk.new())
	var freed := func(from: int) -> Array: return [{"region": 3, "from": from, "until": null, "heldUntil": NOW + 9_000_000, "at": {"x": 5, "y": 6}}]
	desk.tick(NOW, false, {}, freed.call(NOW - NewsDesk.FREED_FRESH_MS - 1), {})
	assert_eq(desk.log.live, [])
	desk.tick(NOW, false, {}, freed.call(NOW - 1000), {})
	assert_eq([desk.log.live[0]["go"], desk.log.live[0]["data"]], ["tile", Vector2i(5, 6)])
	_free(desk)

# ------------------------------------------------------------------ the front page

func test_only_big_wins_make_the_front_page() -> void:
	assert_eq(PaperModel.worth(_report()), "", "an ordinary win")
	assert_eq(PaperModel.worth(_report({"firstWin": true})), "first")
	assert_eq(PaperModel.worth(_report({"firstWin": true, "result": "defeat"})), "")
	assert_eq(PaperModel.worth(_report({"defenders": {"infantry": 41}})), "odds")
	assert_eq(PaperModel.worth(_report({"target": {"kind": "garrison", "level": 5, "x": 1, "y": 1}})), "boss")
	assert_eq(PaperModel.worth(_report({"sweep": {"choice": "defend", "stolen": {}}})), "camp")
	assert_eq(PaperModel.worth(_report({"sweep": {"choice": "hide", "stolen": {}}})), "")
	assert_eq(PaperModel.worth(_report({"target": {"kind": null, "level": 1, "x": 1, "y": 1}})), "")

func test_the_front_page_carries_the_players_name_and_fits_its_sheet() -> void:
	for lang in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for kind: String in ["patrol", "convoy", "outpost", "garrison", "fortified_line"]:
			var r := _report({"firstWin": true, "target": {"kind": kind, "level": 5, "x": 1, "y": 1}, "loot": {"food": 3000, "materiel": 3000, "funds": 3000, "support": 300}})
			var page := PaperModel.page(r, "عبدالقادر" if lang == "en" else "Abdelkader")
			assert_true(Picture.has(page["picture"]), page["picture"])
			assert_false((page["head"] as String).contains("{"), page["head"])
			var press: SubViewport = add_child_autofree(SubViewport.new())
			press.size = Vector2i(FrontPage.SIZE)
			var sheet := FrontPage.new(page)
			press.add_child(sheet)
			await wait_process_frames(3)
			var column := sheet.get_child(0) as VBoxContainer
			assert_lte(column.get_combined_minimum_size().y, FrontPage.SIZE.y - 84.0, "%s %s" % [lang, kind])

func test_the_page_is_dropped_when_it_is_put_away() -> void:
	var scene: PaperScene = add_child_autofree(PaperScene.new())
	scene.open(_report({"firstWin": true}), "Samir")
	assert_true(scene.is_open())
	watch_signals(scene)
	scene.close()
	assert_signal_emitted(scene, "closed")
	assert_false(scene.is_open())
