extends GutTest
## The alliance's village page: one scroll with the steps of a building, soldiers who build it, and the pages behind it.

const NOW := 1000.0

func _alliance(buildings: Array, extra := {}) -> Dictionary:
	return {"id": "a", "name": "N", "tag": "T", "myRank": "leader", "level": 2, "donationPoints": 100, "buildingSlots": 3, "hq": {"x": 5, "y": 5}, "buildings": buildings, "members": [], "maxMembers": 20, "lessons": {}, "today": {"day": 1, "gives": 1}, "lanternSlots": 3, "territory": []}.merged(extra, true)

func _hospital(extra := {}) -> Dictionary:
	return {"building": "field_hospital", "x": 9, "y": 9, "level": 0, "status": "building", "active": true, "donationNeed": {"food": 100}, "donated": {"food": 100}, "workers": 0, "workersNeed": 40, "workersMax": 120,
		"workersOnWay": 0, "marches": [], "work": 40.0 * 300000.0, "workDone": 0.0, "workAt": null, "finishAt": null, "buildMs": 300000.0}.merged(extra, true)

func _page(b: Dictionary, state := {}) -> VillagePanel:
	var page: VillagePanel = add_child_autofree(VillagePanel.new())
	page.render(_alliance([b]), "liberation", {}, 2, state, NOW)
	page.choose("field_hospital")
	return page

func _texts(of: Node) -> String:
	return "\n".join(of.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))

func _button(of: Node, text: String) -> Array:
	return of.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text)

func test_the_steps_of_a_building() -> void:
	assert_eq(AllianceBuildingsModel.step_of(_hospital({"donated": {"food": 5}})), "supplies")
	assert_eq(AllianceBuildingsModel.step_of(_hospital()), "soldiers")
	assert_eq(AllianceBuildingsModel.step_of(_hospital({"workersOnWay": 5})), "coming")
	assert_eq(AllianceBuildingsModel.step_of(_hospital({"workers": 5, "workersOnWay": 5})), "building")
	assert_eq(AllianceBuildingsModel.step_of(_hospital({"status": "done"})), "done")

func test_each_step_says_what_to_do_with_one_button() -> void:
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var page := _page(_hospital({"donated": {"food": 5}}))
		assert_string_contains(_texts(page._place), Loc.t("raising.supplies"))
		assert_eq(_button(page._place, Loc.t("alliance.buildings.donate")).size(), 1)
		assert_eq(_button(page._place, Loc.t("alliance.buildings.sendWorkers")).size(), 0, "not before its supplies are in")
		page = _page(_hospital())
		assert_string_contains(_texts(page._place), Loc.t("raising.needs"))
		assert_eq(_button(page._place, Loc.t("alliance.buildings.sendWorkers")).size(), 1)
		page = _page(_hospital({"workers": 40, "workAt": NOW, "finishAt": NOW + 300000.0}))
		assert_string_contains(_texts(page._place), Loc.t("raising.atWork", {"count": Fmt.amount(lang, 40), "time": Fmt.duration(300000.0)}))
		assert_eq(_button(page._place, Loc.t("alliance.buildings.sendWorkers")).size(), 1, "more of them make it faster")
		page = _page(_hospital({"workers": 120, "workAt": NOW, "finishAt": NOW + 100000.0}))
		assert_eq(_button(page._place, Loc.t("alliance.buildings.sendWorkers")).size(), 0, "no room for more")
		assert_false(_texts(page).contains("{"), lang)
	TranslationServer.set_locale("en")

func test_the_call_for_soldiers_goes_out_once() -> void:
	var page := _page(_hospital())
	watch_signals(page)
	_button(page._place, Loc.t("raising.call"))[0].pressed.emit()
	assert_signal_emitted_with_parameters(page, "call_requested", ["field_hospital"])
	page.called("field_hospital")
	assert_true(_button(page._place, Loc.t("raising.called"))[0].disabled)

func test_the_pages_behind_it_lead_back() -> void:
	var page := _page(_hospital(), {"sparks": {"have": 70.0, "day": 5.0, "donated": 0.0, "bought": {}}})
	assert_string_contains((page._rooms["shop"] as ListRow).subtitle.text, "70")
	assert_false(page.step_back(), "the village itself: the page closes")
	for room: String in VillagePanel.ROOMS:
		(page._rooms[room] as ListRow).pressed.emit()
		assert_eq(page.part, room)
		assert_false(page._homes.visible)
		assert_true(page._back.visible)
		assert_true(page.step_back())
		assert_true(page._homes.visible)

func test_the_picture_stands_on_ground_of_its_own() -> void:
	# A layer of the map's texture array cannot be read on a phone: it was drawn black.
	assert_false(FileAccess.get_file_as_string("res://scripts/alliance/village_picture.gd").contains("get_layer_data"))
	assert_true((load(VillagePicture.GROUND) as Texture2D) is CompressedTexture2D)

func test_the_squares_buildings_stand_on() -> void:
	assert_eq(AllianceBuildingsModel.ground_of("field_hospital", Vector2i(9, 9)), Rect2i(9, 9, 2, 2))
	assert_eq(AllianceBuildingsModel.ground_of("lantern_3", Vector2i(9, 9)), Rect2i(9, 9, 1, 1))
	assert_eq(AllianceBuildingsModel.hq_ground(Vector2i(9, 9)), Rect2i(8, 8, 3, 3))
	assert_eq(AllianceGhostModel.corner_at(Iso.tile_to_world(10.0, 10.0), 2), Vector2i(9, 9), "the finger is in its middle")
	assert_eq(AllianceGhostModel.corner_at(Iso.tile_to_world(9.5, 9.5), 1), Vector2i(9, 9))
	var snap := {"allied": [{"building": "academy", "x": 20, "y": 20, "level": 2, "tag": "FAR", "mine": false}], "bases": [], "npcs": [], "hqs": [], "marches": []}
	var places := MapPlaces.all(snap)
	assert_eq(places.size(), 1)
	assert_eq(places[0]["centre"], Iso.tile_to_world(21.0, 21.0))
	assert_eq(MapPlaces.ground(places[0]), Rect2i(20, 20, 2, 2))
