extends GutTest
## The living map: the ground each place takes and where a tap finds it, the neighbours the game runs, the fortress's light, and that nothing
## is placed on water.

const SIZE := 64

func after_each() -> void:
	TranslationServer.set_locale("en")

func _camp(id: String, x: int, y: int, ally := 1) -> Dictionary:
	return {"id": id, "name": 3, "ally": ally, "level": 4, "look": 2, "fighters": 160, "x": x, "y": y}

func _snap() -> Dictionary:
	return {
		"size": SIZE, "terrainSeed": 12345, "now": 1000.0, "hqs": [], "marches": [], "rallies": [],
		"bases": [{"tag": "AAAA", "x": 4, "y": 4, "mine": true, "alliance": null}],
		"npcs": [{"id": "f", "kind": "fortified_line", "level": LadderModel.fort_level(), "x": 30, "y": 30, "region": 1}, {"id": "r", "kind": "patrol", "level": 3, "x": 13, "y": 11, "region": null, "camp": "c1", "until": 601000.0}],
		"neighbours": {"camps": [_camp("c1", 10, 10), _camp("c2", 40, 12, 0)], "marches": []},
		"liberations": [{"region": 2, "at": {"x": 50, "y": 40}, "until": null, "alliance": null, "ally": 1}, {"region": 3, "until": 5.0, "alliance": null}],
	}

func _names(snap: Dictionary, world: Vector2) -> Vector2i:
	return MapPicker.pick(snap, SIZE, world)

func test_a_fortress_is_tapped_anywhere_on_its_walls_and_marked_as_wide() -> void:
	var snap := _snap()
	var middle := Iso.tile_center(30, 30)
	for d: Vector2 in [Vector2.ZERO, Vector2(150, 0), Vector2(-150, 10), Vector2(0, 80), Vector2(0, -170)]:
		assert_eq(_names(snap, middle + d), Vector2i(30, 30), str(d))
	assert_ne(_names(snap, middle + Vector2(260, 0)), Vector2i(30, 30))
	var place := MapPlaces.named(MapPlaces.all(snap), Vector2i(30, 30))
	assert_gt(MapPlaces.half_width(place), Iso.TILE_W * 1.9, "more than four tiles across")
	assert_eq(MapPlaces.ground(place), Rect2i(28, 28, 5, 5))

func test_camps_of_every_kind_are_two_tiles_across() -> void:
	var snap := _snap()
	for at: Vector2i in [Vector2i(4, 4), Vector2i(10, 10), Vector2i(40, 12)]:
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			assert_eq(_names(snap, Iso.tile_center(at.x + d.x, at.y + d.y)), at, "%s +%s" % [at, d])
	assert_eq(_names(snap, Iso.tile_center(50, 40)), Vector2i(50, 40), "a freed fortress")

func test_a_sight_is_tapped_on_any_of_its_ground() -> void:
	var sight := {"id": "roman_city", "x": 20.0, "y": 50.0, "span": 4, "edge": false}
	for d: Vector2i in [Vector2i(-2, -1), Vector2i(1, 1), Vector2i(0, -1)]:
		assert_eq(MapPicker.pick(_snap(), SIZE, Iso.tile_center(20 + d.x, 50 + d.y), [sight]), Vector2i(20, 50), str(d))

func test_calls_come_from_neighbours_and_run_out() -> void:
	var snap := _snap()
	var call := NeighbourModel.nearest_call(snap, Vector2i(4, 4), 1000.0)
	assert_eq(call["camp"]["id"], "c1")
	assert_eq(call["left_ms"], 600000.0)
	assert_eq(NeighbourModel.nearest_call(snap, Vector2i(4, 4), 700000.0), {})
	assert_eq(NeighbourModel.nearest_call(snap, Vector2i(60, 60), 1000.0), {}, "too far to hear")

func test_a_neighbours_message_changes_only_what_it_says() -> void:
	var snap := _snap()
	var next := NeighbourModel.merged(snap, {"gone": ["r"], "npcs": [{"id": "n", "kind": "patrol", "level": 1, "x": 1, "y": 1, "region": null}], "neighbours": {"camps": [_camp("c1", 10, 10)], "marches": []}, "now": 2000.0})
	assert_eq(next["npcs"].map(func(n: Dictionary) -> String: return n["id"]), ["f", "n"])
	assert_eq(NeighbourModel.camps(next).size(), 1)
	assert_eq(NeighbourModel.camps(snap).size(), 2, "the old one is left alone")
	assert_eq(next["bases"], snap["bases"])
	var frame := JSON.stringify({"type": "neighbours", "gone": [], "npcs": [], "neighbours": {"camps": [], "marches": []}, "now": 5})
	assert_not_null(MapMessages.parse(frame))
	assert_null(MapMessages.parse(JSON.stringify({"type": "neighbours", "gone": [], "now": 5})))

func test_standing_grows_with_help() -> void:
	assert_eq([0, 1, 2, 3, 9, 10, 25, 99].map(NeighbourModel.standing), [0, 1, 1, 2, 2, 3, 4, 4])
	assert_eq([0, 1, 3, 25].map(NeighbourModel.to_next), [1, 2, 7, 0])
	assert_eq(NeighbourModel.helps({"friends": {"1": 4.0}}, 1), 4)
	assert_eq(NeighbourModel.regions_of(_snap(), 1), [2])

func test_the_sheet_says_who_and_what_in_en_and_ar() -> void:
	var snap := _snap()
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var panel: TilePanel = add_child_autofree(TilePanel.new())
		var said := func(at: Vector2i) -> String:
			panel.show_tile(at)
			panel.update_view(snap, "plain", "", "", 1000.0, [], {"friends": {"1": 1}})
			return "\n".join(panel.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return not l.is_queued_for_deletion()).map(func(l: Label) -> String: return l.text))
		assert_string_contains(said.call(Vector2i(10, 10)), NeighbourModel.name_of(3))
		assert_string_contains(said.call(Vector2i(10, 10)), Loc.t("neighbour.standing.1"))
		assert_string_contains(said.call(Vector2i(13, 11)), Loc.t("neighbour.raiders"))
		assert_string_contains(said.call(Vector2i(30, 30)), Loc.t("fortress.desc"))
		assert_string_contains(said.call(Vector2i(50, 40)), NeighbourModel.ally_name(1))
		for at: Vector2i in [Vector2i(10, 10), Vector2i(13, 11), Vector2i(30, 30), Vector2i(50, 40)]:
			assert_false(String(said.call(at)).contains("{"), lang)
			assert_false(String(said.call(at)).contains("neighbour."), lang)
		var sheet: NeighboursSheet = add_child_autofree(NeighboursSheet.new())
		sheet.open()
		sheet.update_view(snap, Vector2i(4, 4), {"friends": {"1": 3}}, 1000.0, 1200.0)
		var text := "\n".join(sheet.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		for ally in NeighbourModel.allies():
			assert_string_contains(text, NeighbourModel.ally_name(ally))
		assert_string_contains(text, NeighbourModel.name_of(3))

func test_the_alarm_is_put_away_once_heard() -> void:
	var pill: AlarmPill = add_child_autofree(AlarmPill.new())
	watch_signals(pill)
	var call := NeighbourModel.nearest_call(_snap(), Vector2i(4, 4), 1000.0)
	pill.show_for(call)
	assert_true(pill.visible)
	pill.pressed.emit()
	assert_signal_emitted_with_parameters(pill, "answered", [Vector2i(13, 11)])
	pill.show_for(call)
	assert_false(pill.visible)

func test_no_hall_is_offered_against_water() -> void:
	var flags := PackedByteArray()
	flags.resize(SIZE * SIZE)
	flags[20 * SIZE + 20] = Geography.GEO_WADI
	assert_false(MapMath.dry_ground(flags, SIZE, 20, 20, 2, 1))
	assert_false(MapMath.dry_ground(flags, SIZE, 18, 18, 2, 1), "its bank")
	assert_true(MapMath.dry_ground(flags, SIZE, 17, 17, 2, 1))
	assert_true(MapMath.dry_ground(flags, SIZE, 22, 20, 2, 1))

func test_the_fortress_beats_like_a_heart() -> void:
	var most := 0.0
	for i in 100:
		var b := FortressAura.beat(i * 26.0)
		assert_between(b, 0.0, 1.0)
		most = maxf(most, b)
	assert_gt(most, 0.95)
