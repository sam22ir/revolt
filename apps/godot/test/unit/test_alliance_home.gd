extends GutTest
## The alliance's home and village: what wants the player, in order; what each place of the village offers; and what a friend can be sent.

const NOW := 1_000_000.0

func before_each() -> void:
	Balance.perks = {}

func after_all() -> void:
	Balance.perks = {}

func _alliance(extra := {}) -> Dictionary:
	var a := {
		"id": "a1", "name": "Wolves", "tag": "WLF", "myRank": "leader", "maxMembers": 30, "hq": {"x": 5, "y": 5}, "level": 2, "donationPoints": 1200, "buildingSlots": 2,
		"members": [{"handle": "ME", "rank": "leader", "me": true}, {"handle": "OMAR", "rank": "member", "me": false}],
		"buildings": [], "territory": [], "lessons": {"swift_paths": 600.0}, "chests": [], "companions": [], "today": {"gives": 0, "sent": 0, "chests": 0}, "perks": {},
	}
	a.merge(extra, true)
	return a

func _hospital(extra := {}) -> Dictionary:
	var b := {"building": "field_hospital", "x": 8, "y": 5, "status": "done", "level": 1, "donated": {}, "donationNeed": {"food": 300}, "workers": 40, "workersNeed": 40, "workersOnWay": 0, "active": true}
	b.merge(extra, true)
	return b

func _ids(cards: Array) -> Array:
	return cards.map(func(c: Dictionary) -> String: return c["id"])

func test_cards_come_in_the_order_they_matter() -> void:
	var chest := {"id": "c1", "kind": "rally", "level": 6, "handle": "OMAR", "at": 1, "reward": {"resources": {"food": 240}, "items": {"any_15": 1}}}
	var help := [{"id": "h", "handle": "OMAR", "kind": "healing", "endsAt": NOW + 9e6, "helps": 0, "maxHelps": 10, "mine": false, "helped": false}]
	var state := {"training": {"startedAt": NOW, "endsAt": NOW + 3e6}, "troops": {"infantry": 10}}
	var a := _alliance({"chests": [chest, chest.merged({"id": "c2", "handle": "ALI"}, true)], "buildings": [_hospital(), _hospital({"building": "training_camp", "status": "building", "level": 0, "donated": {}})]})
	var cards := AllianceHomeModel.cards(a, help, state, NOW)
	assert_eq(_ids(cards), ["chests", "help_all", "ask", "build", "raise", "give"])
	assert_string_contains(cards[0]["names"], "OMAR")
	assert_string_contains(cards[0]["names"], "ALI")
	var items := AllianceHomeModel.chest_items(AllianceHomeModel.chests_of(a))
	assert_eq(items.filter(func(i: Dictionary) -> bool: return i["id"] == "food")[0]["amount"], 480, "two chests are one pile")
	assert_eq(AllianceHomeModel.key_of(cards), AllianceHomeModel.key_of(AllianceHomeModel.cards(a, help, state, NOW + 5000)), "a running clock is no news")

func test_nothing_to_do_says_nothing() -> void:
	var a := _alliance({"myRank": "member", "today": {"gives": 5, "sent": 0, "chests": 0}, "buildings": [_hospital()]})
	assert_eq(AllianceHomeModel.cards(a, [], {}, NOW), [])
	assert_eq(_ids(AllianceHomeModel.cards(_alliance({"hq": null, "today": {"gives": 5}}), [], {}, NOW)), ["hq"])

func test_an_older_servers_view_has_no_lessons_and_no_chests() -> void:
	var a := {"id": "a", "name": "n", "tag": "T", "myRank": "member", "members": [], "maxMembers": 30, "hq": {"x": 1, "y": 1}, "buildings": []}
	assert_eq(AllianceHomeModel.cards(a, [], {}, NOW), [])

func test_lessons_count_from_level_to_level() -> void:
	var l := AllianceHomeModel.lesson(_alliance(), "swift_paths")
	assert_eq([l["level"], l["from"], l["next"], l["points"]], [1, 500, 1500, 600])
	assert_almost_eq(float(l["value"]), 0.03, 0.0001)
	assert_eq(AllianceHomeModel.lesson(_alliance({"lessons": {"full_packs": 99999.0}}), "full_packs")["next"], -1)
	assert_eq(AllianceHomeModel.give_cost(3), {"food": 180, "materiel": 180})
	assert_eq(AllianceHomeModel.send_left(_alliance({"today": {"sent": 400}}), 2), 600)

func test_what_the_alliance_gives_counts_like_a_studied_lesson() -> void:
	Balance.lessons = []
	Balance.perks = {"heal_time": 0.2}
	assert_almost_eq(Balance.lesson_bonus("heal_time"), 0.2, 0.0001)
	assert_eq(Balance.lesson_bonus("carry"), 0.0)

func test_each_place_offers_the_one_thing_to_do_there() -> void:
	var panel: VillagePanel = add_child_autofree(VillagePanel.new())
	var asked: Array = []
	panel.action_requested.connect(func(kind: String, id: String) -> void: asked.append([kind, id]))
	var held := {"food": 5000.0, "materiel": 5000.0}
	var press := func(text: String) -> int:
		var found := panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text and not b.disabled)
		if not found.is_empty():
			(found[0] as Button).pressed.emit()
		return found.size()
	panel.render(_alliance({"buildings": [_hospital()]}), "liberation", held, 2)
	assert_eq(panel.chosen, "field_hospital", "a standing building is shown first")
	assert_eq(panel.picture.places.size(), 6)
	assert_eq(press.call(Loc.t("together.raise", {"level": Fmt.amount(Fmt.lang(), 2)})), 1)
	panel.choose("training_camp")
	assert_eq(press.call(Loc.t("together.place")), 1)
	panel.render(_alliance({"buildings": [_hospital({"status": "building", "level": 1, "donationNeed": {"food": 600}})]}), "liberation", held, 2)
	panel.choose("field_hospital")
	assert_eq(press.call(Loc.t("alliance.buildings.donate")), 1)
	panel.render(_alliance({"buildings": [_hospital({"status": "building", "level": 1, "donationNeed": {}, "workers": 0})]}), "liberation", held, 2)
	assert_eq(press.call(Loc.t("alliance.buildings.sendWorkers")), 1)
	assert_eq(asked, [["raise", "field_hospital"], ["build", "training_camp"], ["donate", "field_hospital"], ["workers", "field_hospital"]])
	panel.render(_alliance({"myRank": "member", "level": 1, "buildings": [_hospital()]}), "liberation", held, 2)
	assert_eq(press.call(Loc.t("together.raise", {"level": Fmt.amount(Fmt.lang(), 2)})), 0, "a member cannot raise it, nor can anyone past the alliance's level")
	assert_eq(press.call(Loc.t("together.give")), 9, "nine lessons to give to; the tenth waits for an academy")
	panel.render(_alliance({"today": {"gives": 5}}), "liberation", held, 2)
	assert_eq(press.call(Loc.t("together.give")), 0, "the day's gives are used up")
	panel.render(_alliance(), "liberation", {"food": 1.0}, 2)
	assert_eq(press.call(Loc.t("together.give")), 0, "nothing to give with")

func test_a_tap_on_the_village_finds_the_place() -> void:
	var picture: VillagePicture = add_child_autofree(VillagePicture.new())
	picture.size = VillagePicture.ROOM * 2.0
	picture.show_village(_alliance({"buildings": [_hospital()]}), "liberation", "field_hospital")
	for p: Dictionary in picture.places:
		assert_eq(picture.place_at((p["at"] as Vector2) * 2.0), p["id"])
	assert_eq(picture.place_at(VillagePicture.HALL * 2.0), "")
	for looks: Array in [["field_hospital", 1, "ally_field_hospital_1"], ["field_hospital", 3, "ally_field_hospital_2"], ["field_hospital", 0, "ally_site"], ["radio_tower", 2, "ally_site"]]:
		assert_eq(MapArt.ally_piece(looks[0], looks[1]), looks[2])
	for level in [1, 2, 3, 4, 5]:
		assert_true(MapArt.has(MapArt.hq_piece(level)))

func test_the_villages_buildings_are_places_of_the_map() -> void:
	var snap := {"bases": [], "npcs": [], "hqs": [{"x": 5, "y": 5, "tag": "WLF", "mine": true, "level": 5}], "ally": [_hospital({"level": 4})], "liberations": []}
	var places := MapPlaces.all(snap)
	assert_eq(places.map(func(p: Dictionary) -> String: return p["piece"]), ["alliance_hq_3", "ally_field_hospital_2"])
	assert_true(MapPlaces.hit(places[1], places[1]["centre"]))
	var edge := MapOverlay.zone_edge([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	assert_eq(edge.size(), 12, "six sides, the shared one left out")

func test_lent_fighters_are_a_march_that_stays_and_takes_no_marchs_place() -> void:
	var m := {"id": "g", "target": {"npcId": "camp:OMAR", "level": 0, "x": 9, "y": 9}, "from": {"x": 1, "y": 1}, "troops": {"infantry": 20}, "departAt": 0.0, "arriveAt": 1000.0, "returnAt": 11000.0,
		"guard": {"handle": "OMAR", "until": 10000.0}, "outcome": {"result": "target_gone"}}
	assert_eq([500.0, 5000.0, 10500.0].map(func(t: float) -> String: return MarchesModel.stage(m, t)), ["outbound", "at_site", "returning"])
	var row: Dictionary = MarchesModel.rows([m], 5000.0)[0]
	assert_string_contains(MarchTokens.title_of(row), "OMAR")
	assert_string_contains(MarchTokens.status_of(row), Loc.t("together.onGuard"))
	assert_eq(MarchToken.icon_of(row), "lend_hand")

class FakeApi:
	extends RefCounted
	var sent: Array = []
	var replies: Array = []
	func post_json(path: String, body: Variant = {}) -> Dictionary:
		sent.append([path, body])
		await (Engine.get_main_loop() as SceneTree).process_frame
		return replies.pop_front() if not replies.is_empty() else {"ok": true, "status": 200, "data": {"ok": true, "now": 5}}
	func get_json(_path: String) -> Dictionary:
		await (Engine.get_main_loop() as SceneTree).process_frame
		return {"ok": false, "status": 0, "data": null}

func test_a_friend_is_sent_supplies_within_the_days_limit_or_fighters() -> void:
	var api := FakeApi.new()
	var session := Session.new(api, Clock.new())
	session.alliance = _alliance({"today": {"sent": 700}})
	session.levels = {"hq": 2}
	session.resources = {"food": 900.0, "materiel": 100.0, "funds": 0.0}
	session.state = {"troops": {"infantry": 30}}
	var sheet: FriendSheet = add_child_autofree(FriendSheet.new())
	sheet.setup(session)
	sheet.open("OMAR", false)
	assert_eq((sheet._steppers["food"] as Stepper).maximum, 300, "the day still allows 300")
	assert_true(sheet._act.disabled)
	(sheet._steppers["food"] as Stepper).set_value(300)
	assert_false(sheet._act.disabled)
	(sheet._steppers["materiel"] as Stepper).set_value(1)
	assert_true(sheet._act.disabled, "together they are over it")
	(sheet._steppers["materiel"] as Stepper).set_value(0)
	await sheet._on_act()
	assert_eq(api.sent[0], ["/v1/alliance/send", {"handle": "OMAR", "offer": {"food": 300}}])
	assert_false(sheet.visible)
	sheet.open("OMAR", true)
	assert_eq((sheet._steppers["infantry"] as Stepper).value, 15, "half of those at home, to begin with")
	await sheet._on_act()
	assert_eq(api.sent[1], ["/v1/alliance/guard", {"handle": "OMAR", "troops": {"infantry": 15}}])

func test_help_everyone_asks_again_while_some_are_left() -> void:
	var api := FakeApi.new()
	api.replies = [{"ok": true, "status": 200, "data": {"ok": true, "helped": 5, "left": 2, "help": [], "now": 1}}, {"ok": true, "status": 200, "data": {"ok": true, "helped": 2, "left": 0, "help": [], "now": 2}}]
	var session := Session.new(api, Clock.new())
	assert_true((await session.help_everyone())["ok"])
	assert_eq(api.sent.size(), 2)
	api.replies = [{"ok": true, "status": 200, "data": {"ok": false, "reason": "no_help_open", "now": 3}}]
	assert_eq(await session.help_everyone(), {"ok": false, "reason": "no_help_open"})

func test_friends_on_guard_count_when_the_army_comes() -> void:
	var state := {"guards": [{"id": "g", "handle": "OMAR", "troops": {"infantry": 40}, "from": 100, "until": 900}]}
	assert_eq([50.0, 100.0, 899.0, 900.0].map(func(t: float) -> int: return SweepModel.guards(state, t)), [0, 40, 40, 0])
	assert_eq(SweepModel.guards({}, 5.0), 0)

func test_workers_march_then_build_then_walk_home() -> void:
	var b := _hospital({"status": "building", "level": 0, "workers": 0, "workersOnWay": 40, "finishAt": null, "buildMs": 300000.0, "marches": [{"id": "w", "mine": true, "count": 40, "from": {"x": 1, "y": 1}, "departAt": 1000.0, "arriveAt": 21000.0}]})
	var a := _alliance({"buildings": [b]})
	var out: Dictionary = AllianceBuildingsModel.work_marches(a)[0]
	assert_eq([MarchesModel.stage(out, 5000.0), MarchesModel.stage(out, 30000.0)], ["outbound", "at_site"])
	assert_eq(MarchTokens.status_of(MarchesModel.rows([out], 30000.0)[0]), Loc.t("together.waitMore"), "there, before the server has said when they will be done")
	assert_string_contains(MarchTokens.title_of(MarchesModel.rows([out], 5000.0)[0]), Loc.t("alliance.buildingDef.field_hospital.name"))
	assert_eq(MarchToken.icon_of(MarchesModel.rows([out], 5000.0)[0]), "hammer")
	assert_eq(AllianceBuildingsModel.next_due(a, 2000.0), 21000.0)
	b.merge({"workers": 40, "workersOnWay": 0, "finishAt": 321000.0}, true)
	var busy: Dictionary = AllianceBuildingsModel.work_marches(a)[0]
	assert_eq([MarchesModel.stage(busy, 200000.0), MarchesModel.stage(busy, 322000.0)], ["at_site", "returning"])
	b.merge({"work": 40.0 * 300000.0, "workDone": 0.0, "workAt": 21000.0, "workersMax": 120}, true)
	assert_almost_eq(AllianceBuildingsModel.work_share(b, 171000.0), 0.5, 0.001)
	assert_almost_eq(AllianceBuildingsModel.time_with(b, 80, 171000.0), 75000.0, 1.0, "twice the soldiers, half the time")
	assert_eq(AllianceBuildingsModel.time_with(b, 0, 171000.0), INF)
	assert_eq(AllianceBuildingsModel.next_due(a, 21000.0), 321000.0)
	assert_eq(AllianceBuildingsModel.next_due(a, 321000.0), -1.0)
	var home := {"id": "w", "target": {"npcId": "site:field_hospital", "level": 0, "x": 8, "y": 5}, "from": {"x": 1, "y": 1}, "troops": {"infantry": 40}, "departAt": 1000.0, "arriveAt": 21000.0, "returnAt": 341000.0,
		"work": {"building": "field_hospital"}, "outcome": {"result": "target_gone"}}
	assert_eq(MarchesModel.rows([home], 330000.0)[0]["time_key"], "march.returnsIn")

func test_the_alliance_is_read_again_when_the_workers_arrive() -> void:
	var api := FakeApi.new()
	var session := Session.new(api, Clock.new())
	session.online = true
	session.ticks = func() -> int: return 100
	session.clock.sync(50000, 100)
	session.alliance = _alliance({"buildings": [_hospital({"status": "building", "marches": [{"id": "w", "mine": true, "count": 1, "from": {"x": 1, "y": 1}, "departAt": 1.0, "arriveAt": 40000.0}]})]})
	session._village_seen = 30000.0
	session._watch_village()
	assert_true(session._alliance_refreshing, "asked once")
	assert_eq(session._village_seen, 40000.0)
	await wait_process_frames(3)
	session._watch_village()
	assert_false(session._alliance_refreshing, "and not again for the same arrival")

func _lantern(n: int, extra := {}) -> Dictionary:
	return _hospital({"building": "lantern_%d" % n, "x": 8 + 4 * n, "y": 5, "level": 1}.merged(extra, true))

func test_lanterns_are_counted_apart_named_by_number_and_placed_one_by_one() -> void:
	var a := _alliance({"buildings": [_hospital(), _lantern(10), _lantern(2), _lantern(1)], "lanternSlots": 4})
	assert_eq(LanternModel.posts(a).map(func(b: Dictionary) -> String: return b["building"]), ["lantern_1", "lantern_2", "lantern_10"])
	assert_eq(AllianceBuildingsModel.level_summary(a)["slots_used"], 1, "a lantern takes no place in the village")
	assert_true(LanternModel.may_place(a))
	assert_false(LanternModel.may_place(a.merged({"lanternSlots": 3}, true)))
	assert_string_contains(AllianceBuildingsModel.name_of("lantern_10"), Fmt.amount(Fmt.lang(), 10))
	assert_eq(AllianceBuildingsModel.name_of("lantern"), Loc.t("alliance.buildingDef.lantern.name"))
	assert_eq(AllianceBuildingsModel.raise_lock(_lantern(1, {"level": 3}), 10), "top")
	assert_eq([MapArt.ally_piece("lantern_7", 1), MapArt.ally_piece("lantern_7", 2), MapArt.ally_piece("lantern_7", 0)], ["ally_lantern_1", "ally_lantern_2", "ally_site"])
	var blocked := AllianceSpotModel.blocked_set({}, [_lantern(1)], "lantern")
	assert_true(blocked.has("15,5"), "lanterns keep apart")
	assert_false(AllianceSpotModel.blocked_set({}, [_lantern(1)], "academy").has("15,5"))

func test_a_lantern_in_danger_is_the_first_thing_said() -> void:
	var a := _alliance({"buildings": [_lantern(1), _lantern(2)], "raid": {"post": "lantern_2", "x": 16, "y": 5, "at": NOW + 1e6, "wins": 1, "winsNeeded": 2}})
	assert_eq(LanternModel.raid(a, NOW), {"post": "lantern_2", "x": 16, "y": 5, "at": NOW + 1e6, "wins": 1, "need": 2, "held": false})
	assert_eq(LanternModel.raid(a, NOW + 2e6), {}, "over")
	assert_eq(AllianceHomeModel.cards(a, [], {}, NOW)[0]["id"], "raid")
	assert_eq(AllianceBuildingsModel.next_due(a, NOW), NOW + 1e6, "the page reads again when they arrive")
	var panel: VillagePanel = add_child_autofree(VillagePanel.new())
	var seen: Array = []
	panel.look_requested.connect(func(t: Vector2i) -> void: seen.append(t))
	panel.render(a, "liberation", {}, 2, {}, NOW)
	panel.choose("lantern_2")
	assert_eq(panel.part, "lanterns")
	panel.lanterns.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("together.lantern.look"))[0].pressed.emit()
	assert_eq(seen, [Vector2i(16, 5)])

func test_the_academy_opens_the_next_level_and_officers_mark_the_first() -> void:
	var low := _alliance()
	assert_eq(AllianceHomeModel.lesson(low, "swift_paths")["lock"], "academy")
	assert_eq(AllianceHomeModel.lesson(low, "open_tents")["lock"], "")
	var high := _alliance({"buildings": [_hospital({"building": "academy", "level": 2})], "firstLesson": "open_tents"})
	assert_eq([AllianceHomeModel.lesson_top(low), AllianceHomeModel.lesson_top(high)], [1, 3])
	assert_eq([AllianceHomeModel.lesson(high, "swift_paths")["lock"], AllianceHomeModel.lesson(high, "open_tents")["first"]], ["", true])
	var panel: AcademyPanel = add_child_autofree(AcademyPanel.new())
	var marked: Array = []
	panel.first_marked.connect(func(id: String) -> void: marked.append(id))
	var marks := func() -> Array: return panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("together.first"))
	panel.show_alliance(high, {"food": 9e3, "materiel": 9e3}, 1)
	assert_eq(marks.call().size(), 9, "every open lesson but the marked one")
	marks.call()[0].pressed.emit()
	assert_eq(marked.size(), 1)
	panel.show_alliance(high.merged({"myRank": "member"}, true), {}, 1)
	assert_eq(marks.call(), [])

func test_the_shop_says_why_something_cannot_be_bought() -> void:
	var state := {"sparks": {"have": 70.0, "day": 5.0, "donated": 0.0, "bought": {"quick_quarter": 3.0}}}
	var lock := func(id: String, level: int, day: int) -> String: return ShopModel.offer(state, id, level, day)["lock"]
	assert_eq([lock.call("supplies", 1, 5), lock.call("quick_quarter", 1, 5), lock.call("quick_quarter", 1, 6), lock.call("quick_hour", 1, 5), lock.call("quick_hour", 4, 5)], ["", "sold", "", "level", "sparks"])
	assert_eq([ShopModel.sparks(state), ShopModel.sparks({})], [70, 0])
	var panel: ShopPanel = add_child_autofree(ShopPanel.new())
	var asked: Array = []
	panel.bought.connect(func(id: String) -> void: asked.append(id))
	panel.show_alliance(_alliance({"today": {"day": 5}}), state)
	for b: Button in panel.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return not x.disabled):
		b.pressed.emit()
	assert_eq(asked, ["supplies", "quick_builders"])
