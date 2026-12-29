extends GutTest
## The launch screen: Play and the two Google links, Google ones off when this build cannot sign in, all wait while a sign-in runs;
## a returning player gets a loading line instead of the choice.

func _screen(google_ok := true) -> OnboardingScreen:
	var s: OnboardingScreen = add_child_autofree(OnboardingScreen.new())
	s.open(google_ok)
	return s

func test_play_and_the_google_links_are_shown_and_forward() -> void:
	var s := _screen()
	assert_true(s.visible)
	assert_eq(s.sign_in_button().text, Loc.t("launch.signIn"))
	assert_eq(s.sign_up_button().text, Loc.t("launch.signUp"))
	assert_eq(s.guest_button().text, Loc.t("launch.play"))
	watch_signals(s)
	s.sign_in_button().pressed.emit()
	s.sign_up_button().pressed.emit()
	s.guest_button().pressed.emit()
	assert_signal_emitted(s, "sign_in_pressed")
	assert_signal_emitted(s, "sign_up_pressed")
	assert_signal_emitted(s, "guest_pressed")

func test_without_google_only_play_is_left() -> void:
	var s := _screen(false)
	assert_false(s.sign_in_button().visible)
	assert_false(s.sign_up_button().visible)
	assert_true(s.guest_button().visible)
	assert_false(s.guest_button().disabled)
	assert_eq(s.message_text(), "")

func test_busy_waits_and_an_error_gives_the_buttons_back() -> void:
	var s := _screen()
	s.set_busy()
	assert_true(s.guest_button().disabled)
	assert_true(s.sign_in_button().disabled)
	s.show_error("server:invalid")
	assert_false(s.guest_button().disabled)
	assert_false(s.sign_in_button().disabled)
	assert_true(s.message_text().contains("server:invalid"))

func test_cancelling_clears_the_wait() -> void:
	var s := _screen()
	s.set_busy()
	s.cancelled()
	assert_false(s.sign_up_button().disabled)
	assert_eq(s.message_text(), "")

func test_play_is_the_big_button_and_the_title_is_the_game_name() -> void:
	var s := _screen()
	assert_true(s.guest_button().visible)
	assert_gte(s.guest_button().custom_minimum_size.y, HudTheme.px(UiKit.TAP))
	assert_eq(s.title_text(), Loc.t("app.title"))
	assert_eq(s.tagline_text(), Loc.t("launch.tagline"))

func test_a_returning_player_sees_the_loading_line_and_no_choice() -> void:
	var s: OnboardingScreen = add_child_autofree(OnboardingScreen.new())
	s.open_loading()
	assert_true(s.visible)
	assert_true(s.loading_shown())
	assert_false(s.guest_button().visible)
	assert_false(s.sign_in_button().visible)
	assert_false(s.sign_up_button().visible)

func test_playing_turns_the_choice_into_the_loading_line() -> void:
	var s := _screen()
	s.show_loading()
	assert_true(s.loading_shown())
	assert_false(s.guest_button().visible)
	assert_false(s.sign_in_button().visible)

func test_a_failed_sign_in_brings_the_choice_back() -> void:
	var s := _screen()
	s.show_loading()
	s.show_error("server:invalid")
	assert_false(s.loading_shown())
	assert_true(s.guest_button().visible)

func test_close_hides_the_camp_too() -> void:
	var s := _screen()
	s.close()
	assert_false(s.visible)
	assert_false(s.camp_shown())

func test_the_language_is_chosen_before_anything_is_read() -> void:
	var s := _screen(false)
	watch_signals(s)
	for lang: String in SettingsPage.LANGS:
		assert_eq(s.language_button(lang).text, Loc.t("language." + lang))
	assert_true(s.language_button("en").button_pressed)
	s.language_button("ar").pressed.emit()
	assert_signal_emitted_with_parameters(s, "language_selected", ["ar"])
	s.show_loading()
	assert_false(s.language_button("en").is_visible_in_tree(), "not while the camp loads")
