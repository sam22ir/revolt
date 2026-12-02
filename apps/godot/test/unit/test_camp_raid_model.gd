extends GutTest
## The live raid's figures (docs/camp-3d-plan.md, phase 3c): each beat of GuideRaidModel's picture maps to one figure's action, the
## strikes come from the right side, the outcome sends the defenders and the raiders the right way, and the camp's people step
## aside only near the wall.

func test_a_raider_falls_from_its_idle_pose_and_a_defender_lies_down() -> void:
	assert_eq(CampRaidModel.fall_pose(FigureModel.RAIDER), "idle")
	assert_eq(CampRaidModel.fall_pose(FigureModel.INFANTRY), "fall")

func test_a_raider_runs_in_and_a_fall_holds() -> void:
	assert_eq(CampRaidModel.beat_action("enemy_walks", FigureModel.RAIDER), "run")
	assert_eq(CampRaidModel.beat_action("enemy_falls", FigureModel.RAIDER), "fall")
	assert_eq(CampRaidModel.beat_action("home_falls", FigureModel.INFANTRY), "fall")
	assert_false(FigureModel.LOOPING.has("fall"))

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

func test_people_clear_only_near_the_wall() -> void:
	var wall := Vector2(-22.0, -20.0)
	assert_true(CampRaidModel.near_wall(Vector2(-22.0, -20.0), wall))
	assert_true(CampRaidModel.near_wall(Vector2(-22.0 + CampRaidModel.CLEAR_RADIUS, -20.0), wall))
	assert_false(CampRaidModel.near_wall(Vector2(-22.0, -20.0 + CampRaidModel.CLEAR_RADIUS + 0.5), wall))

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
