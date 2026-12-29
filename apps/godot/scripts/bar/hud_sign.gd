class_name HudSign
extends Control
## A small wooden sign on two ropes under the top bar's beam (SignModel): a picture, a word or the time left, and a line that fills as the
## work goes. An idle one is lit and swings now and then, to be noticed; a locked one is dark. The whole sign takes the tap.

signal pressed(id: String)

const BOARD: Texture2D = preload("res://art/bar/sign.webp")
## Mockup px. The picture is 260 x 275 with its ropes; the board itself starts BOARD_TOP down.
const WIDTH := 50.0
const HEIGHT := 57.0
const BOARD_TOP := 0.2
const FONTS: Array[float] = [12.0, 11.0, 10.0]
const PLAIN := Color(0.72, 0.68, 0.66)
const LIT := Color(0.98, 0.92, 0.84)
const DARK := Color(0.5, 0.48, 0.48)
const FILL := Color("9cc24a")
const HELP := Color("6fb4e0")

var id := ""
var state := ""
var _icon: HudIcon
var _word := UiKit.label("", FONTS[0], HudTheme.BUTTON_TEXT, true)
var _count := UiKit.label("", 11.0, HudTheme.BUTTON_TEXT, true)
var _fraction := 0.0
var _swing: Tween
var _tap := Button.new()

func _init(id_: String, icon_name: String) -> void:
	id = id_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(WIDTH, HEIGHT) * HudTheme.SCALE
	custom_minimum_size = size
	# It swings about the beam.
	pivot_offset = Vector2(size.x * 0.5, 0.0)
	_icon = HudIcon.new(icon_name, 27.0)
	_icon.size = Vector2.ONE * HudTheme.px(27.0)
	_icon.position = Vector2((size.x - _icon.size.x) * 0.5, HudTheme.px(10.5))
	_icon.pivot_offset = _icon.size * 0.5
	add_child(_icon)
	for l: Label in [_word, _count]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
		l.add_theme_constant_override("outline_size", roundi(HudTheme.px(2.6)))
		add_child(l)
	_word.clip_text = true
	_word.position = Vector2(HudTheme.px(3.0), HudTheme.px(34.8))
	_word.size = Vector2(size.x - HudTheme.px(6.0), HudTheme.px(13.0))
	_count.position = Vector2(size.x * 0.58, HudTheme.px(9.0))
	_tap.focus_mode = Control.FOCUS_NONE
	_tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	for look in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_tap.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	_tap.pressed.connect(func() -> void: pressed.emit(id))
	_tap.button_down.connect(_press.bind(true))
	_tap.button_up.connect(_press.bind(false))
	add_child(_tap)

func _draw() -> void:
	draw_texture_rect(BOARD, Rect2(Vector2.ZERO, size), false, {"idle": LIT, "locked": DARK}.get(state, PLAIN))
	if state != "busy" and state != "help":
		return
	# The work done, along the board's foot, from the reading start.
	var line := Rect2(HudTheme.px(7.0), size.y - HudTheme.px(7.6), size.x - HudTheme.px(14.0), HudTheme.px(2.6))
	draw_rect(line.grow(HudTheme.px(0.7)), Color(0.07, 0.04, 0.02, 0.85))
	var wide := line.size.x * _fraction
	draw_rect(Rect2(line.end.x - wide if is_layout_rtl() else line.position.x, line.position.y, wide, line.size.y), HELP if state == "help" else FILL)

func _press(down: bool) -> void:
	if is_inside_tree():
		create_tween().tween_property(_icon, "scale", Vector2.ONE * (0.84 if down else 1.0), 0.1)

## Takes one of SignModel.signs.
func show_sign(s: Dictionary) -> void:
	var text := SignModel.text(s)
	var changed := state != String(s["state"])
	if changed:
		state = s["state"]
		_icon.set_icon("alliance" if state == "help" else String(s["icon"]))
		_icon.set_dimmed(state == "locked")
		_word.add_theme_color_override("font_color", {"idle": HudTheme.GOLD, "locked": HudTheme.TEXT_SECOND}.get(state, HudTheme.BUTTON_TEXT))
		_start_swing()
	_count.text = Fmt.amount(Fmt.lang(), s["count"]) if int(s["count"]) > 1 else ""
	if text != _word.text:
		_word.text = text
		_fit()
	if changed or absf(float(s["fraction"]) - _fraction) > 0.004:
		_fraction = s["fraction"]
		queue_redraw()

func _fit() -> void:
	var font := _word.get_theme_font("font")
	for size_px in FONTS:
		var px := HudTheme.font(size_px)
		if size_px == FONTS[-1] or font.get_string_size(_word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= _word.size.x:
			_word.add_theme_font_size_override("font_size", px)
			return

## Idle hands: the sign swings a little every few seconds.
func _start_swing() -> void:
	if _swing != null:
		_swing.kill()
		_swing = null
	rotation = 0.0
	if state != "idle" or not is_inside_tree():
		return
	_swing = create_tween().set_loops()
	_swing.tween_interval(2.6 + float(SignModel.IDS.find(id)) * 0.7)
	for step: Array in [[0.07, 0.22], [-0.055, 0.34], [0.03, 0.3], [0.0, 0.26]]:
		_swing.tween_property(self, "rotation", step[0], step[1]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _ready() -> void:
	_start_swing()

func word() -> String:
	return _word.text

func button() -> Button:
	return _tap
