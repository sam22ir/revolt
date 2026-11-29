class_name OnboardingScreen
extends Control
## The first screen of a new install, and of the start after signing out: sign in with Google (get an existing base back), sign up
## with Google (a new base kept on the Google account), or continue as a guest. It only shows and forwards taps; main.gd talks to
## Google and the server. Shown over everything, before the guest account is even created.

signal sign_in_pressed
signal sign_up_pressed
signal guest_pressed

var _title := UiKit.label("", UiKit.TITLE, HudTheme.TEXT, true)
var _subtitle := UiKit.label("", UiKit.BODY, HudTheme.TEXT_SECOND, false, true)
var _sign_in := Button.new()
var _sign_in_note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _sign_up := Button.new()
var _sign_up_note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _guest := Button.new()
var _guest_note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _message := UiKit.label("", UiKit.SMALL, HudTheme.TEXT, false, true)
var _google_available := false
var _busy := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_child(PageBackdrop.new())
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = HudTheme.px(300)
	box.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	for l: Label in [_title, _subtitle, _sign_in_note, _sign_up_note, _guest_note, _message]:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	box.add_child(_subtitle)
	box.add_child(_spacer())
	box.add_child(_button(_sign_in, "blue"))
	box.add_child(_sign_in_note)
	box.add_child(_button(_sign_up, "red"))
	box.add_child(_sign_up_note)
	box.add_child(_button(_guest, "wood"))
	box.add_child(_guest_note)
	box.add_child(_message)
	centre.add_child(box)
	_sign_in.pressed.connect(func() -> void: sign_in_pressed.emit())
	_sign_up.pressed.connect(func() -> void: sign_up_pressed.emit())
	_guest.pressed.connect(func() -> void: guest_pressed.emit())
	refresh()

func _spacer() -> Control:
	var s := Control.new()
	s.custom_minimum_size.y = HudTheme.px(8)
	return s

func _button(b: Button, tone: String) -> Button:
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	HudTheme.dress(b, tone)
	return b

## Opens the screen. `google_available` is whether this build can sign in with Google at all (the two Google buttons are off if not).
func open(google_available: bool) -> void:
	_google_available = google_available
	_busy = false
	visible = true
	refresh()
	_message.text = "" if google_available else Loc.t("onboarding.unavailable")

func close() -> void:
	visible = false

func refresh() -> void:
	_title.text = Loc.t("onboarding.title")
	_subtitle.text = Loc.t("onboarding.subtitle")
	_sign_in.text = Loc.t("onboarding.signIn")
	_sign_up.text = Loc.t("onboarding.signUp")
	_guest.text = Loc.t("onboarding.guest")
	_sign_in_note.text = Loc.t("onboarding.signInNote")
	_sign_up_note.text = Loc.t("onboarding.signUpNote")
	_guest_note.text = Loc.t("onboarding.guestNote")
	_apply_enabled()

func _apply_enabled() -> void:
	_sign_in.disabled = _busy or not _google_available
	_sign_up.disabled = _busy or not _google_available
	_guest.disabled = _busy

## While Google or the server is answering: every button waits.
func set_busy() -> void:
	_busy = true
	_message.text = Loc.t("onboarding.working")
	_apply_enabled()

## A sign-in that did not work: the buttons are back, with the reason under them.
func show_error(detail: String) -> void:
	_busy = false
	_message.text = Loc.t("onboarding.failed", {"detail": detail})
	_apply_enabled()

## The player closed the Google picker: back to the choice, nothing to report.
func cancelled() -> void:
	_busy = false
	_message.text = "" if _google_available else Loc.t("onboarding.unavailable")
	_apply_enabled()

func sign_in_button() -> Button:
	return _sign_in

func sign_up_button() -> Button:
	return _sign_up

func guest_button() -> Button:
	return _guest

func message_text() -> String:
	return _message.text
