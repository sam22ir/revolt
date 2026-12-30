class_name SettingsPage
extends PageFrame
## The Settings page: who is playing (avatar, name, level and power, Change name, "Link Google" marked as later), the language as three buttons,
## the sound switches, then the crash reports switch, a button to watch the opening movie again and the version. It opens from the player chip and the tab bar. The switches are kept on the device
## (SoundSettings) and turn GameSound's buses on and off.

signal language_selected(lang: String)
signal sound_toggled(kind: String, on: bool)
## The player turned crash reports on or off (Privacy, CrashReporting). Off by default.
signal crash_reports_toggled(on: bool)
## The player turned the phone's notifications on or off (Notices).
signal notices_toggled(on: bool)
## The player asked to change their name (main.gd opens the NameDialog).
signal rename_pressed
## Link Google was pressed (only possible when this build can sign in, see set_google_available).
signal link_pressed
## The player asked to watch the opening movie again (main.gd plays it over the page).
signal opening_requested
## Sign out was confirmed in the account sheet (main.gd ends the session and starts over as a new guest).
signal sign_out_confirmed
signal delete_confirmed

const LANGS: Array[String] = ["en", "ar", "fr"]
const SOUNDS: Array[String] = ["music", "effects", "voices"]

var _guest := UiKit.label("", UiKit.TITLE, HudTheme.TEXT, true)
var _guest_note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _level_chip := UiKit.stat_chip("base", "")
var _power_chip := UiKit.stat_chip("power", "")
var _rename := Button.new()
var _link := Button.new()
var _account_sheet := AccountSheet.new()
var _signout_dialog := KitDialog.new()
var _google_available := false
var _google_note := ""
var _titles := {}
var _version: Label
var _lang_buttons := {}
var _sound_labels := {}
var _sound_switches := {}
var _sound_on := {"music": SoundSettings.is_on("music"), "effects": SoundSettings.is_on("effects"), "voices": SoundSettings.is_on("voices")}
var _notices_card: Control
var _notices_note: Label
var _notices_switch := GameSwitch.new()
var _notices_on := true
var _notices_blocked := false
var _analytics: Label
var _opening := Button.new()
var _crash_switch := GameSwitch.new()
var _crash_on := false
## Asked before crash reports turn on: what is sent, and On or Off. A tap outside keeps them off.
var _crash_dialog := KitDialog.new()
var _account: Dictionary = {}
var _level := 0
var _power := 0

func _init() -> void:
	super("settings")
	body.add_child(_account_section())
	body.add_child(_language_section())
	body.add_child(_sound_section())
	_notices_card = _notices_section()
	body.add_child(_notices_card)
	body.add_child(_about_section())
	add_child(_crash_dialog)
	add_child(_account_sheet)
	add_child(_signout_dialog)
	_account_sheet.sign_in_pressed.connect(func() -> void: link_pressed.emit())
	_account_sheet.sign_out_pressed.connect(_ask_sign_out)
	_account_sheet.delete_confirmed.connect(func() -> void: delete_confirmed.emit())
	_signout_dialog.answered.connect(_on_sign_out_answer)
	_crash_dialog.answered.connect(_on_crash_answer)
	visible = false
	set_language(Fmt.lang())

## A headed card (its title is kept in `_titles` by its key); returns its body.
func _section(key: String, icon_name: String) -> VBoxContainer:
	var card := UiKit.section(icon_name)
	_titles[key] = UiKit.section_title(card)
	return UiKit.card_body(card)

func _account_section() -> Control:
	var inner := _section("settings.account", "avatar")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	row.add_child(UiKit.avatar(62.0))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", roundi(HudTheme.px(3)))
	_guest.clip_text = true
	column.add_child(_guest)
	column.add_child(_guest_note)
	column.add_child(UiKit.chips([_level_chip, _power_chip]))
	row.add_child(column)
	inner.add_child(row)
	_rename.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_rename, "wood")
	_rename.pressed.connect(func() -> void: rename_pressed.emit())
	# Change name and Link Google share a line when both texts fit, and Link Google moves to the next line when they do
	# not (any language, any width): a flow never cuts a button's text short.
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", roundi(HudTheme.px(8)))
	actions.add_theme_constant_override("v_separation", roundi(HudTheme.px(8)))
	for b: Button in [_rename, _link]:
		b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(b)
	_link.disabled = true
	# The button opens the account sheet (sign in, switch account, sign out); the sheet's own button starts the Google sign-in.
	_link.pressed.connect(func() -> void: _account_sheet.open(_account, _google_available))
	_link.icon = HudIcon.load_texture("link")
	_link.expand_icon = true
	_link.add_theme_constant_override("icon_max_width", roundi(HudTheme.px(24)))
	_link.add_theme_constant_override("h_separation", roundi(HudTheme.px(8)))
	HudTheme.dress(_link, "blue")
	inner.add_child(actions)
	return inner.get_parent()

func _language_section() -> Control:
	var inner := _section("settings.language", "language")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	var group := ButtonGroup.new()
	for lang in LANGS:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
		HudTheme.dress(b, "wood", "amber")
		b.pressed.connect(func() -> void: language_selected.emit(lang))
		row.add_child(b)
		_lang_buttons[lang] = b
	inner.add_child(row)
	return inner.get_parent()

func _sound_section() -> Control:
	var inner := _section("settings.sound", "effects")
	# Side by side, each name over its switch, so the page still fits a phone without scrolling.
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	inner.add_child(line)
	for kind in SOUNDS:
		var toggle := GameSwitch.new()
		toggle.pressed.connect(func() -> void:
			_sound_on[kind] = not _sound_on[kind]
			_style_toggle(kind, true)
			sound_toggled.emit(kind, _sound_on[kind]))
		_sound_switches[kind] = toggle
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
		var label := UiKit.label("", UiKit.BODY, HudTheme.TEXT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(label)
		column.add_child(toggle)
		line.add_child(column)
		_sound_labels[kind] = label
	return inner.get_parent()

func _style_toggle(kind: String, slide := false) -> void:
	var on: bool = _sound_on[kind]
	(_sound_switches[kind] as GameSwitch).set_on(on, Loc.t("settings.on" if on else "settings.off"), slide)

## Only on a build that can show notifications (set_notices).
func _notices_section() -> Control:
	var inner := _section("settings.notices", "clock")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_notices_note = UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
	_notices_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notices_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_notices_note)
	_notices_switch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_notices_switch.pressed.connect(func() -> void:
		_notices_on = not _notices_on
		_style_notices(true)
		notices_toggled.emit(_notices_on))
	row.add_child(_notices_switch)
	inner.add_child(row)
	inner.get_parent().visible = false
	return inner.get_parent()

func _style_notices(slide := false) -> void:
	_notices_switch.set_on(_notices_on, Loc.t("settings.on" if _notices_on else "settings.off"), slide)
	var blocked := _notices_on and _notices_blocked
	_notices_note.text = Loc.t("settings.noticesBlocked" if blocked else "settings.noticesNote")
	_notices_note.add_theme_color_override("font_color", HudTheme.LACKING if blocked else HudTheme.TEXT)

## Whether this build can show notifications, the player's choice, and whether the phone refuses them.
func set_notices(available: bool, on: bool, blocked: bool) -> void:
	_notices_card.visible = available
	_notices_on = on
	_notices_blocked = blocked
	_style_notices()

func _about_section() -> Control:
	var inner := _section("settings.about", "info")
	# The switch says itself what it turns on; turning it on first says what is sent (settings.analyticsNote).
	_analytics = _line(inner, "lock", _crash_switch)
	_analytics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crash_switch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_opening.focus_mode = Control.FOCUS_NONE
	_opening.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	_opening.icon = HudIcon.load_texture("music")
	_opening.expand_icon = true
	_opening.add_theme_constant_override("icon_max_width", roundi(HudTheme.px(24)))
	_opening.add_theme_constant_override("h_separation", roundi(HudTheme.px(8)))
	HudTheme.dress(_opening, "wood")
	_opening.pressed.connect(func() -> void: opening_requested.emit())
	inner.add_child(_opening)
	_crash_switch.pressed.connect(_on_crash_pressed)
	_version = UiKit.section_value(inner.get_parent(), "")
	return inner.get_parent()

func _on_crash_pressed() -> void:
	if _crash_on:
		_set_crash(false)
		return
	_crash_dialog.message.text = "%s\n\n%s" % [Loc.t("settings.analytics"), Loc.t("settings.analyticsNote")]
	_crash_dialog.yes.text = Loc.t("settings.on")
	_crash_dialog.no.text = Loc.t("settings.off")
	_crash_dialog.visible = true

func _on_crash_answer(yes: bool) -> void:
	_crash_dialog.visible = false
	if yes:
		_set_crash(true)

func _set_crash(on: bool) -> void:
	_crash_on = on
	_style_crash(true)
	crash_reports_toggled.emit(on)

func _style_crash(slide := false) -> void:
	_crash_switch.set_on(_crash_on, Loc.t("settings.on" if _crash_on else "settings.off"), slide)

## Shows the saved choice (Privacy.crash_reports_on) without emitting `crash_reports_toggled`.
func set_crash_reports(on: bool) -> void:
	_crash_on = on
	_style_crash()

## One line of a section: an icon, a text and a control at the end. Returns its label.
func _line(inner: VBoxContainer, icon_name: String, trailing: Control) -> Label:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	var icon := HudIcon.new(icon_name, 30.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := UiKit.label("", UiKit.BODY + 1.0, HudTheme.TEXT)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	if trailing != null:
		row.add_child(trailing)
	inner.add_child(row)
	return text

## Shows who is playing: the account as the server sent it (Session.account).
func set_account(account: Dictionary) -> void:
	_account = account
	_account_sheet.set_account(account)
	refresh()

## The player's level and power, as the player chip shows them.
func set_player(level: int, power: int) -> void:
	if level == _level and power == _power:
		return
	_level = level
	_power = power
	_set_chips()

func _set_chips() -> void:
	var lang := Fmt.lang()
	UiKit.set_chip(_level_chip, Loc.t("hud.level", {"level": Fmt.amount(lang, _level)}))
	UiKit.set_chip(_power_chip, Loc.t("hud.power", {"amount": Fmt.amount(lang, _power)}))

## Highlights the active language and translates every text again.
func set_language(lang: String) -> void:
	for id: String in _lang_buttons:
		(_lang_buttons[id] as Button).set_pressed_no_signal(id == lang)
	refresh()

func refresh() -> void:
	set_title(Loc.t("settings.title"), Loc.t("settings.back"))
	for key: String in _titles:
		(_titles[key] as Label).text = Loc.t(key)
	var shown := PlayerNameModel.display(_account)
	_guest.text = shown if _account.get("nameChosen") == true else Loc.t("settings.guestId", {"id": shown})
	# A name may be Arabic or Latin whatever the interface language.
	_guest.text_direction = Control.TEXT_DIRECTION_AUTO
	_rename.text = Loc.t("playerName.change" if _account.get("nameChosen") == true else "playerName.title")
	_rename.disabled = _account.is_empty()
	_guest_note.text = Loc.t("settings.guestNote")
	_set_chips()
	_refresh_link()
	_style_notices()
	_account_sheet.refresh()
	for lang: String in _lang_buttons:
		(_lang_buttons[lang] as Button).text = Loc.t("language." + lang)
	for kind: String in _sound_labels:
		(_sound_labels[kind] as Label).text = Loc.t("settings." + kind)
		_style_toggle(kind)
	_analytics.text = Loc.t("settings.analytics")
	_opening.text = Loc.t("settings.opening")
	_style_crash()
	var version := String(ProjectSettings.get_setting("application/config/version", ""))
	_version.text = Loc.t("settings.version", {"version": version if version != "" else "0.1"})

func language_button(lang: String) -> Button:
	return _lang_buttons[lang]

func rename_button() -> Button:
	return _rename

## Whether this build can sign in with Google (Android build with the plugin and a web client ID). Without it the button
## stays disabled and says "Later".
func set_google_available(on: bool, debug_note: String = "") -> void:
	_google_available = on
	_google_note = debug_note
	_refresh_link()

## Shows that the last attempt failed: the localized sentence and the technical detail in the account sheet (opened if it was
## closed), and the sentence under the player's name.
func show_link_error(detail: String = "") -> void:
	if not _account_sheet.visible:
		_account_sheet.open(_account, _google_available)
	_account_sheet.show_error(detail)
	_guest_note.text = Loc.t("settings.googleFailed")

## While a sign-in is under way: the sheet's button says so and cannot be pressed twice.
func set_link_busy() -> void:
	_account_sheet.set_busy()

func _refresh_link() -> void:
	var google: Variant = _account.get("google")
	if google is Dictionary:
		var email := String((google as Dictionary).get("email", "")) if (google as Dictionary).get("email") != null else ""
		_link.text = Loc.t("settings.googleLinked", {"email": email}) if email != "" else Loc.t("settings.googleLinkedNoEmail")
		_link.disabled = false
	elif _google_available:
		_link.text = Loc.t("settings.accountManage")
		_link.disabled = false
	else:
		_link.text = "%s · %s" % [Loc.t("settings.linkGoogle"), Loc.t("settings.later")]
		# Debug builds say why (set by main), so a phone test shows what is missing.
		if _google_note != "":
			_link.text += " [%s]" % _google_note
		_link.disabled = true

func opening_button() -> Button:
	return _opening

func link_button() -> Button:
	return _link

func sound_on(kind: String) -> bool:
	return _sound_on[kind]

func sound_toggle(kind: String) -> GameSwitch:
	return _sound_switches[kind]

func crash_toggle() -> GameSwitch:
	return _crash_switch

func crash_reports_on() -> bool:
	return _crash_on

func crash_dialog() -> KitDialog:
	return _crash_dialog

func account_sheet() -> AccountSheet:
	return _account_sheet

func sign_out_dialog() -> KitDialog:
	return _signout_dialog

func manage_button() -> Button:
	return _link

func _ask_sign_out() -> void:
	_signout_dialog.message.text = Loc.t("settings.accountConfirmSignOut")
	_signout_dialog.yes.text = Loc.t("settings.accountConfirmYes")
	_signout_dialog.no.text = Loc.t("settings.accountConfirmNo")
	_signout_dialog.visible = true

func _on_sign_out_answer(yes: bool) -> void:
	_signout_dialog.visible = false
	if yes:
		_account_sheet.close()
		sign_out_confirmed.emit()
