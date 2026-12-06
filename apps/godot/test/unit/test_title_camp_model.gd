extends GutTest

func test_levels_stand_every_building_with_the_hq_highest() -> void:
	var levels := TitleCampModel.levels()
	for id: String in CampLayout.buildings():
		assert_true(levels.has(id), id)
		assert_gt(int(levels[id]), 0, id)
	assert_eq(int(levels["hq"]), TitleCampModel.HQ_LEVEL)

func test_drift_starts_and_ends_at_the_same_place() -> void:
	assert_eq(TitleCampModel.drift(0.0), TitleCampModel.FROM)
	assert_almost_eq(TitleCampModel.drift(TitleCampModel.LOOP_S).x, TitleCampModel.FROM.x, 0.0001)
	assert_almost_eq(TitleCampModel.drift(TitleCampModel.LOOP_S).y, TitleCampModel.FROM.y, 0.0001)

func test_drift_reaches_the_far_corner_halfway() -> void:
	var half := TitleCampModel.drift(TitleCampModel.LOOP_S * 0.5)
	assert_almost_eq(half.x, TitleCampModel.TO.x, 0.0001)
	assert_almost_eq(half.y, TitleCampModel.TO.y, 0.0001)

func test_drift_stays_between_the_two_ends_and_loops() -> void:
	for i in 40:
		var d := TitleCampModel.drift(i * 7.3)
		assert_between(d.x, TitleCampModel.FROM.x - 0.0001, TitleCampModel.TO.x + 0.0001)
		assert_between(d.y, TitleCampModel.FROM.y - 0.0001, TitleCampModel.TO.y + 0.0001)
	assert_almost_eq(TitleCampModel.drift(12.5).x, TitleCampModel.drift(12.5 + TitleCampModel.LOOP_S).x, 0.0001)

func test_offset_stays_inside_the_scroll_range() -> void:
	var fit := CampLayout.fit(Vector2(1080, 1920), 0.0, 0.0, TitleCampModel.ZOOM_BY)
	var low: Vector2 = fit["low"]
	var high: Vector2 = fit["high"]
	for i in 30:
		var at := TitleCampModel.offset(fit, i * 3.1)
		assert_between(at.x, minf(low.x, high.x) - 0.01, maxf(low.x, high.x) + 0.01)
		assert_between(at.y, minf(low.y, high.y) - 0.01, maxf(low.y, high.y) + 0.01)

func test_clock_never_goes_back_and_ignores_negative_time() -> void:
	assert_eq(TitleCampModel.clock_ms(-5.0), TitleCampModel.CLOCK_ORIGIN_MS)
	assert_gt(TitleCampModel.clock_ms(2.0), TitleCampModel.clock_ms(1.0))
