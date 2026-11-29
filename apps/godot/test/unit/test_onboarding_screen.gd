extends GutTest
## The first-launch screen: three choices, Google ones off when this build cannot sign in, all wait while a sign-in runs.

func _screen(google_ok := true) -> OnboardingScreen:
	var s: OnboardingScreen = add_child_autofree(OnboardingScreen.new())
	s.open(google_ok)
	return s

func test_three_choices_are_shown_and_forward() -> void:
	var s := _screen()
	assert_true(s.visible)
	assert_eq(s.sign_in_button().text, Loc.t("onboarding.signIn"))
	assert_eq(s.sign_up_button().text, Loc.t("onboarding.signUp"))
	assert_eq(s.guest_button().text, Loc.t("onboarding.guest"))
	watch_signals(s)
	s.sign_in_button().pressed.emit()
	s.sign_up_button().pressed.emit()
	s.guest_button().pressed.emit()
	assert_signal_emitted(s, "sign_in_pressed")
	assert_signal_emitted(s, "sign_up_pressed")
	assert_signal_emitted(s, "guest_pressed")

func test_without_google_only_guest_is_on_and_it_says_why() -> void:
	var s := _screen(false)
	assert_true(s.sign_in_button().disabled)
	assert_true(s.sign_up_button().disabled)
	assert_false(s.guest_button().disabled)
	assert_eq(s.message_text(), Loc.t("onboarding.unavailable"))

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
