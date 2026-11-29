extends GutTest
## The era switch experience: live polling around the jump, the final-push countdown and sky, the shield banner, and the
## transformation's timing and piece-by-piece build-up.

const DAY := 86_400_000
const HOUR := 3_600_000
const OPEN := 1_000_000
const JUMP := OPEN + 14 * DAY

func _timeline(era := "liberation") -> Dictionary:
	return {"era": era, "openedAt": OPEN, "noticeAt": OPEN + 11 * DAY, "transitionAt": JUMP, "noticeActive": era == "liberation",
		"finalPushActive": false, "shieldUntil": JUMP + 2 * HOUR, "shieldActive": false}

func after_each() -> void:
	TranslationServer.set_locale("en")
	Loc.era_id = ""

func test_polling_is_slow_until_the_jump_and_quick_around_it() -> void:
	var t := _timeline()
	assert_eq(EraModel.poll_interval_ms(t, JUMP - DAY), EraModel.POLL_IDLE_MS)
	assert_eq(EraModel.poll_interval_ms(t, JUMP - 30_000), EraModel.POLL_NEAR_MS)
	assert_eq(EraModel.poll_interval_ms(t, JUMP + 10_000), EraModel.POLL_NEAR_MS)
	assert_eq(EraModel.poll_interval_ms(t, JUMP + 31_000), EraModel.POLL_IDLE_MS)
	assert_eq(EraModel.poll_interval_ms({}, JUMP), EraModel.POLL_IDLE_MS)

func test_the_session_asks_again_when_the_poll_is_due() -> void:
	var api := FakeApi.new()
	var s := Session.new(api, Clock.new())
	var now := [0]
	s.ticks = func() -> int: return now[0]
	s.clock.sync(JUMP - DAY, 0)
	s.apply({"now": JUMP - DAY, "era": _timeline()})
	s.tick()
	assert_eq(api.gets, 0, "the first tick only starts the timer")
	now[0] = EraModel.POLL_IDLE_MS - 1
	s.tick()
	assert_eq(api.gets, 0)
	now[0] = EraModel.POLL_IDLE_MS
	s.tick()
	assert_eq(api.gets, 1)

class FakeApi extends RefCounted:
	var gets := 0
	func get_json(_path: String) -> Dictionary:
		gets += 1
		return {"ok": true, "status": 200, "data": {}}

func test_the_final_push_runs_over_the_last_day() -> void:
	var t := _timeline()
	assert_false(EraModel.final_push_active(t, JUMP - DAY - 1))
	assert_true(EraModel.final_push_active(t, JUMP - DAY))
	assert_true(EraModel.final_push_active(t, JUMP - 1))
	assert_false(EraModel.final_push_active(t, JUMP))

func test_the_banner_counts_down_second_by_second_in_the_final_push() -> void:
	assert_eq(EraNoticeModel.banner_text(_timeline(), JUMP - 3 * HOUR - 5_000), "Final push: %s until the new era" % Fmt.duration(3 * HOUR + 5_000))
	assert_eq(EraNoticeModel.banner_text(_timeline(), JUMP - DAY - 1000), "Liberation in 1 d")

func test_after_the_jump_the_banner_shows_the_shield_then_the_new_era() -> void:
	var t := _timeline("modern")
	assert_eq(EraModel.shield_ms_left(t, JUMP + HOUR), HOUR)
	assert_eq(EraModel.shield_ms_left(t, JUMP + 3 * HOUR), 0)
	assert_eq(EraModel.shield_ms_left(t, JUMP - 1), 0)
	assert_eq(EraNoticeModel.banner_text(t, JUMP + HOUR), "Shielded for %s" % Fmt.duration(HOUR))
	assert_eq(EraNoticeModel.banner_text(t, JUMP + 3 * HOUR), "A new era has begun")
	assert_eq(EraNoticeModel.banner_text(t, JUMP + 2 * DAY), "")

func test_the_banner_text_in_arabic() -> void:
	TranslationServer.set_locale("ar")
	assert_string_contains(EraNoticeModel.banner_text(_timeline(), JUMP - HOUR), "الهجوم الأخير")
	assert_eq(EraNoticeModel.banner_text(_timeline("modern"), JUMP + 3 * HOUR), "بدأ عصر جديد")

func test_the_sky_darkens_through_the_last_day_only() -> void:
	var t := _timeline()
	assert_eq(EraSkyModel.darkness(t, JUMP - DAY - 1), 0.0)
	assert_almost_eq(EraSkyModel.darkness(t, JUMP - DAY), 0.0, 0.0001)
	var mid := EraSkyModel.darkness(t, JUMP - DAY / 2)
	var late := EraSkyModel.darkness(t, JUMP - HOUR)
	assert_gt(mid, 0.0)
	assert_gt(late, mid)
	assert_lt(late, EraSkyModel.MAX_DARKNESS + 0.0001)
	assert_eq(EraSkyModel.darkness(t, JUMP), 0.0)
	assert_eq(EraSkyModel.darkness({}, JUMP), 0.0)

func test_the_sky_veil_follows_the_darkness() -> void:
	var sky := EraSky.new()
	add_child_autofree(sky)
	sky.show_for(_timeline(), JUMP - HOUR)
	assert_gt(sky.darkness_shown(), 0.0)
	sky.show_for(_timeline(), JUMP - 2 * DAY)
	assert_eq(sky.darkness_shown(), 0.0)

func test_the_transformation_plays_only_from_a_shown_first_era_screen() -> void:
	assert_true(EraTransformModel.plays_out("liberation", "modern", true))
	assert_true(EraTransformModel.plays_out("", "modern", true))
	assert_false(EraTransformModel.plays_out("liberation", "modern", false), "a loading screen has nothing to fade")
	assert_false(EraTransformModel.plays_out("modern", "modern", true))
	assert_true(EraTransformModel.plays_in("1", "modern"))
	assert_false(EraTransformModel.plays_in("", "modern"))
	assert_false(EraTransformModel.plays_in("1", "liberation"))

func test_the_town_rises_piece_by_piece() -> void:
	assert_eq(EraTransformModel.piece_alpha(1.0, 3, 4), 1.0)
	assert_eq(EraTransformModel.piece_alpha(0.0, 0, 4), 0.0)
	assert_eq(EraTransformModel.piece_alpha(0.25, 0, 4), 1.0)
	assert_eq(EraTransformModel.piece_alpha(0.25, 1, 4), 0.0)
	assert_almost_eq(EraTransformModel.piece_alpha(0.375, 1, 4), 0.5, 0.0001)
	assert_eq(EraTransformModel.piece_alpha(0.5, 0, 0), 1.0)

func test_push_tokens_are_checked_before_sending() -> void:
	assert_true(PushRegistration.usable("abc"))
	assert_false(PushRegistration.usable(""))
	assert_false(PushRegistration.usable(null))
	assert_false(PushRegistration.usable("x".repeat(5000)))
