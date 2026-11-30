extends GutTest
## The scripted Ash Legion raid: the outcome threshold and the beats the scene plays, in time order.

func test_the_wall_holds_with_enough_infantry_only() -> void:
	assert_false(GuideRaidModel.victory(GuideRaidModel.NEEDED - 1))
	assert_true(GuideRaidModel.victory(GuideRaidModel.NEEDED))
	assert_true(GuideRaidModel.victory(20))
	assert_false(GuideRaidModel.victory(0))

func test_beats_are_in_time_order_and_each_enemy_walks_then_falls() -> void:
	var beats := GuideRaidModel.beats()
	var last := -1.0
	for beat: Dictionary in beats:
		assert_true(float(beat["at"]) >= last, "time goes forward")
		last = float(beat["at"])
	for i in GuideRaidModel.ENEMIES:
		var walk := _find(beats, "enemy_walks", i)
		var fall := _find(beats, "enemy_falls", i)
		assert_true(walk >= 0 and fall >= 0, "enemy %d walks and falls" % i)
		assert_true(walk < fall, "enemy %d falls after it walks" % i)

func test_the_wall_holds_last() -> void:
	var beats := GuideRaidModel.beats()
	assert_eq(String(beats[-1]["kind"]), "holds")
	assert_eq(int(beats[-1]["index"]), -1)

func _find(beats: Array[Dictionary], kind: String, index: int) -> int:
	for i in beats.size():
		if String(beats[i]["kind"]) == kind and int(beats[i]["index"]) == index:
			return i
	return -1
