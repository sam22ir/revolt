extends GutTest
## The Ash Legion raid warning and how a raid shows in the reports (modern era).

const NOW := 1_000_000
const RAID := {"warnAt": NOW - 60_000, "arriveAt": NOW + 25 * 60_000, "force": {"infantry": 12, "sniper": 4, "tank": 0, "truck": 0}}

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_parse_keeps_a_good_warning_and_drops_anything_else() -> void:
	assert_eq(RaidModel.parse(RAID)["arriveAt"], NOW + 25 * 60_000)
	assert_eq(RaidModel.parse(null), {})
	assert_eq(RaidModel.parse({"arriveAt": "soon"}), {})
	assert_eq(RaidModel.parse({"arriveAt": 1, "warnAt": 0}), {}, "no force")

func test_it_shows_until_the_legion_arrives() -> void:
	assert_false(RaidModel.showing({}, NOW))
	assert_true(RaidModel.showing(RAID, NOW))
	assert_false(RaidModel.showing(RAID, int(RAID["arriveAt"])))
	assert_eq(RaidModel.ms_left(RAID, int(RAID["arriveAt"]) + 5), 0)

func test_the_banner_names_the_force_in_en_and_ar() -> void:
	Loc.era_id = "modern" # raids came with that era, and so did the plain name of its infantry
	TranslationServer.set_locale("en")
	var en := RaidModel.banner_text(RAID, NOW)
	assert_string_contains(en, "Ash Legion")
	assert_string_contains(en, "12 Infantry")
	assert_string_contains(en, "4 Sniper")
	assert_false(en.contains("Tank"), "zero troops are not listed")
	TranslationServer.set_locale("ar")
	assert_string_contains(RaidModel.banner_text(RAID, NOW), "فيلق الرماد")
	assert_eq(RaidModel.banner_text({}, NOW), "")

func _report(stolen: Dictionary) -> Dictionary:
	return {
		"id": "raid:a:1", "at": NOW, "target": {"kind": null, "level": 0, "x": 0, "y": 0}, "result": "defeat",
		"sent": {"infantry": 10, "sniper": 0, "tank": 0, "truck": 0}, "survivors": {"infantry": 4, "sniper": 0, "tank": 0, "truck": 0},
		"wounded": {"infantry": 5, "sniper": 0, "tank": 0, "truck": 0}, "lost": {"infantry": 1, "sniper": 0, "tank": 0, "truck": 0},
		"defenders": {"infantry": 12, "sniper": 0, "tank": 0, "truck": 0}, "defendersKilled": {"infantry": 3, "sniper": 0, "tank": 0, "truck": 0},
		"rounds": 4, "loot": {"food": 0, "materiel": 0, "funds": 0, "support": 0, "water": 0, "fuel": 0}, "seed": 9,
		"raid": {"stolen": stolen},
	}

func test_a_raid_report_lists_what_was_stolen_and_is_flagged() -> void:
	var stolen := {"food": 40, "materiel": 0, "funds": 12, "support": 0, "water": 0, "fuel": 0}
	var r := _report(stolen)
	assert_true(MapMessages.is_report(r))
	assert_true(ReportsModel.row(r)["raid"])
	var d := ReportsModel.detail(r)
	assert_true(d["raid"])
	assert_eq((d["stolen"] as Array).size(), 2)
	assert_eq(d["stolen"][0], {"id": "food", "amount": 40})
	assert_eq(d["mine"][0]["survivors"], 4)

func test_an_ordinary_report_is_not_a_raid() -> void:
	var r := _report({})
	r.erase("raid")
	assert_false(ReportsModel.row(r)["raid"])
	assert_eq(ReportsModel.detail(r)["stolen"], [])
