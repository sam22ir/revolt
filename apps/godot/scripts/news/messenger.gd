class_name Messenger
extends Control
## The messenger in the corner under the top bar: a small portrait of the one who carries the letters, with how many wait. Something that
## matters now unrolls a slip of paper beside the portrait, once, for a few seconds; everything else only counts. An army on its way hangs
## its countdown under the portrait until it has come. It never covers the map or the camp, and it makes no sound of its own.

signal opened
signal answered(news: Dictionary)

const SIZE := 42.0
const SLIP := 232.0
const SLIP_S := 4.2

var _button := Button.new()
var _face := Picture.new()
var _count := UiKit.label("", 11.0, HudTheme.BUTTON_TEXT, true)
var _count_box := PanelContainer.new()
var _slip := PanelContainer.new()
var _slip_icon := HudIcon.new("info", 26.0)
var _slip_line := UiKit.label("", UiKit.SMALL + 1.0, Paper.INK, true, true)
var _slip_tap := Button.new()
var _alarm := Button.new()
var _alarm_time := UiKit.label("", UiKit.SMALL, HudTheme.BUTTON_TEXT, true)
var _shown := {}
## The land whose messenger the portrait shows.
var _whose := "-"
var _danger := {}
var _move: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	_slip.visible = false
	_slip.mouse_filter = Control.MOUSE_FILTER_STOP
	_slip.clip_contents = true
	var paper := HudTheme.flat(NewsModel.PAPER, 9.0, Color(Paper.INK, 0.55), 1.2)
	paper.shadow_color = HudTheme.SHADOW
	paper.shadow_size = roundi(HudTheme.px(2))
	for side in ["left", "right"]:
		paper.set("content_margin_" + side, HudTheme.px(11))
	for side in ["top", "bottom"]:
		paper.set("content_margin_" + side, HudTheme.px(6))
	_slip.add_theme_stylebox_override("panel", paper)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(7)))
	_slip_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_slip_icon)
	_slip_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slip_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slip_line.max_lines_visible = 2
	row.add_child(_slip_line)
	_slip.add_child(row)
	_slip.add_child(_slip_tap)
	add_child(_slip)
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.focus = Vector2(0.5, 0.22)
	_face.radius = SIZE * 0.5
	_face.rim = HudTheme.RING
	_button.add_child(_face)
	add_child(_button)
	var dot := HudTheme.round_style(HudTheme.ALERT, HudTheme.TEXT, 18.0, 1.4)
	dot.content_margin_left = HudTheme.px(5)
	dot.content_margin_right = HudTheme.px(5)
	_count_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_box.add_theme_stylebox_override("panel", dot)
	_count_box.add_child(_count)
	add_child(_count_box)
	var plate := HudTheme.flat(NewsModel.TONES["danger"], 9.0, HudTheme.RING, 1.2)
	for look in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_alarm.add_theme_stylebox_override(look, plate)
		_button.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		_slip_tap.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	_alarm_time.set_anchors_preset(Control.PRESET_FULL_RECT)
	_alarm_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alarm_time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_alarm.add_child(_alarm_time)
	_alarm.visible = false
	add_child(_alarm)
	for b: Button in [_button, _slip_tap, _alarm]:
		b.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(func() -> void:
		fold()
		opened.emit())
	_slip_tap.pressed.connect(func() -> void:
		var n := _shown
		fold()
		answered.emit(n))
	_alarm.pressed.connect(func() -> void: answered.emit(_danger))

## Whose portrait: the messenger of the player's own land.
func show_face() -> void:
	_face.texture = Picture.texture_of("people/rabah")
	_face.queue_redraw()

## Where the portrait goes: `corner` is the reading end's corner under the top bar, `rtl` puts it at the left.
func place(top: float, wide: float, rtl: bool) -> void:
	var side := HudTheme.px(MapTools.GAP)
	var s := Vector2.ONE * HudTheme.px(SIZE)
	size = s
	position = Vector2(side if rtl else wide - side - s.x, top + side * 0.6)
	_button.size = s
	_layout()

func _rtl() -> bool:
	return is_layout_rtl()

func _layout() -> void:
	var s := size
	var c := _count_box.get_combined_minimum_size()
	_count_box.size = c
	_count_box.position = Vector2(-c.x * 0.35 if not _rtl() else s.x - c.x * 0.65, -c.y * 0.25)
	_alarm.size = Vector2(s.x + HudTheme.px(12), HudTheme.px(20))
	_alarm.position = Vector2((s.x - _alarm.size.x) * 0.5, s.y + HudTheme.px(2))
	var w := HudTheme.px(SLIP)
	_slip.size = Vector2(w, 0.0)
	_slip.size.y = _slip.get_combined_minimum_size().y
	_slip.position = Vector2(-w - HudTheme.px(5) if not _rtl() else s.x + HudTheme.px(5), (s.y - _slip.size.y) * 0.5)
	_slip.pivot_offset = Vector2(w if not _rtl() else 0.0, _slip.size.y * 0.5)

## How many pieces wait, and the army that is on its way ({} for none; `left` in ms).
func show_state(waiting: int, danger: Dictionary, left: float) -> void:
	if _whose != Loc.background_id:
		_whose = Loc.background_id
		show_face()
	_count_box.visible = waiting > 0
	var text := Fmt.amount(Fmt.lang(), waiting)
	_danger = danger
	_alarm.visible = not danger.is_empty()
	if _alarm.visible:
		_alarm_time.text = SignModel.short_time(left)
	if _count.text != text:
		_count.text = text
		_layout.call_deferred()

## Unrolls the slip for `news`, once.
func unroll(news: Dictionary) -> void:
	_shown = news
	_slip_icon.set_icon(news["icon"])
	_slip_line.text = news["line"]
	_slip_line.add_theme_color_override("font_color", NewsModel.INKS[news["tone"]])
	_layout()
	_slip.visible = true
	if _move != null:
		_move.kill()
	_slip.scale = Vector2(0.04, 1.0)
	_slip.modulate.a = 0.0
	_move = create_tween()
	_move.tween_property(_slip, "modulate:a", 1.0, 0.10)
	_move.parallel().tween_property(_slip, "scale:x", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_move.tween_interval(SLIP_S)
	_move.tween_property(_slip, "scale:x", 0.04, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_move.parallel().tween_property(_slip, "modulate:a", 0.0, 0.22)
	_move.tween_callback(fold)

func fold() -> void:
	if _move != null:
		_move.kill()
	_slip.visible = false
	_shown = {}

func is_unrolled() -> bool:
	return _slip.visible
