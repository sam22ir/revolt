extends GutTest
## The radio: what is on the air and in what order, what stays and what is put away, the bar, the log, and the newspaper's front page.

const NOW := 5_000_000

func after_each() -> void:
	TranslationServer.set_locale("en")

func _report(more := {}) -> Dictionary:
	return {"id": "r1", "at": NOW, "result": "victory", "rounds": 3, "target": {"kind": "convoy", "level": 3, "x": 4, "y": 5}, "sent": {"infantry": 40}, "survivors": {"infantry": 30},
		"wounded": {"infantry": 6}, "lost": {"infantry": 4}, "defenders": {"infantry": 34}, "defendersKilled": {"infantry": 34}, "loot": {"food": 300}, "tactic": "ambush", "posture": "moving", "heroes": ["mountain_guide"]}.merged(more, true)

func _ids(list: Array) -> Array:
	return list.map(func(n: Dictionary) -> String: return n["id"])

func test_the_most_pressing_comes_first() -> void:
	var camp := {"id": "c", "x": 3, "y": 3, "name": 2, "ally": 0}
	var c := {"now": NOW, "note": {"text": "x", "at": NOW - 100}, "report": {"report": _report(), "at": NOW - 100}, "tale": "rabah",
		"call": {"npc": {"id": "n9", "x": 7, "y": 8, "level": 4, "until": NOW + 60_000}, "camp": camp, "left_ms": 60_000.0},
		"freed": [{"region": 2, "name": "R", "at": NOW, "until": NOW + 9e6, "tile": Vector2i(1, 2)}], "recruits": 5, "recruits_at": 1}
	assert_eq(_ids(RadioModel.news(c)), ["note:%d" % (NOW - 100), "report:r1", "call:n9", "freed:2", "recruits:1", "talk:rabah"])
	assert_eq(RadioModel.news({"now": NOW}), [])

func test_a_report_leaves_the_air_but_stays_in_the_log() -> void:
	var log_ := RadioLog.new()
	var on := {"now": NOW, "report": {"report": _report(), "at": NOW}}
	log_.take(RadioModel.news(on), NOW)
	assert_eq(log_.current()["id"], "report:r1")
	on["now"] = NOW + RadioModel.REPORT_MS + 1
	log_.take(RadioModel.news(on), int(on["now"]))
	assert_eq(log_.current(), {})
	assert_eq(log_.over().size(), 1)

func test_what_is_put_away_stays_away_and_a_sweep_cannot_be() -> void:
	var log_ := RadioLog.new()
	var tale := RadioModel.news({"now": NOW, "tale": "zohra"})
	log_.take(tale, NOW)
	log_.hear("talk:zohra")
	log_.take(tale, NOW + 16)
	assert_eq(log_.current(), {})
	assert_eq(log_.waiting(), 0)
	var forces := {"infantry": 9}
	var sweep := {"warnAt": NOW - 10, "arriveAt": NOW + 600_000, "force": forces, "moveCost": {}, "hideLoss": {}, "defeatLoss": {}}
	log_.take(RadioModel.news({"now": NOW, "sweep": sweep}), NOW)
	log_.hear(String(log_.current()["id"]))
	assert_eq(log_.current()["go"], "sweep", "the army is still coming")

func test_new_news_is_announced_once() -> void:
	var log_ := RadioLog.new()
	watch_signals(log_)
	for i in 3:
		log_.take(RadioModel.news({"now": NOW + i, "tale": "zohra"}), NOW + i)
	assert_signal_emit_count(log_, "arrived", 1)

func test_the_bar_says_one_line_and_its_taps_go_three_ways() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var bar: RadioBar = add_child_autofree(RadioBar.new())
		assert_false(bar.visible)
		bar.size = Vector2(1040, 0)
		var n := RadioModel.of_report(_report())
		bar.show_news(n, 2)
		await wait_seconds(0.2)
		assert_true(bar.visible)
		assert_lte(bar.get_combined_minimum_size().x, 1040.0)
		assert_eq(bar._more.text, "2")
		watch_signals(bar)
		bar._tap.pressed.emit()
		assert_signal_emitted_with_parameters(bar, "answered", [n])
		bar._away.pressed.emit()
		assert_signal_emitted_with_parameters(bar, "put_away", ["report:r1"])
		bar._radio.pressed.emit()
		assert_signal_emitted(bar, "log_requested")
		bar.show_news({})
		assert_false(bar.visible)

func test_the_log_lists_what_is_on_the_air_and_what_was() -> void:
	var sheet: RadioSheet = add_child_autofree(RadioSheet.new())
	var log_ := RadioLog.new()
	sheet.open()
	sheet.update_log(log_, NOW)
	assert_true(_texts(sheet).has(Loc.t("radio.quiet")))
	log_.take(RadioModel.news({"now": NOW, "report": {"report": _report(), "at": NOW}}), NOW)
	log_.take(RadioModel.news({"now": NOW + 60_000, "tale": "zohra"}), NOW + 60_000)
	sheet.update_log(log_, NOW + 60_000)
	assert_true(_texts(sheet).has(Loc.t("radio.now")) and _texts(sheet).has(Loc.t("radio.past")))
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
	var first: RadioDesk = add_child_autofree(RadioDesk.new())
	first.tick(NOW, true, training, [], {})
	assert_eq(first.recruits, 0)
	var later: RadioDesk = add_child_autofree(RadioDesk.new())
	later.tick(NOW + 5000, true, {"training": null}, [], {})
	assert_eq(later.recruits, 20)
	later.greet_recruits()
	later.tick(NOW + 5016, true, {"training": null}, [], {})
	assert_eq(later.recruits, 0)
	for d: RadioDesk in [first, later]:
		d.bar.free()
		d.sheet.free()

func test_a_region_freed_long_ago_is_not_news() -> void:
	var desk: RadioDesk = add_child_autofree(RadioDesk.new())
	var freed := func(from: int) -> Array: return [{"region": 3, "from": from, "until": null, "heldUntil": NOW + 9_000_000, "at": {"x": 5, "y": 6}}]
	desk.tick(NOW, true, {}, freed.call(NOW - RadioDesk.FREED_FRESH_MS - 1), {})
	assert_eq(desk.log.current(), {})
	desk.tick(NOW, true, {}, freed.call(NOW - 1000), {})
	assert_eq([desk.log.current()["go"], desk.log.current()["data"]], ["tile", Vector2i(5, 6)])
	desk.bar.free()
	desk.sheet.free()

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
