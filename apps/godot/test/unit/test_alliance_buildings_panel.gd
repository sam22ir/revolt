extends GutTest
## AllianceBuildingsPanel: the leader sees the build list for the era, members do not; each building row offers Donate while the
## donation is open and Send workers once it is complete; without an HQ the tab says so.

func _alliance(rank: String, hq: Variant, buildings: Array) -> Dictionary:
	return {"id": "a1", "name": "Wolves", "tag": "WLF", "myRank": rank, "members": [], "maxMembers": 30, "hq": hq, "buildings": buildings, "territory": []}

func _buttons(root: Node, text: String) -> Array:
	return root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text)

func test_the_leader_sees_the_buildings_the_era_still_offers() -> void:
	var panel: AllianceBuildingsPanel = add_child_autofree(AllianceBuildingsPanel.new())
	panel.render(_alliance("leader", {"x": 1, "y": 1}, []), "liberation")
	assert_true(panel._build_card.visible)
	assert_eq(panel._build_rows.get_child_count(), 3)
	assert_eq(_buttons(panel, Loc.t("alliance.buildings.build")).size(), 3)

func test_members_do_not_see_the_build_list() -> void:
	var panel: AllianceBuildingsPanel = add_child_autofree(AllianceBuildingsPanel.new())
	panel.render(_alliance("member", {"x": 1, "y": 1}, []), "liberation")
	assert_false(panel._build_card.visible)
	assert_true(panel._list_card.visible)

func test_without_an_hq_the_tab_says_to_place_one() -> void:
	var panel: AllianceBuildingsPanel = add_child_autofree(AllianceBuildingsPanel.new())
	panel.render(_alliance("leader", null, []), "liberation")
	assert_true(panel._intro.visible)
	assert_false(panel._build_card.visible)
	assert_false(panel._list_card.visible)

func test_a_building_offers_donate_while_open_and_send_workers_once_donated() -> void:
	var panel: AllianceBuildingsPanel = add_child_autofree(AllianceBuildingsPanel.new())
	var need: Dictionary = AllianceBuildingsModel.def_of("training_camp")["donation"]
	var open := {"building": "training_camp", "status": "building", "donated": {}, "donationNeed": need, "workers": 0, "workersNeed": 50, "workersOnWay": 0, "active": true}
	var done := open.duplicate()
	done["donated"] = need
	panel.render(_alliance("member", {"x": 1, "y": 1}, [open]), "liberation")
	assert_eq(_buttons(panel, Loc.t("alliance.buildings.donate")).size(), 1)
	var send := _buttons(panel, Loc.t("alliance.buildings.sendWorkers"))
	assert_eq(send.size(), 1, "Send workers is always shown while the build stands")
	assert_true(send[0].disabled, "off until the donation is complete")
	panel.render(_alliance("member", {"x": 1, "y": 1}, [done]), "liberation")
	assert_eq(_buttons(panel, Loc.t("alliance.buildings.donate")).size(), 0)
	send = _buttons(panel, Loc.t("alliance.buildings.sendWorkers"))
	assert_eq(send.size(), 1)
	assert_false(send[0].disabled, "on once the donation is complete")
