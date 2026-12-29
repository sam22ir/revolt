class_name PlayerChip
extends Button
## The player at the start edge of the top bar: the portrait in a brass medallion that hangs from the beam, the level on its knot, the name on
## a red ribbon beside it and the power under that. Tapping it opens Settings; the medallion squeezes a little under the finger.

const FRAME: Texture2D = preload("res://art/bar/medallion.webp")
const RIBBON: Texture2D = preload("res://art/bar/ribbon.webp")
## Mockup px.
const WIDTH := 166.0
const HEIGHT := 84.0
const ROUND := 72.0
## The hollow of the frame, as shares of its picture: its middle and how wide it is.
const HOLLOW := Vector2(0.5, 0.52)
const HOLLOW_WIDE := 0.72
const NAME_X := 64.0
const NAME_WIDE := 101.0
const NAME_Y := 41.0
const NAME_HIGH := 23.0
const POWER_Y := 64.0
const BADGE := 21.0

var _level := UiKit.label("", UiKit.SMALL, HudTheme.ON_GOLD, true)
var _name := UiKit.label("", UiKit.BODY, HudTheme.BUTTON_TEXT, true)
var _power := UiKit.label("", UiKit.SMALL + 1.0, HudTheme.BUTTON_TEXT, true)
var _medal := Control.new()
var _face := HudIcon.new("avatar", 50.0)
var _sword := HudIcon.new("power", 19.0)
var _badge := Panel.new()

func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	custom_minimum_size = Vector2(WIDTH, HEIGHT) * HudTheme.SCALE
	size = custom_minimum_size
	var high := ROUND * FRAME.get_height() / FRAME.get_width()
	_medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medal.size = Vector2(ROUND, high) * HudTheme.SCALE
	_medal.pivot_offset = Vector2(_medal.size.x * 0.5, 0.0)
	_medal.draw.connect(_draw_back)
	_face.size = Vector2.ONE * HudTheme.px(50.0)
	_face.position = _medal.size * HOLLOW - _face.size * 0.5 + Vector2(0.0, HudTheme.px(1.0))
	_medal.add_child(_face)
	var frame := TextureRect.new()
	frame.texture = FRAME
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size = _medal.size
	_medal.add_child(frame)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_stylebox_override("panel", HudTheme.round_style(HudTheme.GOLD, HudTheme.BUTTON_INK, BADGE, 2.0))
	_badge.size = Vector2.ONE * HudTheme.px(BADGE)
	_badge.position = Vector2((_medal.size.x - _badge.size.x) * 0.5, _medal.size.y - _badge.size.y - HudTheme.px(1.0))
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.set_anchors_preset(Control.PRESET_FULL_RECT)
	_badge.add_child(_level)
	_medal.add_child(_badge)
	for l: Label in [_name, _power]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
		l.add_theme_constant_override("outline_size", roundi(HudTheme.px(2.8)))
		add_child(l)
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_sword)
	add_child(_medal)
	button_down.connect(_press.bind(true))
	button_up.connect(_press.bind(false))
	_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_LAYOUT_DIRECTION_CHANGED and _medal != null:
		_layout.call_deferred()

func _at(x: float, width: float) -> float:
	return HudTheme.px(WIDTH - x) - width if is_layout_rtl() else HudTheme.px(x)

func _layout() -> void:
	_medal.position = Vector2(_at(1.0, _medal.size.x), HudTheme.px(2.0))
	_name.size = Vector2(HudTheme.px(NAME_WIDE - 26.0), HudTheme.px(NAME_HIGH))
	_name.position = Vector2(_at(NAME_X + 11.0, _name.size.x), HudTheme.px(NAME_Y - 0.5))
	_sword.size = Vector2.ONE * HudTheme.px(19.0)
	_sword.position = Vector2(_at(NAME_X + 9.0, _sword.size.x), HudTheme.px(POWER_Y - 0.5))
	_power.size = Vector2(HudTheme.px(56.0), HudTheme.px(19.0))
	_power.position = Vector2(_at(NAME_X + 31.0, _power.size.x), HudTheme.px(POWER_Y - 0.5))
	queue_redraw()

## The ribbon behind the name and a dark plate behind the power, under the medallion's edge.
func _draw() -> void:
	var rtl := is_layout_rtl()
	var wide := HudTheme.px(NAME_WIDE)
	var x := _at(NAME_X, wide)
	var plate := HudTheme.flat(Color(0.07, 0.04, 0.02, 0.72), 9.0)
	draw_style_box(plate, Rect2(_at(NAME_X, HudTheme.px(72.0)), HudTheme.px(POWER_Y - 1.0), HudTheme.px(72.0), HudTheme.px(18.0)))
	if rtl:
		draw_set_transform(Vector2(x + wide, 0.0), 0.0, Vector2(-1.0, 1.0))
		x = 0.0
	draw_texture_rect(RIBBON, Rect2(x, HudTheme.px(NAME_Y - 2.0), wide, HudTheme.px(NAME_HIGH + 4.0)), false)
	draw_set_transform(Vector2.ZERO)

func _draw_back() -> void:
	var c := _medal.size * HOLLOW
	var r := _medal.size.x * HOLLOW_WIDE * 0.5 + 6.0
	_medal.draw_circle(c, r, HudTheme.BUTTON_INK, true, -1.0, true)
	_medal.draw_circle(c, r - 3.0, HudTheme.TERRACOTTA, true, -1.0, true)

func _press(down: bool) -> void:
	if is_inside_tree():
		create_tween().tween_property(_medal, "scale", Vector2.ONE * (0.94 if down else 1.0), 0.1)

func set_values(level: int, power: int) -> void:
	var lang := Fmt.lang()
	_level.text = Fmt.amount(lang, level)
	_power.text = Fmt.amount(lang, power)

## The player's name in the chip (PlayerNameModel.display): their chosen name, or their random tag (#BAF466) until they pick one.
func set_tag(tag: String) -> void:
	_name.text = tag
	_name.text_direction = Control.TEXT_DIRECTION_AUTO

func level_text() -> String:
	return _level.text

func power_text() -> String:
	return _power.text

func name_text() -> String:
	return _name.text
