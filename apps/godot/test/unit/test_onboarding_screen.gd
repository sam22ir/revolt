extends GutTest
## The launch screen: the wait, the choice (Play, Google when this build can, the language) and the trouble, one at a time.

func _screen(google_ok := true) -> OnboardingScreen:
	var s: OnboardingScreen = add_child_autofree(OnboardingScreen.new())
	s.open(google_ok)
	return s

func _waiting() -> OnboardingScreen:
	var s: OnboardingScreen = add_child_autofree(OnboardingScreen.new())
	s.open_loading()
	return s

func test_play_and_google_are_shown_and_forward() -> void:
	var s := _screen()
	assert_true(s.visible)
	assert_eq(s.google_button().text, Loc.t("launch.google"))
	assert_eq(s.guest_button().text, Loc.t("launch.play"))
	assert_gt(s.guest_button().custom_minimum_size.y, s.google_button().custom_minimum_size.y, "Play is the big one")
	watch_signals(s)
	s.google_button().pressed.emit()
	s.guest_button().pressed.emit()
	assert_signal_emitted(s, "google_pressed")
	assert_signal_emitted(s, "guest_pressed")

func test_without_google_only_play_is_left() -> void:
	var s := _screen(false)
	assert_false(s.google_button().is_visible_in_tree())
	assert_true(s.guest_button().is_visible_in_tree())
	assert_false(s.guest_button().disabled)
	assert_eq(s.message_text(), "")

func test_busy_waits_and_an_error_gives_the_buttons_back_in_plain_words() -> void:
	var s := _screen()
	s.set_busy()
	assert_true(s.guest_button().disabled)
	assert_true(s.google_button().disabled)
	assert_true(s.language_button("ar").disabled)
	s.show_error("server:invalid")
	assert_false(s.guest_button().disabled)
	assert_false(s.google_button().disabled)
	assert_eq(s.message_text(), Loc.t("launch.signInFailed"))
	assert_false(s.message_text().contains("server:"), "the code is not for the player")
	s.show_error("server:unreachable")
	assert_eq(s.message_text(), Loc.t("launch.signInOffline"))

func test_cancelling_clears_the_wait() -> void:
	var s := _screen()
	s.set_busy()
	s.cancelled()
	assert_false(s.google_button().disabled)
	assert_eq(s.message_text(), "")

func test_the_mark_says_the_games_name() -> void:
	var s := _screen()
	assert_eq(s.title_text().to_lower(), Loc.t("app.title").to_lower())
	assert_eq(s.tagline_text(), Loc.t("launch.tagline"))

func test_arabic_letters_are_not_pulled_apart() -> void:
	var m: TitleMark = add_child_autofree(TitleMark.new())
	m.set_words("الثورة", "x")
	assert_eq((m._name.get_theme_font("font") as FontVariation).spacing_glyph, 0)
	assert_eq(m.name_text(), "الثورة")
	m.set_words("revolt", "x")
	assert_gt((m._name.get_theme_font("font") as FontVariation).spacing_glyph, 0)

func test_a_returning_player_sees_the_bar_and_no_choice() -> void:
	var s := _waiting()
	assert_true(s.visible)
	assert_true(s.loading_shown())
	assert_false(s.guest_button().is_visible_in_tree())
	assert_false(s.google_button().is_visible_in_tree())
	assert_false(s.language_button("en").is_visible_in_tree(), "not while the camp loads")

func test_the_bar_goes_on_from_stage_to_stage_and_never_back() -> void:
	var s := _waiting()
	assert_eq(s.stage(), "game")
	s._process(3.0)
	var first := s.progress()
	assert_gt(first, 0.1)
	s.set_stage("server")
	s.set_stage("game")
	assert_eq(s.stage(), "server")
	s._process(1.0)
	assert_gt(s.progress(), first)

func test_playing_turns_the_choice_into_the_wait_and_a_failed_sign_in_brings_it_back() -> void:
	var s := _screen()
	s.show_loading()
	assert_true(s.loading_shown())
	assert_false(s.guest_button().is_visible_in_tree())
	s.show_error("server:invalid")
	assert_false(s.loading_shown())
	assert_true(s.guest_button().is_visible_in_tree())

func test_a_trouble_is_said_with_a_button_and_goes_away() -> void:
	var s := _waiting()
	watch_signals(s)
	s.show_trouble({"result": 2, "status": 0})
	assert_true(s.in_trouble())
	assert_eq(s.trouble_text(), Loc.t("launch.trouble.offline.title"))
	assert_true(s.retry_button().is_visible_in_tree())
	s.retry_button().pressed.emit()
	assert_signal_emitted(s, "retry_pressed")
	assert_true(s.retry_button().disabled, "one try at a time")
	s.show_trouble({"result": 0, "status": 503})
	assert_false(s.retry_button().disabled)
	assert_eq(s.trouble_text(), Loc.t("launch.trouble.server.title"))
	s.clear_trouble()
	assert_false(s.retry_button().is_visible_in_tree())
	assert_true(s.loading_shown())

func test_a_player_signed_out_elsewhere_is_told_why_they_are_asked() -> void:
	var s := _waiting()
	s.open(true, Loc.t("launch.signedOut"))
	assert_eq(s.message_text(), Loc.t("launch.signedOut"))
	assert_true(s.google_button().is_visible_in_tree())

func test_close_hides_the_camp_too() -> void:
	var s := _screen()
	s.close()
	assert_false(s.visible)
	assert_false(s.camp_shown())

func test_the_language_is_chosen_before_anything_is_read() -> void:
	var s := _screen(false)
	watch_signals(s)
	for lang: String in LanguageSetting.LANGS:
		assert_eq(s.language_button(lang).text, Loc.t("language." + lang))
	assert_true(s.language_button("en").button_pressed)
	s.language_button("ar").pressed.emit()
	assert_signal_emitted_with_parameters(s, "language_selected", ["ar"])

func test_the_screen_start_put_up_is_taken_over_without_its_old_listeners() -> void:
	assert_null(OnboardingScreen.waiting(get_tree()))
	var layer := OnboardingScreen.make_layer()
	get_tree().root.add_child(layer)
	var heard := [0]
	OnboardingScreen.of_layer(layer).guest_pressed.connect(func() -> void: heard[0] += 1)
	assert_same(OnboardingScreen.waiting(get_tree()), layer)
	OnboardingScreen.of_layer(layer).guest_button().pressed.emit()
	assert_eq(heard[0], 0)
	layer.queue_free()
	assert_null(OnboardingScreen.waiting(get_tree()))
	await wait_process_frames(2)

func test_every_line_of_it_is_in_every_language() -> void:
	for lang: String in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		var keys: Array = range(1, OnboardingScreen.TIPS + 1).map(func(i: int) -> String: return "tip.%d" % i)
		for stage: String in ["game", "server", "camp"]:
			keys.append("doing." + stage)
		for kind: String in LaunchTrouble.KINDS:
			keys.append_array(["trouble.%s.title" % kind, "trouble.%s.text" % kind])
		for key: String in keys:
			assert_ne(Loc.t("launch." + key), "launch." + key, lang)
	TranslationServer.set_locale("en")
