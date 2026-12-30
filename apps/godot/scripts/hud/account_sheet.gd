class_name AccountSheet
extends Control
## The account screen over Settings: who is signed in, and the three things a player can do about it. A guest signs in with
## Google (loads the Google account's base if it has one, else keeps this base and links it). A signed-in player can use another
## Google account, or sign out (the base stays saved with the Google account). A guest cannot sign out: the base would be lost.
## It only shows and forwards taps; main.gd talks to Google and the server.

signal sign_in_pressed
signal sign_out_pressed
## The player said yes to deleting everything.
signal delete_confirmed
signal closed

var _title := UiKit.label("", UiKit.TITLE, HudTheme.TEXT, true)
var _status := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _google := Button.new()
var _google_note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _sign_out := Button.new()
var _sign_out_note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _error := UiKit.label("", UiKit.SMALL, HudTheme.TEXT, false, true)
var _close := Button.new()
var _delete := Button.new()
var _delete_note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _sure := KitDialog.new()
var _account: Dictionary = {}
var _google_available := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = HudTheme.px(320)
	card.add_theme_stylebox_override("panel", HudTheme.sheet(18.0, 18.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	for l: Label in [_status, _google_note, _sign_out_note, _delete_note, _error]:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_title)
	box.add_child(_status)
	box.add_child(_button(_google, "blue"))
	box.add_child(_google_note)
	box.add_child(_button(_sign_out, "red"))
	box.add_child(_sign_out_note)
	box.add_child(UiKit.divider())
	box.add_child(_button(_delete, "wood"))
	box.add_child(_delete_note)
	_error.visible = false
	box.add_child(_error)
	box.add_child(_button(_close, "wood"))
	card.add_child(box)
	centre.add_child(card)
	add_child(_sure)
	_delete.pressed.connect(func() -> void:
		_sure.message.text = Loc.t("settings.accountDeleteAsk")
		_sure.yes.text = Loc.t("settings.accountDeleteYes")
		_sure.no.text = Loc.t("settings.accountDeleteNo")
		_sure.visible = true)
	_sure.answered.connect(func(yes: bool) -> void:
		_sure.visible = false
		if yes:
			_delete.disabled = true
			delete_confirmed.emit())
	_google.pressed.connect(func() -> void: sign_in_pressed.emit())
	_sign_out.pressed.connect(func() -> void: sign_out_pressed.emit())
	_close.pressed.connect(close)

func _button(b: Button, tone: String) -> Button:
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	HudTheme.dress(b, tone)
	return b

## Opens the sheet for this account. `google_available` is whether this build can sign in with Google at all.
func open(account: Dictionary, google_available: bool) -> void:
	_account = account
	_google_available = google_available
	_error.text = ""
	_error.visible = _error.text != ""
	visible = true
	refresh()

func close() -> void:
	if visible:
		visible = false
		closed.emit()

## The account changed behind the sheet (a link went through): shows it again.
func set_account(account: Dictionary) -> void:
	_account = account
	if visible:
		refresh()

func is_linked() -> bool:
	return _account.get("google") is Dictionary

func refresh() -> void:
	_title.text = Loc.t("settings.accountTitle")
	var google: Variant = _account.get("google")
	if google is Dictionary:
		var email := String((google as Dictionary).get("email", "")) if (google as Dictionary).get("email") != null else ""
		_status.text = Loc.t("settings.accountLinked", {"email": email}) if email != "" else Loc.t("settings.accountLinkedNoEmail")
		_google.text = Loc.t("settings.accountSwitch")
		_google_note.text = Loc.t("settings.accountSwitchNote")
		_sign_out.disabled = false
		_sign_out_note.text = Loc.t("settings.accountSignOutNote")
	else:
		_status.text = Loc.t("settings.accountGuest")
		_google.text = Loc.t("settings.accountSignIn")
		_google_note.text = Loc.t("settings.accountSignInNote")
		_sign_out.disabled = true
		_sign_out_note.text = Loc.t("settings.accountSignOutGuest")
	_sign_out.text = Loc.t("settings.accountSignOut")
	_google.disabled = not _google_available
	_close.text = Loc.t("settings.accountClose")
	_delete.text = Loc.t("settings.accountDelete")
	_delete.disabled = false
	_delete_note.text = Loc.t("settings.accountDeleteNote")

## While a Google sign-in is under way.
func set_busy() -> void:
	_google.text = "…"
	_google.disabled = true
	_error.text = ""
	_error.visible = _error.text != ""

## The last attempt failed: the localized sentence, and the technical detail under it.
func show_error(detail: String) -> void:
	refresh()
	_error.text = "%s\n%s" % [Loc.t("settings.googleFailed"), detail.left(90)] if detail != "" else Loc.t("settings.googleFailed")
	_error.visible = _error.text != ""

## The server did not confirm: nothing was deleted.
func show_delete_failed() -> void:
	refresh()
	_error.text = Loc.t("settings.accountDeleteFailed")
	_error.visible = true

func delete_button() -> Button:
	return _delete

func sure() -> KitDialog:
	return _sure

func google_button() -> Button:
	return _google

func sign_out_button() -> Button:
	return _sign_out

func close_button() -> Button:
	return _close

func status_text() -> String:
	return _status.text

func error_text() -> String:
	return _error.text

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		close()
