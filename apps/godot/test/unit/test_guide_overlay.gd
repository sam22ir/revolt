extends GutTest
## The opening's card: Kaddour asks for one thing at a time, steps aside for a building's card, and ends after the fight has been watched.

const ALL := ["crates", "sacks", "strongbox"]

func after_each() -> void:
	TranslationServer.set_locale("en")

func _overlay(stage: String, levels := {}, state := {}) -> GuideOverlay:
	var session := Session.new(autofree(Api.new()), Clock.new())
	session.guide = {"stage": stage, "loot": ALL.duplicate() if stage != "loot" else []}
	session.levels = levels
	session.state = state
	var o: GuideOverlay = add_child_autofree(GuideOverlay.new())
	o.setup(session)
	return o

func test_the_supplies_step_asks_for_one_building_at_a_time() -> void:
	assert_eq(_overlay("supplies")._title.text, Loc.t("guide.step.farm.title"))
	assert_eq(_overlay("supplies", {"farm": 1})._title.text, Loc.t("guide.step.armory.title"))

func test_every_card_has_its_words_in_each_language() -> void:
	for lang in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for id in ["loot", "hq", "farm", "armory", "barracks", "train", "wall", "raid"]:
			for part in ["title", "reason"]:
				var key := "guide.step.%s.%s" % [id, part]
				assert_ne(Loc.t(key), key, "%s in %s" % [key, lang])

func test_while_the_builders_work_the_card_says_so() -> void:
	var o := _overlay("hq", {"hq": 0}, {"queue": {"building": "hq", "toLevel": 1, "startedAt": 0, "endsAt": 5000}})
	assert_eq(o._reason.text, Loc.t("guide.building"))

func test_it_steps_aside_for_a_buildings_card() -> void:
	var o := _overlay("hq", {"hq": 0})
	assert_true(o._card.visible)
	o.set_sheet_open(true)
	assert_false(o._card.visible)
	o.set_sheet_open(false)
	assert_true(o._card.visible)

func test_after_the_fight_the_outcome_waits_for_the_player_then_the_opening_ends() -> void:
	var o := _overlay("raid")
	watch_signals(o)
	o._raiding = true
	o.battle = {"held": true, "battle": {"rounds": []}}
	o._session.guide = {"stage": "done", "loot": ALL.duplicate()}
	o._refresh()
	assert_false(o._card.visible, "the fight has the screen")
	o.raid_shown()
	assert_true(o._card.visible)
	assert_eq(o._title.text, Loc.t("guide.raid.won"))
	assert_signal_not_emitted(o, "finished")
	o._on_action()
	assert_signal_emitted(o, "finished")
	assert_false(o.visible)

## Refuses the first request, as a server older than the app does while the recruits still train.
class Reluctant extends Session:
	var asked := 0
	func send_intent(_intent: Dictionary) -> Dictionary:
		asked += 1
		if asked == 1:
			return {"ok": false, "reason": "requirement_unmet"}
		guide = {"stage": "wall", "loot": ALL.duplicate()}
		return {"ok": true}

func test_a_refused_step_is_asked_for_again() -> void:
	var session := Reluctant.new(autofree(Api.new()), Clock.new())
	session.guide = {"stage": "train", "loot": ALL.duplicate()}
	session.levels = {"barracks": 1}
	session.state = {"training": {"troop": "infantry", "count": 10}}
	var o: GuideOverlay = add_child_autofree(GuideOverlay.new())
	o.setup(session)
	await wait_seconds(0.3)
	assert_eq(session.asked, 1, "not hammered")
	await wait_seconds(GuideOverlay.ASK_AGAIN_S + 0.3)
	assert_eq(session.asked, 2)
	assert_eq(o._title.text, Loc.t("guide.step.wall.title"))
