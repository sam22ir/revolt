extends GutTest
## The first raid's picture: built from the server's battle, so the raiders, the falls and the outcome are the server's.

## A raid reply as the server sends it: `rounds` is one {attackerKilled} per round, `survivors` the raiders still standing.
func _raid(held: bool, kills_per_round: Array, survivors: int, home_losses: Array = []) -> Dictionary:
	var rounds: Array = []
	for i in kills_per_round.size():
		var lost: int = home_losses[i] if i < home_losses.size() else 0
		rounds.append({"attackerKilled": {"infantry": kills_per_round[i]}, "defenderKilled": {"infantry": lost}})
	return {
		"held": held,
		"battle": {
			"victory": not held,
			"rounds": rounds,
			"attackerWounded": {"infantry": 0},
			"attackerLost": {"infantry": 0},
			"attackerSurvivors": {"infantry": survivors},
			"defenderKilled": {"infantry": 0},
			"loot": {"food": 0, "materiel": 0, "funds": 0},
		},
	}

func test_the_raiders_are_the_ones_killed_plus_the_ones_standing() -> void:
	var raid := _raid(true, [1, 2], 3)
	assert_eq(GuideRaidModel.fallen(raid), 3)
	assert_eq(GuideRaidModel.raiders(raid), 6, "the server's six raiders")
	assert_eq(GuideRaidModel.raiders({}), 0, "no battle, no raiders")

func test_held_is_the_server_decision() -> void:
	assert_true(GuideRaidModel.held(_raid(true, [1], 5)))
	assert_false(GuideRaidModel.held(_raid(false, [3, 3], 0)))
	assert_false(GuideRaidModel.held({}), "a missing answer is not a hold")

func test_each_raider_walks_in_then_each_killed_raider_falls_in_order() -> void:
	var raid := _raid(true, [1, 2], 3)
	var beats := GuideRaidModel.beats(raid, 10)
	var walks := 0
	var falls: Array[int] = []
	for beat: Dictionary in beats:
		if beat["kind"] == "enemy_walks":
			walks += 1
		elif beat["kind"] == "enemy_falls":
			falls.append(int(beat["index"]))
	assert_eq(walks, 6, "every raider walks in")
	assert_eq(falls, [0, 1, 2], "the killed raiders fall in the server's order")

func test_the_falls_come_after_every_raider_is_in_place() -> void:
	var raid := _raid(true, [2], 4)
	var last_walk := -1.0
	var first_fall := 1e9
	for beat: Dictionary in GuideRaidModel.beats(raid, 10):
		if beat["kind"] == "enemy_walks":
			last_walk = maxf(last_walk, float(beat["at"]))
		elif beat["kind"] == "enemy_falls":
			first_fall = minf(first_fall, float(beat["at"]))
	assert_true(first_fall >= last_walk + GuideRaidModel.WALK_S - 0.001, "the fight starts once the last raider stands")

func test_beats_are_in_time_order() -> void:
	var beats := GuideRaidModel.beats(_raid(true, [1, 1, 1], 3), 10)
	var last := -1.0
	for beat: Dictionary in beats:
		assert_true(float(beat["at"]) >= last, "time goes forward")
		last = float(beat["at"])

func test_a_held_wall_ends_on_holds_and_a_broken_one_on_breaks() -> void:
	var held := GuideRaidModel.beats(_raid(true, [2], 4), 10)
	assert_eq(String(held[-1]["kind"]), "holds")
	assert_eq(int(held[-1]["index"]), -1)
	var broken := GuideRaidModel.beats(_raid(false, [3, 3], 0), 10)
	assert_eq(String(broken[-1]["kind"]), "breaks")

func test_the_card_says_what_the_server_decided() -> void:
	assert_eq(GuideRaidModel.outcome_key(_raid(true, [1], 5)), "guide.raid.won")
	assert_eq(GuideRaidModel.outcome_reason_key(_raid(true, [1], 5)), "guide.raid.wonLine")
	assert_eq(GuideRaidModel.outcome_key(_raid(false, [3], 0)), "guide.raid.lost", "no 'safe now' when the wall did not hold")
	assert_eq(GuideRaidModel.outcome_reason_key(_raid(false, [3], 0)), "guide.raid.lostLine")

func test_the_picture_lasts_as_long_as_its_last_beat() -> void:
	var raid := _raid(true, [1], 5)
	var beats := GuideRaidModel.beats(raid, 10)
	assert_almost_eq(GuideRaidModel.duration(raid, 10), float(beats[-1]["at"]) + GuideRaidModel.HOLD_S, 0.001)
	assert_eq(GuideRaidModel.duration({}, 10), 0.0)

func test_the_home_soldiers_drawn_are_capped() -> void:
	assert_eq(GuideRaidModel.home_drawn(0), 0)
	assert_eq(GuideRaidModel.home_drawn(4), 4)
	assert_eq(GuideRaidModel.home_drawn(25), GuideRaidModel.MAX_HOME)

func test_the_home_soldiers_the_battle_kills_fall_in_the_picture() -> void:
	# Ten infantry at home, nine killed in all: the picture drops the same share of the six it draws.
	var raid := _raid(false, [3, 3], 0, [4, 5])
	assert_eq(GuideRaidModel.home_fallen(raid, 10), GuideRaidModel.MAX_HOME - 1, "all but one of the drawn fall")
	var falls := 0
	for beat: Dictionary in GuideRaidModel.beats(raid, 10):
		if beat["kind"] == "home_falls":
			falls += 1
	assert_eq(falls, GuideRaidModel.home_fallen(raid, 10), "one fall in the picture per drawn soldier the battle took")

func test_no_home_soldier_falls_when_the_battle_costs_none() -> void:
	var raid := _raid(true, [2], 4, [0])
	assert_eq(GuideRaidModel.home_fallen(raid, 10), 0)
	for beat: Dictionary in GuideRaidModel.beats(raid, 10):
		assert_false(beat["kind"] == "home_falls")

func test_the_raid_with_no_home_soldiers_has_no_home_falls() -> void:
	assert_eq(GuideRaidModel.home_fallen(_raid(false, [6], 0, [0]), 0), 0)

func test_the_raid_reads_as_a_battle_report_the_scene_can_play() -> void:
	var raid := _raid(true, [2, 4], 0)
	raid["battle"]["rounds"][0]["defenderKilled"] = {"infantry": 3}
	var report := GuideRaidModel.report(raid, 10, 2)
	assert_true(BattleModel.can_show(report))
	var plan := BattleModel.plan(report)
	assert_true(plan["win"])
	assert_eq(plan["defeated"], 6)
	assert_eq([plan["lost"], plan["wounded"]], [1, 2], "one of the three did not come back")
	assert_false(BattleModel.plan(GuideRaidModel.report(_raid(false, [1], 5), 10, 8))["win"])
