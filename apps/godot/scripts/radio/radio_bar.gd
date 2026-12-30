class_name RadioBar
extends PanelContainer
## The radio under the top bar: it crackles when something happens and says one line, letter by letter. A tap on the line goes there; the
## radio itself opens the log with everything else; the cross puts a line away.

signal answered(news: Dictionary)
signal log_requested
signal put_away(id: String)

const HEIGHT := 50.0
const LETTERS_PER_S := 38.0

var _radio := Button.new()
var _radio_icon := HudIcon.new("radio", 44.0)
var _more := UiKit.label("", 11.0, HudTheme.BUTTON_TEXT, true)
var _more_box := PanelContainer.new()
var _face := Picture.new()
var _icon := HudIcon.new("info", 32.0)
var _line := UiKit.label("", UiKit.BODY, HudTheme.BUTTON_TEXT, true)
var _detail := UiKit.label("", UiKit.SMALL, HudTheme.GOLD, true)
var _tap := Button.new()
var _away := Button.new()
var _box := HudTheme.flat(RadioModel.TONES["plain"], 14.0, Color("d6a24e"), 1.8)
var _news := {}
var _writing: Tween
var _shake: Tween

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	_box.shadow_color = HudTheme.SHADOW
	_box.shadow_size = roundi(HudTheme.px(3))
	_box.content_margin_left = HudTheme.px(4)
	_box.content_margin_right = HudTheme.px(4)
	_box.content_margin_top = 0.0
	_box.content_margin_bottom = 0.0
	add_theme_stylebox_override("panel", _box)
	custom_minimum_size.y = HudTheme.px(HEIGHT)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	add_child(row)
	_radio.focus_mode = Control.FOCUS_NONE
	_radio.custom_minimum_size = Vector2(48.0, HEIGHT) * HudTheme.SCALE
	_radio_icon.size = Vector2.ONE * HudTheme.px(44.0)
	_radio_icon.position = Vector2(HudTheme.px(3.0), HudTheme.px(HEIGHT - 44.0) * 0.5)
	_radio_icon.pivot_offset = _radio_icon.size * 0.5
	_radio.add_child(_radio_icon)
	_more_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := HudTheme.round_style(HudTheme.ALERT, HudTheme.TEXT, 18.0, 1.4)
	dot.content_margin_left = HudTheme.px(5)
	dot.content_margin_right = HudTheme.px(5)
	_more_box.add_theme_stylebox_override("panel", dot)
	_more_box.add_child(_more)
	_more_box.position = Vector2(HudTheme.px(-2.0), HudTheme.px(1.0))
	_radio.add_child(_more_box)
	_radio.pressed.connect(func() -> void: log_requested.emit())
	row.add_child(_radio)
	_face.custom_minimum_size = Vector2.ONE * HudTheme.px(40.0)
	_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_face.focus = Vector2(0.5, 0.22)
	_face.radius = 20.0
	_face.rim = HudTheme.RING
	row.add_child(_face)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -roundi(HudTheme.px(2)))
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.max_lines_visible = 2
	_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line.add_theme_constant_override("line_spacing", -roundi(HudTheme.px(3)))
	_detail.clip_text = true
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_line)
	words.add_child(_detail)
	row.add_child(words)
	# The sheets' own cross: the game's font has no other.
	_away.text = "×"
	_away.custom_minimum_size = Vector2(42.0, 44.0) * HudTheme.SCALE
	_away.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_away.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 7.0))
	_away.pressed.connect(func() -> void: put_away.emit(String(_news.get("id", ""))))
	row.add_child(_away)
	# The words take the tap: everything between the radio and the cross.
	_tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.add_child(_tap)
	_tap.top_level = false
	_tap.pressed.connect(func() -> void: answered.emit(_news))
	for b: Button in [_radio, _away, _tap]:
		b.focus_mode = Control.FOCUS_NONE
		for look in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	words.remove_child(_tap)
	add_child(_tap)
	move_child(_tap, 0)

## Shows `news` ({} for silence) and how many wait in all.
func show_news(news: Dictionary, waiting := 1) -> void:
	visible = not news.is_empty()
	if news.is_empty():
		_news = {}
		return
	var fresh: bool = String(_news.get("id", "")) != String(news["id"])
	_news = news
	_box.bg_color = Color(RadioModel.TONES[news["tone"]], 0.96)
	_more_box.visible = waiting > 1
	_more.text = Fmt.amount(Fmt.lang(), waiting)
	_away.visible = not news["stays"]
	_detail.text = news["detail"]
	_detail.visible = String(news["detail"]) != ""
	# One line over a detail, or two on their own.
	_line.autowrap_mode = TextServer.AUTOWRAP_OFF if _detail.visible else TextServer.AUTOWRAP_WORD_SMART
	_line.clip_text = _detail.visible
	_line.max_lines_visible = -1 if _detail.visible else 2
	_line.text = news["line"]
	_face.visible = String(news["face"]) != ""
	_icon.visible = not _face.visible
	if _face.visible:
		_face.texture = Picture.texture_of("people/" + String(news["face"]))
		_face.queue_redraw()
	else:
		_icon.set_icon(news["icon"])
	if fresh:
		_say()

## The line comes in as it is spoken, and the radio shakes.
func _say() -> void:
	if _writing != null:
		_writing.kill()
	if _shake != null:
		_shake.kill()
	_radio_icon.rotation = 0.0
	if not is_inside_tree():
		_line.visible_ratio = 1.0
		return
	_line.visible_ratio = 0.0
	_writing = create_tween()
	_writing.tween_property(_line, "visible_ratio", 1.0, clampf(_line.text.length() / LETTERS_PER_S, 0.2, 1.4))
	_shake = create_tween()
	for i in 7:
		_shake.tween_property(_radio_icon, "rotation", (0.09 if i % 2 == 0 else -0.09) * (1.0 - i / 8.0), 0.06)
	_shake.tween_property(_radio_icon, "rotation", 0.0, 0.06)
	GameSound.play("radio")

func shown() -> Dictionary:
	return _news if visible else {}
