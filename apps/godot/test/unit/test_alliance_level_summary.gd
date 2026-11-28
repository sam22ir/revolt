extends GutTest
## AllianceBuildingsModel.level_summary: the alliance level, points to the next level and building slots, from the view and balance.

func test_level_and_slots_come_from_the_view() -> void:
	var s := AllianceBuildingsModel.level_summary({"level": 2, "donationPoints": 1500, "buildingSlots": 2, "buildings": [{"building": "field_hospital"}]})
	assert_eq(s["level"], 2)
	assert_eq(s["points"], 1500)
	assert_eq(s["slots_total"], 2)
	assert_eq(s["slots_used"], 1)
	assert_eq(s["next_points"], 3000, "the next level's threshold from balance")

func test_the_top_level_has_no_next_threshold() -> void:
	var top: int = Balance.data()["allianceLevels"].size()
	var s := AllianceBuildingsModel.level_summary({"level": top, "donationPoints": 99999, "buildingSlots": 5, "buildings": []})
	assert_eq(s["next_points"], -1)
	assert_eq(s["slots_used"], 0)

func test_a_missing_view_reads_as_level_one_with_nothing_built() -> void:
	var s := AllianceBuildingsModel.level_summary({})
	assert_eq(s["level"], 1)
	assert_eq(s["points"], 0)
	assert_eq(s["slots_total"], 1)
	assert_eq(s["next_points"], 1000)
