extends GutTest
## MarchTokens and MarchMarkers: what the player's marches show over the map, set in place from the timestamps.

func _march(id: String, extra := {}) -> Dictionary:
	var m := {"id": id, "target": {"npcId": "n", "level": 1, "x": 32, "y": 53}, "from": {"x": 43, "y": 54}, "to": {"x": 32, "y": 53},
		"departAt": 1000.0, "arriveAt": 5000.0, "returnAt": 9000.0, "outcome": null}
	m.merge(extra, true)
	return m

func _texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)

func _tokens(marches: Array, now: float) -> MarchTokens:
	var all: MarchTokens = add_child_autofree(MarchTokens.new())
	all.size = Vector2(1080, 600)
	all.update_view(marches, now)
	return all

func _token(all: MarchTokens, id: String) -> MarchToken:
	return all._tokens[id]

## Taps a march's token, so its card is open.
func _open(all: MarchTokens, id: String, marches: Array, now: float) -> void:
	_token(all, id).button().pressed.emit()
	all.update_view(marches, now)

func test_they_are_hidden_with_no_marches_or_under_a_sheet() -> void:
	var all := _tokens([], 0.0)
	assert_false(all.visible)
	all.update_view([_march("a")], 2000.0)
	assert_true(all.visible)
	all.update_view([_march("a")], 2000.0, true)
	assert_false(all.visible, "a sheet stands over the map")

func test_a_token_says_what_it_goes_for_and_the_time_left() -> void:
	var all := _tokens([_march("a")], 2000.0)
	assert_eq(_token(all, "a").time_text(), Fmt.duration(3000.0))
	assert_almost_eq(_token(all, "a")._share, 0.25, 0.001)
	assert_false(all._card.visible, "nothing else until it is tapped")
	all.update_view([_march("a")], 3000.0)
	assert_eq(_token(all, "a").time_text(), Fmt.duration(2000.0))

func test_the_ring_tells_how_it_went() -> void:
	var row := func(extra: Dictionary, now: float) -> String: return MarchToken.tone_of(MarchesModel.rows([_march("a", extra)], now)[0])
	assert_eq(row.call({}, 2000.0), "outbound")
	assert_eq(row.call({}, 6000.0), "fighting")
	assert_eq(row.call({"outcome": {"result": "victory"}}, 6000.0), "victory")
	assert_eq(row.call({"outcome": {"result": "defeat"}}, 6000.0), "defeat")

func test_a_tap_opens_its_card_and_a_second_tap_closes_it() -> void:
	var marches := [_march("a", {"heroes": {"lead": "mountain_guide", "deputies": [], "levels": {}}})]
	var all := _tokens(marches, 2000.0)
	_open(all, "a", marches, 2000.0)
	assert_true(all._card.visible)
	var texts := _texts(all._card)
	assert_true(texts.has(Loc.t("march.entry", {"name": Loc.t("npc.patrol.name"), "level": "1"})))
	assert_true(texts.has("%s · %s" % [Loc.t("march.phase.outbound"), Loc.t("march.arrivesIn", {"time": Fmt.duration(3000.0)})]))
	assert_true(texts.has(Loc.t("march.ledBy", {"names": Loc.t("hero.mountain_guide.name")})))
	_open(all, "a", marches, 2000.0)
	assert_false(all._card.visible)

func test_the_cards_countdown_ticks_in_place() -> void:
	var all := _tokens([_march("a")], 2000.0)
	_open(all, "a", [_march("a")], 2000.0)
	var first: Node = all._card.get_child(0)
	all.update_view([_march("a")], 3000.0)
	assert_same(all._card.get_child(0), first)
	all.update_view([_march("a", {"outcome": {"result": "victory"}})], 6000.0)
	assert_eq(all._status.text, "%s · %s · %s" % [Loc.t("march.result.victory"), Loc.t("march.phase.returning"), Loc.t("march.returnsIn", {"time": Fmt.duration(3000.0)})])

func test_look_asks_for_that_march_and_a_march_that_came_home_leaves() -> void:
	var all := _tokens([_march("a"), _march("b")], 2000.0)
	watch_signals(all)
	_open(all, "b", [_march("a"), _march("b")], 2000.0)
	_card_buttons(all, Loc.t("goto.look"))[0].pressed.emit()
	assert_signal_emitted_with_parameters(all, "look_requested", ["b"])
	assert_eq(all.open_card(), "")
	all.update_view([_march("a", {"returnAt": 20000.0}), _march("b")], 9500.0)
	assert_eq(all._tokens.keys(), ["a"])

func test_they_stand_at_the_reading_start_and_leave_the_map_free() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var marches := [_harvest(), _march("a", {"heroes": {"lead": "mountain_guide", "deputies": ["dock_foreman", "iron_quartermaster"], "levels": {}}})]
		var all := _tokens(marches, 3000.0)
		all.layout_direction = Control.LAYOUT_DIRECTION_RTL if lang == "ar" else Control.LAYOUT_DIRECTION_LTR
		_open(all, "a", marches, 3000.0)
		await wait_frames(2)
		var one := _token(all, "a")
		assert_true(Rect2(Vector2.ZERO, one.size).encloses(Rect2(one._face.position, one._face.size)), "the face stays in its ring " + lang)
		assert_lt(one.size.x, 1080.0 * 0.17, "a sixth of the screen")
		assert_eq(one.position.x > 540.0, lang == "ar", lang)
		assert_true(Rect2(Vector2.ZERO, Vector2(1080, 9999)).encloses(Rect2(all._card.position, all._card.size)), lang)
		assert_false(Rect2(all._card.position, all._card.size).intersects(Rect2(one.position, one.size)), lang)
		assert_eq(all.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	TranslationServer.set_locale("en")

func _harvest(extra := {}) -> Dictionary:
	var h := {"id": "h1", "siteId": "quarry:0", "from": {"x": 1, "y": 1}, "to": {"x": 2, "y": 2}, "departAt": 0.0, "arriveAt": 1000.0,
		"leaveSiteAt": 5000.0, "returnAt": 7000.0, "outcome": null}
	h.merge(extra, true)
	return h

func _card_buttons(all: MarchTokens, text: String) -> Array:
	return all._card.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text)

func _recall(all: MarchTokens) -> Button:
	return _card_buttons(all, Loc.t("orders.recall"))[0]

func test_a_march_can_be_called_back_on_its_way_out_and_at_its_site() -> void:
	var all := _tokens([_harvest()], 500.0)
	watch_signals(all)
	_open(all, "h1", [_harvest()], 500.0)
	assert_true(_recall(all).visible, "on the way out")
	all.update_view([_harvest()], 3000.0)
	assert_true(_recall(all).visible)
	_recall(all).pressed.emit()
	assert_signal_emitted_with_parameters(all, "recall_requested", ["h1"])
	all.update_view([_harvest()], 3000.0)
	assert_true(_card_buttons(all, Loc.t("orders.sending"))[0].disabled, "its button waits for the answer")
	all.show_notice("already_leaving")
	all.update_view([_harvest()], 3000.0)
	assert_true(_texts(all._card).has(Loc.t("reason.already_leaving")))
	all.update_view([_harvest()], 6000.0)
	assert_false(_recall(all).visible, "coming home")

func test_the_rare_speed_up_is_spent_from_the_card_and_without_one_it_says_where_to_get_it() -> void:
	var all := _tokens([_march("a")], 2000.0)
	watch_signals(all)
	var with := func(items: int) -> void: all.update_view([_march("a")], 2000.0, false, {"out": 1, "max": 2, "items": items})
	_open(all, "a", [_march("a")], 2000.0)
	with.call(0)
	_card_buttons(all, Loc.t("orders.hasten", {"count": "0"}))[0].pressed.emit()
	with.call(0)
	assert_signal_not_emitted(all, "hasten_requested")
	assert_true(_texts(all._card).has(Loc.t("orders.where")))
	with.call(3)
	_card_buttons(all, Loc.t("orders.hasten", {"count": "3"}))[0].pressed.emit()
	assert_signal_emitted_with_parameters(all, "hasten_requested", ["a"])
	assert_eq(all._places.text, Loc.t("orders.places", {"count": "1", "max": "2"}))
	all.show_notice("")
	all.update_view([_march("a", {"rallyId": "r"})], 2000.0, false, {"out": 1, "max": 2, "items": 3})
	assert_eq(_card_buttons(all, Loc.t("orders.hasten", {"count": "3"})).size(), 0, "a rally takes no orders on its way out")
	assert_false(_recall(all).visible)

func test_the_expedition_is_a_march_among_the_others() -> void:
	var state := {"marches": [_march("a")], "levels": {"hq": 4}, "expedition": {"at": {"x": 9, "y": 9}, "from": {"x": 1, "y": 1}, "troops": {"infantry": 30, "scout": 5}, "sentAt": 0.0, "arriveAt": 4000.0}}
	assert_eq([MarchModel.out_now(state), MarchModel.places(4), MarchModel.places(1), MarchModel.places(99), MarchModel.next_place_at(4)], [2, 3, 2, 4, 7])
	var marches := MarchesModel.own(state, [], 2000.0)
	var row: Dictionary = MarchesModel.rows(marches, 2000.0)[1]
	assert_eq([row["id"], row["stage"], row["fighters"], row["can_recall"], row["can_hasten"]], ["tents", "outbound", 35, true, true])
	row = MarchesModel.rows(marches, 5000.0)[1]
	assert_eq([row["stage"], row["can_recall"], row["can_hasten"]], ["at_site", true, false])
	assert_eq(MarchTokens.status_of(row), Loc.t("orders.inTents"))
	state["expedition"].merge({"sentAt": 6000.0, "homeAt": 9000.0})
	row = MarchesModel.rows(MarchesModel.own(state, [], 7000.0), 7000.0)[1]
	assert_eq([row["id"], row["stage"], row["can_recall"], row["can_hasten"]], ["tents", "returning", false, true])
	assert_eq(MarchesModel.own(state, [], 9500.0).filter(MarchesModel.is_tents), [], "home")

func test_a_march_called_back_is_no_battle() -> void:
	# Turned after a quarter of the way: home after as long as it walked.
	var m := _march("a", {"departAt": 1000.0, "arriveAt": -1000.0, "leaveSiteAt": -1000.0, "returnAt": 3000.0, "turned": true, "outcome": {"result": "target_gone"}})
	var row: Dictionary = MarchesModel.rows([m], 2000.0)[0]
	assert_eq([row["stage"], row["result"], row["can_recall"]], ["returning", "", false])
	assert_string_contains(MarchTokens.status_of(row), Loc.t("orders.turned"))
	assert_false(MarchesModel.battle_flash(m, 2000.0))
	assert_almost_eq(float(MarchesModel.position(m, 2000.0)["f"]), 0.75, 0.001)

func _markers(marches: Array) -> MarchMarkers:
	var map: WorldMap = add_child_autofree(WorldMap.new())
	map.snapshot = {"marches": marches}
	var markers: MarchMarkers = add_child_autofree(MarchMarkers.new())
	markers.setup(map)
	return markers

func test_markers_draw_while_there_are_marches_and_stop_when_there_are_none() -> void:
	var m := _march("a", {"mine": true})
	var markers := _markers([m])
	markers.tick(2000.0, 1.0)
	await wait_frames(2)
	assert_gt(markers.draw_count, 0)
	markers.map.snapshot = {"marches": []}
	markers.tick(2000.0, 1.0)
	await wait_frames(2)
	var cleared := markers.draw_count
	markers.tick(3000.0, 1.0)
	await wait_frames(2)
	assert_eq(markers.draw_count, cleared, "with nothing to show it does not redraw")

func test_markers_do_nothing_without_a_snapshot() -> void:
	var markers: MarchMarkers = add_child_autofree(MarchMarkers.new())
	markers.tick(0.0, 1.0)
	await wait_frames(2)
	assert_eq(markers.draw_count, 0)

func test_a_malformed_march_on_the_wire_is_skipped_not_drawn() -> void:
	var markers := _markers([{"id": "x"}, "junk", {"id": "y", "from": {"x": 1, "y": 1}, "to": {"x": 2}, "departAt": 0, "arriveAt": 1, "returnAt": 2}, _march("ok", {"mine": true})])
	markers.tick(2000.0, 1.0)
	await wait_frames(2)
	assert_gt(markers.draw_count, 0, "the good march still draws and nothing crashes")

func test_a_column_on_the_map_is_picked_and_lit() -> void:
	var markers := _markers([_march("a", {"mine": true}), _march("far", {"mine": false, "from": {"x": 60, "y": 60}, "to": {"x": 70, "y": 60}})])
	markers.tick(3000.0, 1.0)
	for id: String in ["a", "far"]:
		var m: Dictionary = markers._marches.filter(func(x: Dictionary) -> bool: return x["id"] == id)[0]
		var tile := RoutePath.point_at(markers._path(m), 0.5)
		assert_eq(markers.pick(Iso.tile_to_world(tile.x, tile.y)), "a" if id == "a" else "", "only one's own take orders")
	assert_eq(markers.pick(Vector2(-9000.0, -9000.0)), "")

func test_a_rally_waits_inside_its_camp_until_it_leaves() -> void:
	var m := _march("r", {"mine": true, "rallyId": "x", "departAt": 5000, "arriveAt": 9000, "returnAt": 13000})
	assert_true(MarchesModel.waits(m, 4999.0))
	assert_false(MarchesModel.waits(m, 5000.0))
	# In the yard: within the camp's own two by two squares, however many there are.
	var yard := Rect2(float(m["from"]["x"]), float(m["from"]["y"]), 2.0, 2.0)
	for n: int in [1, 4, 50]:
		var all := MarchMarkers.waiting(m, n)
		assert_between(all.size(), 2, MarchMarkers.YARD.size())
		for who: Array in all:
			assert_true(FigureLibrary.clips_of(who[0]).has("idle"), "%s stands or sits still" % who[0])
			assert_true(yard.grow(-0.2).has_point(Iso.world_to_tile(who[1])), "inside the walls")
	# Its card is opened from its token; on the map a tap there is a tap on the camp.
	var markers := _markers([m])
	markers.tick(3000.0, 1.0)
	await wait_process_frames(2)
	assert_gt(markers.draw_count, 0)
	var gate: Vector2 = markers._path(m)[0]
	assert_eq(markers.pick(Iso.tile_to_world(gate.x, gate.y)), "")
	markers.tick(5001.0, 1.0)
	assert_eq(markers.pick(Iso.tile_to_world(gate.x, gate.y)), "r", "on the road from the moment it leaves")

func test_a_march_to_a_village_is_help_even_when_an_older_server_does_not_say_so() -> void:
	var markers := _markers([_march("v", {"mine": true}), _march("n", {"to": {"x": 40, "y": 40}})])
	markers.map.snapshot["villages"] = [{"id": "village:3", "kind": Balance.data()["villages"]["kinds"][3], "x": 32, "y": 53, "need": "care", "day": 4}]
	markers.tick(5500.0, 1.0)
	var all := {}
	for m: Dictionary in markers._marches:
		all[m["id"]] = m
	assert_false(MarchesModel.battle_flash(all["v"], 5500.0))
	assert_eq(MarchesModel.need_of(all["v"]), "care")
	assert_true(MarchesModel.battle_flash(all["n"], 5500.0))
	await wait_process_frames(2)
	assert_gt(markers.draw_count, 0)

func test_a_beaten_post_stands_until_the_fight_on_the_map_is_won_and_the_fight_can_be_watched() -> void:
	var m := _march("a", {"mine": true, "returnAt": 65000.0})
	var markers := _markers([m])
	markers.map.snapshot["npcs"] = [{"id": "n", "kind": "outpost", "level": 7, "x": 32, "y": 53}]
	markers.tick(4000.0, 1.0)
	# The server takes it off the map the moment the column arrives.
	markers.map.snapshot = {"marches": [m], "npcs": []}
	markers.tick(5200.0, 1.0)
	assert_eq(markers._posts[Vector2i(32, 53)]["level"], 7)
	assert_eq(markers.pick_fight(markers.map.ground_at(Vector2i(32, 53)).position), "", "no report yet")
	markers.set_own([m.merged({"troops": {"infantry": 40}, "outcome": {"result": "victory"}}, true)])
	markers.tick(7000.0, 1.0)
	await wait_process_frames(2)
	var sign_: Vector2 = markers._watchable()[1]
	assert_eq(markers.pick_fight(sign_), "a")
	assert_eq(markers.pick_fight(sign_ + Vector2(400, 0)), "")
	markers.tick(5000.0 + MarchMarkers.WATCH_MS + 1.0, 1.0)
	assert_eq(markers.pick_fight(sign_), "", "old news")
