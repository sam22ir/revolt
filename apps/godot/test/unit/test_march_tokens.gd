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
	all.update_view([_march("a", {"outcome": {"result": "victory"}})], 6000.0)
	assert_same(all._card.get_child(0), first)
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

func test_a_harvest_at_its_site_can_be_recalled_from_its_card_and_only_there() -> void:
	var all := _tokens([_harvest()], 500.0)
	watch_signals(all)
	_open(all, "h1", [_harvest()], 500.0)
	assert_false(_card_buttons(all, Loc.t("harvest.recall"))[0].visible, "on the way out")
	all.update_view([_harvest()], 3000.0)
	assert_true(_card_buttons(all, Loc.t("harvest.recall"))[0].visible)
	_card_buttons(all, Loc.t("harvest.recall"))[0].pressed.emit()
	assert_signal_emitted_with_parameters(all, "recall_requested", ["h1"])
	all.show_notice("already_leaving")
	all.update_view([_harvest()], 3000.0)
	assert_true(_texts(all._card).has(Loc.t("reason.already_leaving")))
	all.update_view([_harvest()], 6000.0)
	assert_false(_card_buttons(all, Loc.t("harvest.recall"))[0].visible, "coming home")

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
