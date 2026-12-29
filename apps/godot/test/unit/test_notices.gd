extends GutTest
## What the phone tells while the game is closed, and when it is allowed to.

const HOUR := 3_600_000
const MIN := 60_000
const NOW := 1_000_000_000
const NOON := 12 * 60

class FakePlugin:
	extends RefCounted
	var allowed := false
	var asked := 0
	var cancelled := 0
	var planned: Array = []
	func isAllowed() -> bool:
		return allowed
	func askPermission() -> void:
		asked += 1
	func cancelAll() -> void:
		cancelled += 1
	func plan(channel: String, list: String) -> void:
		planned.append([channel, JSON.parse_string(list)])

var _file := "user://test_notices.cfg"

func before_each() -> void:
	DirAccess.remove_absolute(_file)

func after_each() -> void:
	TranslationServer.set_locale("en")
	DirAccess.remove_absolute(_file)

func _kinds(list: Array) -> Array:
	return list.map(func(n: Dictionary) -> String: return n["kind"])

func _plan(state: Dictionary, minute := NOON, sweep_at := 0, amounts := {"food": 1e9, "materiel": 1e9, "funds": 1e9}, rates := {}) -> Array:
	return NoticeModel.plan(state, NOW, sweep_at, amounts, rates, minute)

func test_everything_that_runs_is_told_when_it_is_over_soonest_first() -> void:
	var state := {
		"queue": {"building": "farm", "toLevel": 4, "startedAt": 0, "endsAt": NOW + 3 * HOUR}, "queue2": {"building": "hq", "toLevel": 5, "startedAt": 0, "endsAt": NOW + HOUR},
		"training": {"troop": "infantry", "count": 40, "startedAt": 0, "endsAt": NOW + 4 * MIN}, "healing": {"endsAt": NOW + 2 * HOUR}, "study": {"endsAt": NOW + 4 * HOUR},
		"marches": [{"returnAt": NOW + 5 * MIN}, {"returnAt": NOW + 6 * MIN, "aid": {}}]}
	var out := _plan(state)
	assert_eq(_kinds(out), ["training", "march", "upgrade", "healing", "upgrade", "study"])
	assert_eq(out[2]["vars"], {"building": "hq", "level": 5})
	assert_eq(out[2]["in_ms"], HOUR)

func test_what_is_over_in_a_moment_or_already_is_not_told() -> void:
	assert_eq(_plan({"queue": {"building": "farm", "toLevel": 2, "endsAt": NOW + 30_000}, "training": {"count": 3, "endsAt": NOW - 5}}), [])
	assert_eq(_plan({}), [])

func test_nobody_is_woken_at_night() -> void:
	# It is 22:00: one upgrade is done at 02:00, the other at 05:00, training at 22:30.
	var state := {"queue": {"building": "farm", "toLevel": 4, "endsAt": NOW + 4 * HOUR}, "queue2": {"building": "hq", "toLevel": 5, "endsAt": NOW + 7 * HOUR}, "training": {"count": 5, "endsAt": NOW + 30 * MIN}}
	var out := _plan(state, 22 * 60)
	assert_eq(_kinds(out), ["training", "upgrade"], "one word in the morning, not two")
	assert_eq(out[1]["in_ms"], 10 * HOUR, "at eight")

func test_the_army_is_told_in_time_or_not_at_all() -> void:
	assert_eq(_kinds(_plan({}, NOON, NOW + 2 * HOUR)), ["sweep"])
	assert_eq(_plan({}, 22 * 60, NOW + 4 * HOUR), [], "in the middle of the night")
	assert_eq(_plan({}, NOON, NOW - 5), [], "already seen")

func test_full_stores_are_news_only_when_they_take_long() -> void:
	var cap := float(Balance.storage_cap(3)["food"])
	var rates := {"food": 100.0, "materiel": 100.0, "funds": 100.0}
	var near := {"food": cap - 100.0, "materiel": cap - 50.0, "funds": cap}
	assert_eq(_plan({"levels": {"hq": 3}}, NOON, 0, near, rates), [])
	var far := {"food": cap - 400.0, "materiel": cap - 50.0, "funds": cap}
	var out := _plan({"levels": {"hq": 3}}, NOON, 0, far, rates)
	assert_eq(_kinds(out), ["full"])
	assert_eq(out[0]["in_ms"], 4 * HOUR, "when the last one is")
	assert_eq(NoticeModel.full_in_ms({"levels": {"hq": 3}}, {"food": 0.0}, {}), -1, "nothing makes it")

func test_the_words_are_the_players_language() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		for kind in ["upgrade", "training", "healing", "study", "march", "sweep", "full"]:
			var w := NoticeModel.worded({"kind": kind, "in_ms": 5, "vars": {"building": "farm", "level": 4} if kind == "upgrade" else {"count": 12}}, "algeria")
			for part in ["title", "body"]:
				assert_gt(String(w[part]).length(), 5, "%s %s" % [lang, kind])
				assert_false(String(w[part]).contains("{{") or String(w[part]).begins_with("notice."), "%s %s" % [lang, w[part]])

func test_the_list_goes_out_when_the_player_leaves_and_comes_back_with_them() -> void:
	var plugin := FakePlugin.new()
	var n := Notices.new(plugin, _file)
	assert_true(n.available() and n.is_on())
	n.leave([{"kind": "march", "in_ms": 90_000, "vars": {}}], "algeria")
	assert_eq(plugin.planned[0][0], Loc.t("notice.channel"))
	assert_eq(int(plugin.planned[0][1][0]["inMs"]), 90_000)
	n.back()
	assert_eq(plugin.cancelled, 1)
	n.set_on(false)
	assert_false(Notices.new(plugin, _file).is_on(), "kept on the device")
	n.leave([{"kind": "march", "in_ms": 90_000, "vars": {}}], "algeria")
	assert_eq(plugin.planned.size(), 1, "off is off")

func test_android_is_asked_once_when_there_is_something_to_wait_for() -> void:
	var plugin := FakePlugin.new()
	var n := Notices.new(plugin, _file)
	n.ask_when_useful([{"endsAt": NOW + MIN}], NOW)
	assert_eq(plugin.asked, 0, "a minute is not worth a question")
	n.ask_when_useful([{"endsAt": NOW + 10 * MIN}], NOW)
	n.ask_when_useful([{"endsAt": NOW + 10 * MIN}], NOW)
	Notices.new(plugin, _file).ask_when_useful([{"endsAt": NOW + 10 * MIN}], NOW)
	assert_eq(plugin.asked, 1)
	n.set_on(true)
	assert_eq(plugin.asked, 2, "the switch asks again")

func test_without_the_plugin_nothing_happens() -> void:
	var n := Notices.new(null, _file)
	assert_false(n.available())
	n.leave([], "")
	n.back()
	n.set_on(true)
	n.ask_when_useful([{"endsAt": NOW + HOUR}], NOW)
	pass_test("no plugin, no trouble")
