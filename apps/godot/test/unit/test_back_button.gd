extends GutTest
## The phone's back button: the game does not close by itself, and what is open closes one thing a press (main.gd _go_back).

func test_the_engine_does_not_quit_on_back() -> void:
	assert_false(bool(ProjectSettings.get_setting("application/config/quit_on_go_back", true)))

func test_a_talk_knows_when_it_waits_for_a_choice() -> void:
	var card := TalkCard.new()
	add_child_autofree(card)
	assert_false(card.asks())
	card.open([{"who": GuideOverlay.WHO, "text": "a"}, {"who": GuideOverlay.WHO, "text": "b", "choices": [{"id": "x", "text": "x"}]}])
	assert_false(card.asks())
	card.advance()
	card.advance()
	assert_true(card.asks())

func test_back_in_a_fight_goes_to_its_end_and_then_home() -> void:
	var scene := BattleScene.new()
	scene.theme = HudTheme.build()
	add_child_autofree(scene)
	watch_signals(scene)
	scene.open({"id": "b", "result": "victory", "sent": {"infantry": 30}, "defenders": {"infantry": 10}, "defendersKilled": {"infantry": 10}, "rounds": 3})
	scene.step_back()
	for i in 60:
		scene._process(0.1)
	assert_true(scene.is_over())
	scene.step_back()
	assert_signal_emitted(scene, "closed")
	assert_false(scene.is_open())

func test_the_question_is_in_every_language() -> void:
	for lang: String in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for key: String in ["ask", "stay", "quit"]:
			assert_ne(Loc.t("leave." + key), "leave." + key, lang)
	TranslationServer.set_locale("en")
