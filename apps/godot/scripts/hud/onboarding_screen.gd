class_name OnboardingScreen
extends Control
## The launch screen, the first thing after the boot image on every start: the cinematic camp at dawn (TitleBackdrop) behind the game's title. A new
## install (or a start after signing out) gets the choice: Play (a guest account, started silently), or the two Google links, under it
## ("Already playing? Sign in", "Sign up with Google"; both are left out when this build cannot sign in with Google). A returning player gets a loading line instead of the choice. Either way the
## screen stays until the base is ready, then dissolves into it (`dissolve`). It only shows and forwards taps; main.gd talks to Google
## and the server. Shown over everything, before the guest account is even created. The class keeps its old name and signals.

signal sign_in_pressed
signal sign_up_pressed
signal guest_pressed
## A language was tapped, before the first word of the game is read or heard.
signal language_selected(lang: String)

const TITLE := 38.0
const PLAY_W := 250.0
const PLAY_H := 58.0
## The seconds each part takes to come in after the screen opens.
const HEAD_AT := 0.4
const HEAD_S := 0.9
const FOOT_AT := 1.3
const FOOT_S := 0.6
const DISSOLVE_S := 0.5
const CREAM := Color("f6e8c8")
const INK := Color("2a190d")

var _camp := TitleBackdrop.new()
var _head := VBoxContainer.new()
var _title := UiKit.label("", TITLE, CREAM, true)
var _rule := ColorRect.new()
var _tagline := UiKit.label("", UiKit.BIG - 2.0, CREAM, true, true)
var _foot := VBoxContainer.new()
var _play := Button.new()
var _sign_in := Button.new()
var _sign_up := Button.new()
var _languages := HBoxContainer.new()
var _message := UiKit.label("", UiKit.SMALL, CREAM, false, true)
var _loading := UiKit.label("", UiKit.BODY, CREAM, false, true)
var _google_available := false
var _busy := false
var _loading_mode := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_child(_camp)
	add_child(_scrim(true))
	add_child(_scrim(false))
	_build_head()
	_build_foot()
	_play.pressed.connect(func() -> void: guest_pressed.emit())
	_sign_in.pressed.connect(func() -> void: sign_in_pressed.emit())
	_sign_up.pressed.connect(func() -> void: sign_up_pressed.emit())
	refresh()

## A soft dark band over the camp, so the title (top) and the buttons (bottom) read on any part of it.
func _scrim(top: bool) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.06, 0.03, 0.01, 0.55 if top else 0.0))
	gradient.set_color(1, Color(0.06, 0.03, 0.01, 0.0 if top else 0.82))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_right = 1.0
	r.anchor_top = 0.0 if top else 0.52
	r.anchor_bottom = 0.5 if top else 1.0
	return r

func _build_head() -> void:
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.alignment = BoxContainer.ALIGNMENT_BEGIN
	_head.anchor_left = 0.0
	_head.anchor_right = 1.0
	_head.anchor_top = 0.0
	_head.anchor_bottom = 0.0
	_head.offset_top = HudTheme.px(56)
	_head.offset_left = HudTheme.px(24)
	_head.offset_right = -HudTheme.px(24)
	_head.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	for l: Label in [_title, _tagline]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", roundi(HudTheme.px(6) if l == _title else HudTheme.px(3)))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", roundi(HudTheme.px(2)))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule.color = HudTheme.GOLD
	_rule.custom_minimum_size = Vector2(HudTheme.px(96), maxf(2.0, HudTheme.px(2)))
	_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.add_child(_title)
	_head.add_child(_rule)
	_head.add_child(_tagline)
	add_child(_head)

func _build_foot() -> void:
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.alignment = BoxContainer.ALIGNMENT_END
	_foot.anchor_left = 0.0
	_foot.anchor_right = 1.0
	_foot.anchor_top = 1.0
	_foot.anchor_bottom = 1.0
	_foot.offset_top = -HudTheme.px(260)
	_foot.offset_bottom = -HudTheme.px(34)
	_foot.offset_left = HudTheme.px(24)
	_foot.offset_right = -HudTheme.px(24)
	_foot.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	_play.focus_mode = Control.FOCUS_NONE
	_play.custom_minimum_size = Vector2(HudTheme.px(PLAY_W), HudTheme.px(PLAY_H))
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BIG))
	_play.add_theme_font_override("font", load(UiKit.BOLD))
	HudTheme.dress(_play, "green")
	for b: Button in [_sign_in, _sign_up]:
		_link(b)
	for l: Label in [_message, _loading]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("shadow_offset_y", roundi(HudTheme.px(1)))
	_build_languages()
	_foot.add_child(_loading)
	_foot.add_child(_languages)
	_foot.add_child(_spacer())
	_foot.add_child(_play)
	_foot.add_child(_spacer())
	_foot.add_child(_sign_in)
	_foot.add_child(_sign_up)
	_foot.add_child(_message)
	add_child(_foot)

## The languages, each in its own words, the current one lit: a phone set to one language may belong to someone who plays in another.
func _build_languages() -> void:
	_languages.alignment = BoxContainer.ALIGNMENT_CENTER
	_languages.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_languages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var group := ButtonGroup.new()
	for lang: String in SettingsPage.LANGS:
		var b := Button.new()
		b.name = "Lang_" + lang
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(HudTheme.px(88), HudTheme.px(38))
		b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
		for state in ["normal", "hover", "disabled"]:
			b.add_theme_stylebox_override(state, HudTheme.flat(Color(0.06, 0.03, 0.01, 0.6), 19.0))
		for state in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, HudTheme.flat(Color(0.06, 0.03, 0.01, 0.75), 19.0, HudTheme.GOLD, 1.6))
		b.add_theme_color_override("font_color", CREAM)
		b.add_theme_color_override("font_pressed_color", HudTheme.GOLD)
		b.add_theme_color_override("font_hover_pressed_color", HudTheme.GOLD)
		b.pressed.connect(func() -> void: language_selected.emit(lang))
		_languages.add_child(b)

func language_button(lang: String) -> Button:
	return _languages.get_node("Lang_" + lang)

func _spacer() -> Control:
	var s := Control.new()
	s.custom_minimum_size.y = HudTheme.px(6)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

## A quiet text button: no box, a cream line the finger can hit (a full tap height).
func _link(b: Button) -> void:
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", HudTheme.TEXT)
	b.add_theme_color_override("font_hover_color", CREAM)
	b.add_theme_color_override("font_pressed_color", HudTheme.GOLD)
	b.add_theme_color_override("font_disabled_color", HudTheme.TEXT_SECOND)
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", roundi(HudTheme.px(3)))

## Opens the choice (a new install). `google_available` is whether this build can sign in with Google at all (the two Google links are
## off if not).
func open(google_available: bool) -> void:
	_google_available = google_available
	_busy = false
	_loading_mode = false
	visible = true
	refresh()
	_message.text = ""
	_start_camp()
	_play_in()

## Opens the loading line (a returning player): no choice, the camp and the title, then the base.
func open_loading() -> void:
	_loading_mode = true
	visible = true
	refresh()
	_start_camp()
	_play_in()

## The player chose to play: the choice gives way to the loading line, on the same screen.
func show_loading() -> void:
	_loading_mode = true
	_busy = false
	_message.text = ""
	refresh()

func close() -> void:
	visible = false
	_camp.set_shown(false)

## Fades the whole screen away over the base, which is built under it, then closes. Returns when it is gone.
func dissolve() -> void:
	if not visible:
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, DISSOLVE_S)
	await t.finished
	close()

func _start_camp() -> void:
	_camp.start()
	_camp.set_shown(true)

## The screen comes in: the picture is there from the first frame (the boot image is this very screen, without the words, see
## tools/title_splash.gd), then the title fades in, then the buttons (or the loading line).
func _play_in() -> void:
	modulate.a = 1.0
	_head.modulate.a = 0.0
	_foot.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(_head, "modulate:a", 1.0, HEAD_S).set_delay(HEAD_AT)
	t.tween_property(_foot, "modulate:a", 1.0, FOOT_S).set_delay(FOOT_AT)

func refresh() -> void:
	_title.text = Loc.t("app.title")
	_tagline.text = Loc.t("launch.tagline")
	_play.text = Loc.t("launch.play")
	_sign_in.text = Loc.t("launch.signIn")
	_sign_up.text = Loc.t("launch.signUp")
	_loading.text = Loc.t("launch.loading")
	for lang: String in SettingsPage.LANGS:
		language_button(lang).text = Loc.t("language." + lang)
		language_button(lang).set_pressed_no_signal(lang == Fmt.lang())
	_apply_enabled()

func _apply_enabled() -> void:
	_languages.visible = not _loading_mode
	_play.visible = not _loading_mode
	_loading.visible = _loading_mode
	var google := _google_available and not _loading_mode
	_sign_in.visible = google
	_sign_up.visible = google
	_sign_in.disabled = _busy or not _google_available
	_sign_up.disabled = _busy or not _google_available
	_play.disabled = _busy
	_message.visible = true

## While Google or the server is answering: every button waits.
func set_busy() -> void:
	_busy = true
	_message.text = Loc.t("onboarding.working")
	_apply_enabled()

## A sign-in that did not work: the buttons are back, with the reason under them.
func show_error(detail: String) -> void:
	_busy = false
	_loading_mode = false
	_message.text = Loc.t("onboarding.failed", {"detail": detail})
	_apply_enabled()

## The player closed the Google picker: back to the choice, nothing to report.
func cancelled() -> void:
	_busy = false
	_message.text = ""
	_apply_enabled()

## A line under the loading text (the server cannot be reached yet); empty clears it.
func show_note(text: String) -> void:
	_message.text = text

func sign_in_button() -> Button:
	return _sign_in

func sign_up_button() -> Button:
	return _sign_up

func guest_button() -> Button:
	return _play

func message_text() -> String:
	return _message.text

func title_text() -> String:
	return _title.text

func tagline_text() -> String:
	return _tagline.text

func camp_shown() -> bool:
	return _camp.is_shown()

func loading_shown() -> bool:
	return _loading_mode
