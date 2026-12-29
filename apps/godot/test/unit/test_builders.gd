extends GutTest
## Two teams of builders: which jobs there are, what the top bar says of them, how the camp shows both, and what a card says when the stores
## cannot pay yet.

const NOW := 10_000

func _state() -> Dictionary:
	return {"queue": {"building": "farm", "toLevel": 5, "startedAt": 0, "endsAt": 90_000}, "queue2": {"building": "armory", "toLevel": 3, "startedAt": 0, "endsAt": 40_000}}

func _levels(hq := 5) -> Dictionary:
	var out := {}
	for id: String in Balance.data()["buildingIds"]:
		out[id] = 2
	out["hq"] = hq
	return out

func test_the_jobs_of_a_state_know_their_team() -> void:
	var jobs := Builders.of_state(_state())
	assert_eq(jobs.map(func(j: Dictionary) -> String: return j["kind"]), ["upgrade", "upgrade2"])
	assert_eq(Builders.sites(jobs), ["farm", "armory"] as Array[String])
	assert_eq(Builders.at(jobs, "armory")["kind"], "upgrade2")
	assert_null(Builders.at(jobs, "hq"))
	assert_eq(Builders.soonest(jobs)["building"], "armory")
	assert_eq(Builders.of_state({"queue": null}), [])
	assert_eq(Builders.count({"hq": Builders.second_from() - 1}), 1)
	assert_eq(Builders.count({"hq": Builders.second_from()}), 2)

func test_both_sites_have_scaffolds_and_workers() -> void:
	var sites := Builders.of_state(_state())
	var summary := CampSummary.build(_levels(), sites, {}, {})
	assert_eq(summary["sites"], ["farm", "armory"] as Array[String])
	var one := CampSummary.build(_levels(), sites[0], {}, {})
	assert_gt(CampCast.cast(summary, NOW).size(), CampCast.cast(one, NOW).size())
	var view: BaseView = add_child_autofree(BaseView.new())
	view.build()
	view.set_state(_levels(), sites, NOW, summary)
	assert_true(view.is_shaded("farm") and view.is_shaded("armory"))
	assert_false(view.is_shaded("hq"))

func test_the_carpenter_speaks_when_either_site_starts_or_is_done() -> void:
	var none := {"sites": []}
	var one := {"sites": ["farm"]}
	var two := {"sites": ["farm", "armory"]}
	var says := func(a: Dictionary, b: Dictionary) -> Array: return CampEvents.between(a, b, 0, 1).map(func(e: Dictionary) -> String: return e["line"])
	assert_eq(says.call(one, two), ["building"])
	assert_eq(says.call(two, one), ["built"])
	assert_eq(says.call(one, one), [])
	assert_eq(says.call(one, none), ["built"])

func test_how_long_until_the_stores_can_pay() -> void:
	var rates := {"food": 100.0, "funds": 50.0}
	var cap := {"food": 1000, "funds": 1000}
	assert_eq(BuildingPanelModel.enough_ms({"food": 200, "funds": 100}, {"food": 300, "funds": 100}, rates, cap), 0)
	assert_eq(BuildingPanelModel.enough_ms({"food": 200, "funds": 100}, {"food": 100, "funds": 0}, rates, cap), 2 * 3_600_000, "the slowest decides")
	assert_eq(BuildingPanelModel.enough_ms({"food": 2000}, {"food": 0}, rates, cap), BuildingPanelModel.NEVER, "more than the stores hold")
	assert_eq(BuildingPanelModel.enough_ms({"materiel": 5}, {}, rates, cap), BuildingPanelModel.NEVER, "nothing makes it")

func test_the_command_post_says_when_a_second_team_comes_with_it() -> void:
	var m := BuildingPanelModel.build("hq", _levels(Builders.second_from() - 1), {}, null, NOW)
	assert_true(m["next"]["team"])
	assert_false(BuildingPanelModel.build("hq", _levels(Builders.second_from()), {}, null, NOW)["next"]["team"])
	assert_false(BuildingPanelModel.build("farm", _levels(Builders.second_from() - 1), {}, null, NOW)["next"]["team"])

func test_a_card_that_cannot_be_paid_leads_to_the_map() -> void:
	var panel: BuildingPanel = add_child_autofree(BuildingPanel.new())
	watch_signals(panel)
	panel.open_for("farm")
	var rates := {"food": 100.0, "materiel": 100.0, "funds": 100.0}
	panel.update_model(BuildingPanelModel.build("farm", _levels(), {"food": 0.0, "materiel": 0.0, "funds": 0.0}, null, NOW, rates), "algeria")
	var texts: Array = panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert_has(texts, Loc.t("panel.enoughIn", {"time": Fmt.duration(96.0 * 60_000.0)}), "160 funds at 100 an hour")
	for b: Button in panel.find_children("*", "Button", true, false):
		if b.text == Loc.t("panel.getMore"):
			b.pressed.emit()
	assert_signal_emitted(panel, "map_requested")
