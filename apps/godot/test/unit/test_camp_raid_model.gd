extends GutTest
## The live raid's figures (docs/camp-3d-plan.md, phase 3c): each beat of GuideRaidModel's picture maps to one figure's action, the
## strikes come from the right side, the outcome sends the defenders and the raiders the right way, and the camp's people step
## aside only near the wall.

func test_a_raider_runs_in_and_both_sides_fall_with_the_fall_clip() -> void:
	assert_eq(CampRaidModel.beat_action("enemy_walks", FigureModel.RAIDER), "run")
	assert_eq(CampRaidModel.beat_action("enemy_falls", FigureModel.RAIDER), "fall")
	assert_eq(CampRaidModel.beat_action("home_falls", FigureModel.INFANTRY), "fall")
	assert_false(FigureModel.LOOPING.has("fall"))

func test_a_fall_lies_a_moment_then_a_lost_figure_sinks_and_a_wounded_one_gets_up() -> void:
	assert_eq(CampRaidModel.LIE_S, 1.5)
	assert_gt(CampRaidModel.SINK_M, 0.0)
	assert_eq(CampRaidModel.FALL_ACTION, "fall")

func test_only_a_raider_walks_in_and_only_a_broken_wall_cheers_the_raiders() -> void:
	assert_eq(CampRaidModel.beat_action("enemy_walks", FigureModel.INFANTRY), "")
	assert_eq(CampRaidModel.beat_action("breaks", FigureModel.RAIDER), "cheer")
	assert_eq(CampRaidModel.beat_action("holds", FigureModel.RAIDER), "")
	assert_eq(CampRaidModel.beat_action("unknown", FigureModel.RAIDER), "")

func test_a_defender_strikes_when_a_raider_falls_and_a_raider_when_a_defender_falls() -> void:
	assert_eq(CampRaidModel.strike_role("enemy_falls"), FigureModel.INFANTRY)
	assert_eq(CampRaidModel.strike_role("home_falls"), FigureModel.RAIDER)
	assert_eq(CampRaidModel.strike_role("enemy_walks"), "")

func test_the_wall_held_defenders_cheer_and_raiders_retreat() -> void:
	assert_eq(CampRaidModel.outcome_action(true, FigureModel.INFANTRY), "cheer")
	assert_eq(CampRaidModel.outcome_action(true, FigureModel.RAIDER), "run")

func test_the_wall_lost_defenders_fall_back_and_raiders_cheer() -> void:
	assert_eq(CampRaidModel.outcome_action(false, FigureModel.INFANTRY), "run")
	assert_eq(CampRaidModel.outcome_action(false, FigureModel.RAIDER), "cheer")

func test_the_yard_is_the_box_round_the_raid_with_a_margin() -> void:
	var area := CampRaidModel.raid_area([Vector2(-50.0, -20.0), Vector2(-14.0, -12.0), Vector2(-22.0, -18.0)])
	var m := CampRaidModel.AREA_MARGIN_M
	assert_true(CampRaidModel.in_raid_area(Vector2(-50.0 + m / 2.0, -20.0), area))
	assert_true(CampRaidModel.in_raid_area(Vector2(-14.0, -12.0), area))
	assert_false(CampRaidModel.in_raid_area(Vector2(-14.0 + m + 1.0, -12.0), area))
	assert_false(CampRaidModel.in_raid_area(Vector2(-30.0, -20.0 - m - 1.0), area))

func test_an_empty_raid_clears_no_yard() -> void:
	var area := CampRaidModel.raid_area([])
	assert_false(CampRaidModel.in_raid_area(Vector2.ZERO, area))

func test_the_lost_are_spread_through_the_falls_at_the_server_share() -> void:
	var lost := 0
	for k in 10:
		if CampRaidModel.lost_fallen(k, 0.2):
			lost += 1
	assert_eq(lost, 2)
	assert_false(CampRaidModel.lost_fallen(0, 0.2))
	assert_true(CampRaidModel.lost_fallen(4, 0.2))
	assert_false(CampRaidModel.lost_fallen(3, 0.0))

func test_a_wounded_defender_walks_toward_the_barracks_up_to_its_limit() -> void:
	var at := Vector3(0.0, 0.0, 0.0)
	var far := CampRaidModel.wounded_target(at, Vector3(0.0, 0.0, 40.0))
	assert_almost_eq(far.z, CampRaidModel.WOUNDED_WALK_M, 0.001)
	var near := CampRaidModel.wounded_target(at, Vector3(0.0, 0.0, 4.0))
	assert_almost_eq(near.z, 4.0, 0.001)
	assert_eq(CampRaidModel.wounded_target(at, at), at)

func test_a_ring_reuses_its_points_for_more_figures() -> void:
	assert_eq(CampRaidModel.ring_index(0, 12), 0)
	assert_eq(CampRaidModel.ring_index(12, 12), 0)
	assert_eq(CampRaidModel.ring_index(13, 12), 1)
	assert_eq(CampRaidModel.ring_index(3, 0), 0)

func test_a_strike_finds_a_standing_figure() -> void:
	assert_eq(CampRaidModel.standing_index([false, true, false], 0), 0)
	assert_eq(CampRaidModel.standing_index([true, false, true], 2), 1)
	assert_eq(CampRaidModel.standing_index([true, true], 0), -1)
	assert_eq(CampRaidModel.standing_index([], 0), -1)
