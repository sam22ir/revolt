extends GutTest
## AllianceBuildingsModel: what can be started, the donation progress and what a donation gives (clamped), the worker strength, the
## marker state, the effect numbers and the HQ-move loss. Also the buildings_changed frame of the alliance socket.

func _build(id: String, donated := {}, status := "building", workers := 0, on_way := 0, active := true) -> Dictionary:
	return {
		"x": 3, "y": 4, "building": id, "status": status, "donated": donated,
		"donationNeed": AllianceBuildingsModel.def_of(id)["donation"], "workers": workers,
		"workersNeed": AllianceBuildingsModel.def_of(id)["workers"], "workersOnWay": on_way, "active": active,
	}

func test_the_ids_and_eras_come_from_the_balance_table() -> void:
	assert_eq(AllianceBuildingsModel.village_ids("liberation"), ["field_hospital", "command_post", "training_camp", "shared_store", "lookout_tower", "academy"])
	assert_eq(AllianceBuildingsModel.village_ids("modern"), ["radio_tower", "supply_depot"])
	assert_eq(AllianceBuildingsModel.era_of("radio_tower"), "modern")
	assert_eq(AllianceBuildingsModel.era_of("nope"), "")
	assert_eq(AllianceBuildingsModel.def_of("nope"), {})

func test_startable_lists_the_era_buildings_not_yet_started() -> void:
	assert_eq(AllianceBuildingsModel.startable("liberation", []), ["field_hospital", "command_post", "training_camp", "shared_store", "lookout_tower", "academy"])
	assert_eq(AllianceBuildingsModel.startable("liberation", [{"building": "command_post"}]), ["field_hospital", "training_camp", "shared_store", "lookout_tower", "academy"])
	assert_eq(AllianceBuildingsModel.startable("modern", [{"building": "radio_tower"}]), ["supply_depot"])
	assert_eq(AllianceBuildingsModel.startable("modern", [{"building": "radio_tower"}, {"building": "supply_depot"}]), [])

func test_the_worker_troop_is_infantry_then_trucks() -> void:
	assert_eq(AllianceBuildingsModel.worker_troop("liberation"), "infantry")
	assert_eq(AllianceBuildingsModel.worker_troop("modern"), "truck")
	assert_gt(AllianceBuildingsModel.map_size(), 0)

func test_progress_counts_donations_clamped_to_each_need() -> void:
	var b := _build("field_hospital", {"food": 150, "materiel": 400})
	var p := AllianceBuildingsModel.progress(b)
	# Need 300 food and 200 materiel (funds 200 too): 150 + 200 of 700 is well short, and the extra materiel does not count.
	assert_eq(p["donation_total"], 700)
	assert_eq(p["donation_given"], 350)
	assert_false(p["donation_met"])
	var full := AllianceBuildingsModel.progress(_build("field_hospital", AllianceBuildingsModel.def_of("field_hospital")["donation"]))
	assert_true(full["donation_met"])
	assert_eq(full["donation_fraction"], 1.0)

func test_donation_left_and_the_amounts_a_gift_gives_are_clamped() -> void:
	var b := _build("field_hospital", {"food": 250, "materiel": 0, "funds": 200})
	var left := AllianceBuildingsModel.donation_left(b)
	assert_eq(left["food"], 50)
	assert_eq(left["materiel"], 200)
	assert_eq(left["funds"], 0)
	var given := AllianceBuildingsModel.donate_amounts(b, {"food": 500, "materiel": 50, "funds": 9}, {"food": 40, "materiel": 999, "funds": 9})
	assert_eq(given["food"], 40, "the donor's stock is the limit")
	assert_eq(given["materiel"], 50)
	assert_eq(given["funds"], 0, "a finished resource gives nothing")
	assert_eq(AllianceBuildingsModel.total_of(given), 90)
	assert_eq(AllianceBuildingsModel.donate_amounts(b, {}, {"food": 9})["food"], 0, "no offer gives nothing")
	assert_eq(AllianceBuildingsModel.donate_amounts(b, {"food": -5}, {"food": 9})["food"], 0, "a negative offer gives nothing")

func test_donating_stops_once_the_donation_is_met_or_the_build_is_done() -> void:
	assert_true(AllianceBuildingsModel.can_donate(_build("training_camp")))
	assert_false(AllianceBuildingsModel.can_donate(_build("training_camp", AllianceBuildingsModel.def_of("training_camp")["donation"])))
	assert_false(AllianceBuildingsModel.can_donate(_build("training_camp", {}, "done")))

func test_workers_wanted_and_the_most_a_member_may_send() -> void:
	var full: Dictionary = AllianceBuildingsModel.def_of("field_hospital")["donation"]
	var b := _build("field_hospital", full, "building", 10, 5)
	assert_eq(AllianceBuildingsModel.workers_wanted(b), 25)
	assert_true(AllianceBuildingsModel.can_send_workers(b))
	assert_eq(AllianceBuildingsModel.workers_max(b, 7), 7, "troops at home bound the send")
	assert_eq(AllianceBuildingsModel.workers_max(b, 99), 25, "the build bounds it")
	assert_eq(AllianceBuildingsModel.workers_max(b, -3), 0)
	assert_false(AllianceBuildingsModel.can_send_workers(_build("field_hospital", {}, "building", 0)), "no workers before the donation")
	assert_false(AllianceBuildingsModel.can_send_workers(_build("field_hospital", full, "building", 30, 10)), "nothing wanted")

func test_marker_state_is_inactive_when_cut_off_else_done_or_building() -> void:
	assert_eq(AllianceBuildingsModel.marker_state(_build("field_hospital", {}, "building", 0, 0, false)), "inactive")
	assert_eq(AllianceBuildingsModel.marker_state(_build("field_hospital", {}, "done")), "done")
	assert_eq(AllianceBuildingsModel.marker_state(_build("field_hospital", {}, "building")), "building")

func test_effect_numbers_are_whole_percentages_riders_and_tiles() -> void:
	assert_almost_eq(AllianceBuildingsModel.gives("field_hospital", 1), 0.2, 0.001)
	assert_almost_eq(AllianceBuildingsModel.gives("field_hospital", 9), 0.4, 0.001, "never past the last level")
	assert_eq(AllianceBuildingsModel.gives("field_hospital", 0), 0.0)
	assert_string_contains(AllianceBuildingsModel.effect_text("training_camp", 2), Fmt.amount(Fmt.lang(), 14))

func test_an_hq_move_refusal_names_the_buildings_it_would_lose() -> void:
	assert_eq(AllianceBuildingsModel.lost_ids({"reason": "buildings_will_be_lost", "buildings": ["field_hospital", "radio_tower"]}), ["field_hospital", "radio_tower"])
	assert_eq(AllianceBuildingsModel.lost_ids({"reason": "tile_taken"}), [])
	assert_eq(AllianceBuildingsModel.lost_ids({"buildings": [3, "command_post"]}), ["command_post"], "malformed entries are dropped")

func test_territory_tiles_drop_malformed_entries() -> void:
	assert_eq(AllianceBuildingsModel.territory_tiles([{"x": 1, "y": 2}, "junk", {"x": "a", "y": 0}, {"x": 5.0, "y": 6}]), [Vector2i(1, 2), Vector2i(5, 6)])
	assert_eq(AllianceBuildingsModel.territory_tiles(null), [])

func test_the_socket_reads_a_buildings_changed_frame() -> void:
	assert_eq(AllianceMessages.parse('{"type":"buildings_changed"}'), {"type": "buildings_changed"})
	assert_null(AllianceMessages.parse('{"type":"buildings_gone"}'))

func test_send_lock_says_why_workers_cannot_be_sent() -> void:
	var full: Dictionary = AllianceBuildingsModel.def_of("field_hospital")["donation"]
	assert_eq(AllianceBuildingsModel.send_lock(_build("field_hospital", {}, "building", 0)), AllianceBuildingsModel.LOCK_DONATE, "donation first")
	assert_eq(AllianceBuildingsModel.send_lock(_build("field_hospital", full, "building", 30, 10)), AllianceBuildingsModel.LOCK_NOTHING, "nothing wanted")
	assert_eq(AllianceBuildingsModel.send_lock(_build("field_hospital", full, "building", 10, 5)), AllianceBuildingsModel.LOCK_NONE)
	assert_eq(AllianceBuildingsModel.send_lock(_build("field_hospital", full, "done", 40)), AllianceBuildingsModel.LOCK_DONE)
	assert_eq(AllianceBuildingsModel.can_send_workers(_build("field_hospital", {}, "building", 0)), false, "agrees with can_send_workers")
