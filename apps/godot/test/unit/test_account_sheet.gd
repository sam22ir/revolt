extends GutTest
## The account sheet: a guest can sign in but not sign out; a signed-in player can switch account or sign out (after a question).

func _sheet(account: Dictionary, google_ok := true) -> AccountSheet:
	var s: AccountSheet = add_child_autofree(AccountSheet.new())
	s.open(account, google_ok)
	return s

func test_a_guest_signs_in_and_cannot_sign_out() -> void:
	var s := _sheet({"handle": "g", "google": null})
	assert_true(s.visible)
	assert_eq(s.google_button().text, Loc.t("settings.accountSignIn"))
	assert_false(s.google_button().disabled)
	assert_true(s.sign_out_button().disabled)

func test_a_signed_in_player_can_switch_and_sign_out() -> void:
	var s := _sheet({"handle": "g", "google": {"email": "a@b.co"}})
	assert_true(s.status_text().contains("a@b.co"))
	assert_eq(s.google_button().text, Loc.t("settings.accountSwitch"))
	assert_false(s.sign_out_button().disabled)

func test_without_google_in_this_build_the_sign_in_button_is_off() -> void:
	assert_true(_sheet({"handle": "g", "google": null}, false).google_button().disabled)

func test_buttons_forward_close_and_errors_show() -> void:
	var s := _sheet({"handle": "g", "google": {"email": ""}})
	watch_signals(s)
	s.google_button().pressed.emit()
	assert_signal_emitted(s, "sign_in_pressed")
	s.sign_out_button().pressed.emit()
	assert_signal_emitted(s, "sign_out_pressed")
	s.show_error("NoCredentialException|none")
	assert_true(s.error_text().contains("NoCredentialException"))
	s.close_button().pressed.emit()
	assert_false(s.visible)
	assert_signal_emitted(s, "closed")

func test_signing_out_from_settings_asks_first() -> void:
	var page: SettingsPage = add_child_autofree(SettingsPage.new())
	page.set_account({"handle": "g", "google": {"email": "a@b.co"}})
	watch_signals(page)
	page.manage_button().pressed.emit()
	assert_true(page.account_sheet().visible)
	page.account_sheet().sign_out_button().pressed.emit()
	assert_true(page.sign_out_dialog().visible)
	assert_signal_not_emitted(page, "sign_out_confirmed")
	page.sign_out_dialog().no.pressed.emit()
	assert_signal_not_emitted(page, "sign_out_confirmed")
	page.account_sheet().sign_out_button().pressed.emit()
	page.sign_out_dialog().yes.pressed.emit()
	assert_signal_emitted(page, "sign_out_confirmed")
	assert_false(page.account_sheet().visible)

func test_the_sheet_signs_in_through_the_settings_link_signal() -> void:
	var page: SettingsPage = add_child_autofree(SettingsPage.new())
	watch_signals(page)
	page.manage_button().pressed.emit()
	page.account_sheet().google_button().pressed.emit()
	assert_signal_emitted(page, "link_pressed")

func test_deleting_asks_first_and_only_yes_deletes() -> void:
	var sheet: AccountSheet = add_child_autofree(AccountSheet.new())
	sheet.open({}, true)
	var deleted := [0]
	sheet.delete_confirmed.connect(func() -> void: deleted[0] += 1)
	sheet.delete_button().pressed.emit()
	assert_true(sheet.sure().visible)
	sheet.sure().no.pressed.emit()
	assert_eq([deleted[0], sheet.sure().visible], [0, false])
	sheet.delete_button().pressed.emit()
	sheet.sure().yes.pressed.emit()
	assert_eq([deleted[0], sheet.delete_button().disabled], [1, true])
	sheet.show_delete_failed()
	assert_false(sheet.delete_button().disabled)
	assert_eq(sheet.error_text(), Loc.t("settings.accountDeleteFailed"))
