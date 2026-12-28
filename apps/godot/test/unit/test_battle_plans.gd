extends GutTest
## The battle plans: how a target stands, what each plan does, and that the choice reaches the server.

class FakeApi:
	extends RefCounted
	var token := "t"
	var posted: Array = []
	func get_json(_path: String) -> Dictionary:
		return {"ok": false, "status": 400, "data": null}
	func post_json(path: String, body: Variant = {}) -> Dictionary:
		posted.append([path, body])
		return {"ok": true, "status": 200, "data": {"ok": true, "now": 5}}

func _fixtures() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/tactics-fixtures.json"))

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_targets_stand_as_the_rules_say() -> void:
	var f := _fixtures()
	assert_gt((f["postures"] as Array).size(), 20)
	for p: Dictionary in f["postures"]:
		assert_eq(TacticModel.posture(p["id"], p["kind"]), p["posture"], "%s %s" % [p["id"], p["kind"]])
	for m: Dictionary in f["matches"]:
		assert_eq(TacticModel.match_of(m["tactic"], m["posture"]), m["match"])

func test_the_best_plan_is_the_strong_one() -> void:
	for stands: String in ["moving", "camped", "dug_in"]:
		assert_eq(TacticModel.match_of(TacticModel.best(stands), stands), "strong")

func test_hero_skills_add_up_as_the_rules_say() -> void:
	for c: Dictionary in _fixtures()["stats"]:
		for stat: String in c["stats"]:
			assert_almost_eq(HeroesModel.loadout_stat({"heroes": {"owned": c["owned"]}}, c["loadout"], stat), float(c["stats"][stat]), 0.0001, stat)

func test_a_plan_skill_counts_only_with_its_plan() -> void:
	var state := {"heroes": {"owned": {"line_breaker": {"level": 1, "shards": 0}}}}
	var loadout := {"lead": "line_breaker", "deputies": []}
	assert_eq(MarchModel.hero_bonus(state, loadout, "ambush")["attack"], 0)
	assert_eq(MarchModel.hero_bonus(state, loadout, "assault")["attack"], 65)
	assert_eq(MarchModel.hero_bonus(state, loadout, "assault")["defense"], 8)

func test_the_effect_in_words() -> void:
	assert_eq(TacticModel.effect_text("even"), "")
	assert_string_contains(TacticModel.effect_text("strong"), "30")
	assert_string_contains(TacticModel.effect_text("weak"), "15")
	assert_gt(TacticModel.wait_ms("night"), 0)
	assert_eq(TacticModel.wait_ms("ambush"), 0)

func test_the_march_carries_the_plan() -> void:
	var api := FakeApi.new()
	var s := Session.new(api, Clock.new())
	await s.march("npc:1", {"infantry": 5}, null, "night")
	assert_eq(api.posted[0][1]["tactic"], "night")
	await s.march("npc:1", {"infantry": 5}, null)
	assert_false(api.posted[1][1].has("tactic"))

func test_choosing_a_plan_on_the_card() -> void:
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var card: TacticCard = add_child_autofree(TacticCard.new("dug_in", "assault"))
		assert_eq(card.tactic(), "assault")
		watch_signals(card)
		var taps := card.find_children("*", "Button", true, false)
		assert_eq(taps.size(), 3)
		(taps[1] as Button).pressed.emit()
		assert_signal_emitted_with_parameters(card, "chosen", ["ambush"])
		assert_eq(card.tactic(), "ambush")

func test_a_report_says_how_it_was_fought() -> void:
	assert_eq(ReportsModel.plan_of({"tactic": "ambush", "posture": "moving"}), {"tactic": "ambush", "posture": "moving", "match": "strong"})
	assert_eq(ReportsModel.plan_of({}), {})
	assert_eq(ReportsModel.plan_of({"tactic": "tickle", "posture": "moving"}), {})
