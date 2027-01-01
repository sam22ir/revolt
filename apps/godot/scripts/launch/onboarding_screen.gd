class_name OnboardingScreen
extends Control
## The launch screen, up from the first moment of every start (start.gd) until the camp stands: the cinematic camp at dawn (TitleBackdrop)
## behind the game's mark (TitleMark), and under it one of three things: the wait (a bar, what is being done, a tip), the choice of a new
## player (Play, or Continue with Google when this build can, and the language), or what is wrong and a button to try again. It only shows
## and forwards taps; main.gd talks to Google and the server.

signal google_pressed
signal guest_pressed
## A language was tapped, before the first word of the game is read or heard.
signal language_selected(lang: String)
## "Try now" under a trouble: the next try need not wait.
signal retry_pressed

const LAYER := "Launch"
const WIDE := 290.0
const PLAY_H := 58.0
const GOOGLE_H := 50.0
## The seconds each part takes to come in after the screen opens.
const HEAD_AT := 0.1
const HEAD_S := 0.6
const FOOT_S := 0.35
const DISSOLVE_S := 0.5
## Under this height (in the kit's points) the mark is drawn small.
const SHORT := 760.0
const TIPS := 7
const TIP_S := 5.0
const CREAM := Color("f6e8c8")
const INK := Color("2a190d")

var _camp := TitleBackdrop.new()
var _mark := TitleMark.new()
var _foot := VBoxContainer.new()
var _wait := VBoxContainer.new()
var _bar := UiKit.progress_bar()
var _doing := UiKit.label("", UiKit.BODY + 1.0, CREAM, true, true)
var _tip := UiKit.label("", UiKit.BODY, CREAM, false, true)
var _trouble := PanelContainer.new()
var _trouble_icon := HudIcon.new("offline", 40.0)
var _trouble_title := UiKit.label("", UiKit.BIG, CREAM, true, true)
var _trouble_text := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _retry := Button.new()
var _choice := VBoxContainer.new()
var _play := Button.new()
var _google := Button.new()
var _google_note := UiKit.label("", UiKit.SMALL + 1.0, CREAM, false, true)
var _message := PanelContainer.new()
var _message_label := UiKit.label("", UiKit.BODY, CREAM, false, true)
var _languages := HBoxContainer.new()
var _version := UiKit.label("", UiKit.SMALL, CREAM)
var _code := UiKit.label("", UiKit.SMALL, CREAM)
var _google_available := false
var _busy := false
var _loading_mode := true
var _in_trouble := false
var _stage := ""
var _value := 0.0
var _tip_at := 0
var _tip_left := TIP_S
var _shown_once := false

## The launch screen's layer, above everything, with the screen in it.
static func make_layer() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = LAYER
	layer.layer = 100
	var screen := OnboardingScreen.new()
	screen.name = "Screen"
	screen.theme = HudTheme.build()
	layer.add_child(screen)
	return layer

static func of_layer(layer: CanvasLayer) -> OnboardingScreen:
	return layer.get_node("Screen")

## The layer start.gd (or the scene before a restart) left standing, or null. Whoever listened to it before is gone.
static func waiting(tree: SceneTree) -> CanvasLayer:
	var layer := tree.root.get_node_or_null(LAYER) as CanvasLayer
	if layer == null or layer.is_queued_for_deletion():
		return null
	var screen := of_layer(layer)
	for s: Signal in [screen.google_pressed, screen.guest_pressed, screen.language_selected, screen.retry_pressed]:
		for c: Dictionary in s.get_connections():
			s.disconnect(c["callable"])
	return layer

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_child(_camp)
	add_child(_scrim(true))
	add_child(_scrim(false))
	_mark.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_mark.offset_top = HudTheme.px(30)
	add_child(_mark)
	_build_foot()
	_build_corners()
	_tip_at = randi() % TIPS
	resized.connect(_fit)
	_play.pressed.connect(func() -> void: guest_pressed.emit())
	_google.pressed.connect(func() -> void: google_pressed.emit())
	_retry.pressed.connect(func() -> void:
		_retry.disabled = true
		retry_pressed.emit())
	refresh()

func _fit() -> void:
	_mark.fit(size.y < HudTheme.px(SHORT))

## A soft dark band over the camp, so the title (top) and the buttons (bottom) read on any part of it.
func _scrim(top: bool) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.06, 0.03, 0.01, 0.6 if top else 0.0))
	gradient.set_color(1, Color(0.06, 0.03, 0.01, 0.0 if top else 0.88))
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
	r.anchor_top = 0.0 if top else 0.5
	r.anchor_bottom = 0.45 if top else 1.0
	return r

func _build_foot() -> void:
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_foot.offset_left = HudTheme.px(24)
	_foot.offset_right = -HudTheme.px(24)
	_foot.offset_bottom = -HudTheme.px(40)
	_foot.offset_top = _foot.offset_bottom
	add_child(_foot)
	for l: Label in [_doing, _tip, _google_note, _message_label, _trouble_title, _trouble_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [_doing, _tip, _google_note]:
		_outline(l)
	_build_wait()
	_build_trouble()
	_build_choice()
	for part: VBoxContainer in [_wait, _choice]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.custom_minimum_size.x = HudTheme.px(WIDE)
	for part: Control in [_wait, _trouble, _choice]:
		part.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_foot.add_child(part)

func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(INK, 0.9))
	l.add_theme_constant_override("outline_size", roundi(HudTheme.px(3)))

func _build_wait() -> void:
	_wait.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.custom_minimum_size.y = HudTheme.px(14)
	# Two lines are kept for the tip, so the bar does not jump when a longer one comes.
	_tip.custom_minimum_size.y = HudTheme.px(44)
	_tip.modulate.a = 0.85
	_wait.add_child(_doing)
	_wait.add_child(_bar)
	_wait.add_child(_tip)

func _build_trouble() -> void:
	_trouble.custom_minimum_size.x = HudTheme.px(WIDE + 24.0)
	_trouble.add_theme_stylebox_override("panel", HudTheme.sheet(20.0, 18.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	_trouble_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_trouble_icon)
	box.add_child(_trouble_title)
	box.add_child(_trouble_text)
	_button(_retry, "green", GOOGLE_H)
	box.add_child(_retry)
	_trouble.add_child(box)

func _build_choice() -> void:
	_choice.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	_message.add_theme_stylebox_override("panel", HudTheme.flat(Color(0.06, 0.03, 0.01, 0.78), 12.0))
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, roundi(HudTheme.px(10)))
	pad.add_child(_message_label)
	_message.add_child(pad)
	_button(_play, "green", PLAY_H)
	_play.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BIG + 5.0))
	_button(_google, "wood", GOOGLE_H)
	_build_languages()
	_choice.add_child(_message)
	_choice.add_child(_play)
	_choice.add_child(_google)
	_choice.add_child(_google_note)
	_choice.add_child(_spacer(4.0))
	_choice.add_child(_languages)

func _button(b: Button, kind: String, height: float) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = HudTheme.px(height)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BIG))
	b.add_theme_font_override("font", load(UiKit.BOLD))
	HudTheme.dress(b, kind)

## The languages, each in its own words, the current one lit: a phone set to one language may belong to someone who plays in another.
func _build_languages() -> void:
	_languages.alignment = BoxContainer.ALIGNMENT_CENTER
	_languages.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_languages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# They stand still when the language, and with it the direction, changes.
	_languages.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var group := ButtonGroup.new()
	for lang: String in LanguageSetting.LANGS:
		var b := Button.new()
		b.name = "Lang_" + lang
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(HudTheme.px(88), HudTheme.px(UiKit.TAP))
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

## The version, and the code of a trouble, in the two bottom corners: what a player can read out in a report.
func _build_corners() -> void:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_left = HudTheme.px(18)
	row.offset_right = -HudTheme.px(18)
	row.offset_bottom = -HudTheme.px(12)
	row.offset_top = row.offset_bottom
	_version.text = "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	_version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for l: Label in [_version, _code]:
		l.modulate.a = 0.55
		row.add_child(l)
	add_child(row)

func language_button(lang: String) -> Button:
	return _languages.get_node("Lang_" + lang)

func _spacer(height: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size.y = HudTheme.px(height)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

## Opens the choice (a new install, or a start after signing out). `google_available` is whether this build can sign in with Google at all.
## `notice` is said over the buttons (why a player who had a camp here is asked again).
func open(google_available: bool, notice := "") -> void:
	_google_available = google_available
	_busy = false
	_loading_mode = false
	_in_trouble = false
	_say(notice)
	_come_in()

## Opens the wait: the bar, then the base.
func open_loading() -> void:
	_loading_mode = true
	_come_in()

## The player chose: the choice gives way to the wait, on the same screen.
func show_loading() -> void:
	_loading_mode = true
	_busy = false
	_say("")
	_change_foot()

## What the game is doing now (LaunchProgress.STAGES). An earlier stage than the one reached changes nothing.
func set_stage(stage: String) -> void:
	if LaunchProgress.is_later(stage, _stage):
		_stage = stage
		_doing.text = _doing_text()

func stage() -> String:
	return _stage

func progress() -> float:
	return _value

func close() -> void:
	visible = false
	_camp.set_shown(false)
	set_process(false)

## Fades the whole screen away over the base, which is built under it, then closes. Returns when it is gone.
func dissolve() -> void:
	if not visible:
		return
	set_stage("done")
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, DISSOLVE_S).set_delay(0.12)
	await t.finished
	close()

## The picture is there from the first frame, then the mark and what is under it come in. When the screen is up already, only its foot changes.
func _come_in() -> void:
	visible = true
	set_process(true)
	if _stage == "":
		set_stage("game")
	_camp.start()
	_camp.set_shown(true)
	if _shown_once:
		_change_foot()
		return
	_shown_once = true
	refresh()
	modulate.a = 1.0
	for part: Control in [_mark, _foot]:
		part.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(_mark, "modulate:a", 1.0, HEAD_S).set_delay(HEAD_AT)
	t.tween_property(_foot, "modulate:a", 1.0, FOOT_S).set_delay(HEAD_AT + 0.2)

func _change_foot() -> void:
	refresh()
	_foot.modulate.a = 0.0
	create_tween().tween_property(_foot, "modulate:a", 1.0, FOOT_S)
	_mark.modulate.a = 1.0

func _process(delta: float) -> void:
	_value = LaunchProgress.step(_value, _stage, delta)
	_bar.value = _value
	if not _loading_mode or _in_trouble:
		return
	_tip_left -= delta
	_tip.modulate.a = 0.85 * clampf(minf(_tip_left, TIP_S - _tip_left) / 0.35, 0.0, 1.0)
	if _tip_left <= 0.0:
		_tip_left = TIP_S
		_tip_at = (_tip_at + 1) % TIPS
		_tip.text = _tip_text()

func _tip_text() -> String:
	return Loc.t("launch.tip.%d" % (_tip_at + 1))

func _doing_text() -> String:
	return Loc.t("launch.doing." + ("camp" if _stage == "done" else _stage)) if _stage != "" else ""

func refresh() -> void:
	_mark.set_words(Loc.t("app.title"), Loc.t("launch.tagline"))
	_play.text = Loc.t("launch.play")
	_google.text = Loc.t("launch.working") if _busy else Loc.t("launch.google")
	_google_note.text = Loc.t("launch.googleNote")
	_retry.text = Loc.t("launch.retry")
	_doing.text = _doing_text()
	_tip.text = _tip_text()
	for lang: String in LanguageSetting.LANGS:
		language_button(lang).text = Loc.t("language." + lang)
		language_button(lang).set_pressed_no_signal(lang == Fmt.lang())
	_apply_enabled()

func _apply_enabled() -> void:
	_wait.visible = _loading_mode and not _in_trouble
	_trouble.visible = _in_trouble
	_choice.visible = not _loading_mode and not _in_trouble
	_code.visible = _in_trouble or _message.visible
	_google.visible = _google_available
	_google_note.visible = _google_available
	_google.disabled = _busy
	_play.disabled = _busy
	for b: Button in _languages.get_children():
		b.disabled = _busy

## While Google or the server is answering: every button waits.
func set_busy() -> void:
	_busy = true
	_say("")
	refresh()

func _say(text: String) -> void:
	_message_label.text = text
	_message.visible = text != ""
	_code.text = ""

## A sign-in that did not work: the buttons are back, with the reason over them. `detail` is for a report.
func show_error(detail: String) -> void:
	_busy = false
	_loading_mode = false
	_say(Loc.t(LaunchTrouble.sign_in_key(detail)))
	_code.text = detail.left(40)
	refresh()

## The player closed the Google picker: back to the choice, nothing to report.
func cancelled() -> void:
	_busy = false
	_say("")
	refresh()

## The game cannot start for now: what is wrong, and a button that tries at once. `failure` is Api.last_failure. While a sign-in is on its way
## the choice stays and only says it.
func show_trouble(failure: Dictionary) -> void:
	var what := LaunchTrouble.kind(int(failure.get("status", 0)))
	_code.text = LaunchTrouble.code(failure)
	if not _loading_mode:
		_message_label.text = Loc.t("launch.trouble.%s.text" % what)
		_message.visible = true
		_apply_enabled()
		return
	_trouble_icon.set_icon("offline" if what == "offline" else "hourglass")
	_trouble_title.text = Loc.t("launch.trouble.%s.title" % what)
	_trouble_text.text = Loc.t("launch.trouble.%s.text" % what)
	_retry.disabled = false
	if not _in_trouble:
		_in_trouble = true
		_change_foot()

func clear_trouble() -> void:
	if _in_trouble:
		_in_trouble = false
		_change_foot()

func in_trouble() -> bool:
	return _in_trouble

func google_button() -> Button:
	return _google

func guest_button() -> Button:
	return _play

func retry_button() -> Button:
	return _retry

func message_text() -> String:
	return _message_label.text

func trouble_text() -> String:
	return _trouble_title.text

func title_text() -> String:
	return _mark.name_text()

func tagline_text() -> String:
	return _mark.tagline_text()

func camp_shown() -> bool:
	return _camp.is_shown()

func loading_shown() -> bool:
	return _loading_mode
