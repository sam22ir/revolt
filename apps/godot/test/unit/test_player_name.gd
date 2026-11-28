extends GutTest
## The player's name: what the top bar shows, the quick length check, the refusal texts, and the dialog that sends it.

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_the_shown_name_is_the_chosen_one_or_the_random_tag() -> void:
	assert_eq(PlayerNameModel.display({}), "", "before the server said")
	assert_eq(PlayerNameModel.display({"handle": "BAF466", "nameChosen": false}), "#BAF466")
	assert_eq(PlayerNameModel.display({"handle": "جميلة", "nameChosen": true}), "جميلة")

func test_only_a_player_without_a_chosen_name_is_asked() -> void:
	assert_false(PlayerNameModel.should_prompt({}))
	assert_true(PlayerNameModel.should_prompt({"handle": "BAF466", "nameChosen": false}))
	assert_false(PlayerNameModel.should_prompt({"handle": "Amine", "nameChosen": true}))

func test_the_quick_check_uses_the_lengths_from_the_rules() -> void:
	assert_eq(PlayerNameModel.min_length(), 3)
	assert_eq(PlayerNameModel.max_length(), 12)
	assert_eq(PlayerNameModel.normalise("  Ali   B "), "Ali B")
	assert_eq(PlayerNameModel.quick_check("Al"), "bad_name")
	assert_eq(PlayerNameModel.quick_check("  Ali  "), "")
	assert_eq(PlayerNameModel.quick_check("محمد"), "")
	assert_eq(PlayerNameModel.quick_check("a".repeat(13)), "bad_name")

func test_refusals_have_texts_and_the_wait_reads_in_days_or_hours() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		for reason: String in PlayerNameModel.REASONS:
			assert_ne(PlayerNameModel.error_text(reason, 0, 0), "", reason)
		assert_eq(PlayerNameModel.error_text("unreachable", 0, 0), Loc.t("playerName.error.failed"))
	TranslationServer.set_locale("en")
	var day := PlayerNameModel.DAY_MS
	assert_eq(PlayerNameModel.wait_text(7 * day, 0), Loc.t("playerName.days", {"count": 7}))
	assert_eq(PlayerNameModel.wait_text(2 * day + 1, 0), Loc.t("playerName.days", {"count": 3}))
	assert_eq(PlayerNameModel.wait_text(2 * 3600 * 1000, 0), Fmt.duration(2 * 3600 * 1000))
	assert_string_contains(PlayerNameModel.error_text("too_soon", 5 * day, 0), Loc.t("playerName.days", {"count": 5}))

func test_the_dialog_sends_a_normalised_name_and_refuses_a_short_one_locally() -> void:
	var d: NameDialog = add_child_autofree(NameDialog.new())
	d.open("")
	assert_true(d.visible)
	watch_signals(d)
	d.input.text = "Al"
	d.save.pressed.emit()
	assert_signal_not_emitted(d, "submitted")
	assert_true(d.error.visible)
	d.input.text = "  Amine   B "
	d.save.pressed.emit()
	assert_signal_emitted_with_parameters(d, "submitted", ["Amine B"])
	d.set_busy(true)
	d.later.pressed.emit()
	assert_true(d.visible, "Later waits while the name is on its way")
	d.set_busy(false)
	d.later.pressed.emit()
	assert_false(d.visible)
	assert_signal_emitted(d, "dismissed")

func test_the_dialog_texts_follow_the_language() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var d: NameDialog = add_child_autofree(NameDialog.new())
		assert_eq(d.title.text, Loc.t("playerName.title"), lang)
		assert_eq(d.save.text, Loc.t("playerName.save"), lang)
