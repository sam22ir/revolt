extends GutTest
## Speed-ups in the bag and the gifts they come from: the best choice as the rules make it, the sheet that spends them, and the Gifts page.

class FakeApi:
	extends RefCounted
	var token := "t"
	var posted: Array = []
	var state: Dictionary = {}
	func get_json(_path: String) -> Dictionary:
		return {"ok": false, "status": 400, "data": null}
	func post_json(path: String, body: Variant = {}) -> Dictionary:
		posted.append([path, body])
		return {"ok": true, "status": 200, "data": {"ok": true, "now": 1000, "state": state}}

const HOUR := 3_600_000.0

func after_each() -> void:
	TranslationServer.set_locale("en")

func _state(items: Dictionary, queue: Variant = null) -> Dictionary:
	return {"resources": {}, "levels": {"hq": 3, "farm": 2}, "lastUpdated": 0, "items": items, "queue": queue}

func _session(items: Dictionary, queue: Variant = null) -> Session:
	var api := FakeApi.new()
	api.state = _state(items, queue)
	var s := Session.new(api, Clock.new())
	s.ticks = func() -> int: return 0
	s.apply({"now": 1000, "state": api.state, "gifts": _gifts()})
	return s

func _gifts() -> Dictionary:
	var g: Dictionary = Balance.data()["gifts"]
	return {"daily": {"index": 2, "ready": true, "reward": g["daily"][2]}, "crate": {"readyAt": 5000, "reward": g["crates"][0]}, "day": 9, "nextDayAt": 90_000_000,
		"parcels": [{"id": "welcome", "from": "welcome", "at": 0, "reward": g["welcome"]}, {"id": "p2", "from": "neighbour", "camp": 3, "ally": 1, "at": 0, "reward": {"items": {"any_5": 2}}}]}

func test_the_best_choice_is_the_rules_own() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/display-fixtures.json"))["bestItems"]
	assert_gt(cases.size(), 5)
	for c: Dictionary in cases:
		var got := ItemModel.best(c["bag"], c["job"], float(c["leftMs"]))
		var want := {}
		for id: String in c["out"]:
			want[id] = int(c["out"][id])
		assert_eq(got, want, JSON.stringify(c))

func test_what_runs_and_what_works_on_it() -> void:
	var s := _state({"any_5": 2, "build_15": 1, "train_5": 4, "nothing": 3}, {"building": "farm", "toLevel": 3, "startedAt": 0, "endsAt": HOUR})
	assert_eq(ItemModel.bag(s), {"any_5": 2, "build_15": 1, "train_5": 4})
	assert_eq(ItemModel.useful(ItemModel.bag(s), "upgrade"), ["build_15", "any_5"])
	assert_eq(ItemModel.running(s, 0.0).size(), 1)
	assert_eq(ItemModel.running(s, HOUR), [])

func test_the_sheet_picks_and_spends() -> void:
	var s := _session({"any_5": 3, "build_15": 2}, {"building": "farm", "toLevel": 3, "startedAt": 0, "endsAt": HOUR})
	var sheet: SpeedSheet = add_child_autofree(SpeedSheet.new())
	sheet.theme = HudTheme.build()
	sheet.setup(s)
	sheet.open("upgrade")
	assert_eq(sheet._tiles.keys(), ["build_15", "any_5"])
	assert_true(sheet._use.disabled)
	sheet._pick("any_5")
	sheet._pick("any_5")
	sheet._refresh()
	assert_false(sheet._use.disabled)
	assert_eq(sheet._picked, {"any_5": 2})
	await sheet._spend()
	assert_eq((s.api as FakeApi).posted[-1][1], {"type": "use_items", "job": "upgrade", "items": {"any_5": 2}})
	assert_eq(sheet._picked, {})
	sheet._pick("any_5")
	sheet._pick("any_5")
	sheet._pick("any_5")
	sheet._pick("any_5")
	assert_eq(sheet._picked, {}, "past the last one it starts over")

func test_an_empty_bag_points_to_the_gifts() -> void:
	var s := _session({}, {"building": "farm", "toLevel": 3, "startedAt": 0, "endsAt": HOUR})
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var sheet: SpeedSheet = add_child_autofree(SpeedSheet.new())
		sheet.setup(s)
		watch_signals(sheet)
		sheet.open()
		var buttons := sheet.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("speed.toGifts"))
		assert_eq(buttons.size(), 1, lang)
		(buttons[0] as Button).pressed.emit()
		assert_signal_emitted(sheet, "gifts_requested")

func test_gifts_waiting_are_counted_by_the_clock() -> void:
	var g := _gifts()
	assert_eq(GiftModel.waiting({}, 0.0), 0)
	assert_eq(GiftModel.waiting(g, 1000.0), 3, "today's and two parcels")
	assert_eq(GiftModel.waiting(g, 5000.0), 4, "and the crate")
	g["daily"]["ready"] = false
	assert_eq(GiftModel.waiting(g, 1000.0), 2)
	assert_eq(GiftModel.waiting(g, 90_000_000.0), 4, "a new day")
	assert_eq(GiftModel.week(g, 1000.0).map(func(d: Dictionary) -> String: return d["state"]), ["taken", "taken", "taken", "later", "later", "later", "later"])
	assert_eq(GiftModel.week(g, 90_000_000.0)[3]["state"], "today")
	assert_eq(GiftModel.parse({"daily": 1}), {})

func test_the_page_opens_everything_in_one_go() -> void:
	for lang: String in ["en", "ar"]:
		var s := _session({"any_5": 3})
		TranslationServer.set_locale(lang)
		var page: GiftsScreen = add_child_autofree(GiftsScreen.new())
		page.theme = HudTheme.build()
		page.setup(s)
		page.tick(6000.0)
		watch_signals(page)
		var text := "\n".join(page.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		assert_string_contains(text, Loc.t("gifts.from.neighbour", {"camp": NeighbourModel.name_of(3)}))
		assert_false(text.contains("{"), lang)
		var all := page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("gifts.openAll", {"count": Fmt.amount(lang, 4)}))
		assert_eq(all.size(), 1, lang)
		(all[0] as Button).pressed.emit()
		assert_signal_emitted(page, "open_requested")
		var args: Array = get_signal_parameters(page, "open_requested")
		assert_true((args[1] as Array).any(func(i: Dictionary) -> bool: return i["kind"] == "item" and i["id"] == "any_5" and int(i["amount"]) == 9), "the same things are added up")
		await (args[2] as Callable).call()
		var posted: Array = (s.api as FakeApi).posted
		assert_eq(posted[0][1]["type"], "open_gifts", "one trip to the server for all of them")
		assert_eq((posted[0][1]["picks"] as Array).map(func(p: Dictionary) -> String: return "%s %s" % [p["gift"], p.get("id", "")]), ["parcel welcome", "parcel p2", "daily ", "crate "])

func test_items_are_shown_wherever_a_reward_is() -> void:
	var items := MissionsModel.reward_items({"resources": {"food": 5}, "items": {"build_60": 2}})
	assert_eq(items[-1], {"kind": "item", "id": "build_60", "amount": 2})
	assert_eq(RewardPopup.item_name(items[-1]), Loc.t("item.build"))
	assert_eq(GiftsScreen.best_of(items)["id"], "build_60")
	autofree(RewardChips.build(items))
