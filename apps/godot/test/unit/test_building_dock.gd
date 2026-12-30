extends GutTest
## The board of a tapped building and the light on it.

const NOW := 1_800_000_000_000

func after_each() -> void:
	TranslationServer.set_locale("en")

func _levels(extra := {}) -> Dictionary:
	var out := {}
	for id: String in Balance.data()["buildingIds"]:
		out[id] = 2
	out["hq"] = 5
	out.merge(extra, true)
	return out

func _model(id: String, rich := true, queue: Variant = null, levels := {}) -> Dictionary:
	var have := 999999.0 if rich else 0.0
	return BuildingPanelModel.build(id, _levels(levels), {"food": have, "materiel": have, "funds": have, "support": have}, queue, NOW, {})

func _dock(m: Dictionary, jobs := []) -> BuildingDock:
	var dock: BuildingDock = add_child_autofree(BuildingDock.new())
	dock.show_for(m["id"])
	dock.update_model(m, jobs, "")
	return dock

func test_upgrade_is_sent_at_once_only_when_everything_is_there() -> void:
	var dock := _dock(_model("farm"))
	watch_signals(dock)
	dock.button("upgrade").pressed.emit()
	assert_signal_emitted_with_parameters(dock, "action", ["upgrade_now"])
	var poor := _dock(_model("farm", false))
	watch_signals(poor)
	poor.button("upgrade").pressed.emit()
	assert_signal_emitted_with_parameters(poor, "action", ["upgrade"])

func test_it_says_why_an_upgrade_must_wait() -> void:
	var held := _model("farm", true, null, {"hq": 2})
	assert_false(held["next"]["ok"])
	var texts := _dock(held).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert_true(texts.has(Loc.t("reason." + String(held["next"]["reason"]), {"level": "3"})), String(held["next"]["reason"]))

func test_each_building_has_its_own_work_between_upgrade_and_info() -> void:
	assert_eq(_dock(_model("barracks")).kinds(), ["upgrade", "train", "info"])
	assert_eq(_dock(_model("farm")).kinds(), ["upgrade", "info"])

func test_all_work_in_the_building_has_a_bar_and_a_speed_up() -> void:
	var queue := {"building": "barracks", "toLevel": 3, "startedAt": NOW - 1000, "endsAt": NOW + 3000, "kind": "upgrade2"}
	var jobs := CampJobs.list({"training": {"startedAt": NOW - 500, "endsAt": NOW + 500}, "healing": {"startedAt": NOW, "endsAt": NOW + 9000}}, NOW)
	var dock := _dock(_model("barracks", true, queue), jobs)
	assert_eq(dock._bars.keys(), ["upgrade2", "training"], "the infirmary's work is not shown here")
	assert_false(dock.kinds().has("upgrade"), "it is being upgraded")
	watch_signals(dock)
	var quick := dock.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is SpeedButton)
	quick[0].pressed.emit()
	assert_signal_emitted_with_parameters(dock, "faster", ["upgrade2"])
	assert_eq((dock._bars["training"]["time"] as Label).text, Fmt.duration(500.0))

func test_it_fits_a_phone_in_both_languages() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		for id: String in ["barracks", "infirmary", "academy", "hero_hall", "hq", "treasury"]:
			var dock := _dock(_model(id))
			await wait_frames(1)
			assert_lte(dock.get_combined_minimum_size().x, 1048.0, "%s %s" % [lang, id])

func test_the_light_lifts_the_chosen_building_and_puts_the_last_one_back() -> void:
	var picture: CampPicture = add_child_autofree(CampPicture.new())
	picture.build()
	picture.set_state(_levels(), [], NOW)
	var spot: CampSpotlight = add_child_autofree(CampSpotlight.new(picture))
	spot.choose("farm", 1, true)
	assert_true(spot.visible)
	var farm := picture._houses.get_node("farm") as Node2D
	assert_gt(farm.z_index, CampSpotlight.Z)
	spot.choose("barracks", 1, true)
	assert_eq(farm.z_index, 0)
	assert_eq(farm.scale, Vector2.ONE)
	spot.choose("", 1, true)
	assert_false(spot.visible)
	assert_eq((picture._houses.get_node("barracks") as Node2D).z_index, 0)
