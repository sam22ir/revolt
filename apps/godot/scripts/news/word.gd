class_name Word
extends PanelContainer
## A short word about what the player just did ("They are on their way", "Bring everyone home first"), low over the bottom bar. It takes no
## tap, says nothing aloud and goes by itself.

const STAYS_S := 2.6

var _line := UiKit.label("", UiKit.BODY, HudTheme.BUTTON_TEXT, true, true)
var _move: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	var box := HudTheme.flat(Color(0.13, 0.09, 0.06, 0.90), 16.0, Color(HudTheme.RING, 0.5), 1.0)
	for side in ["left", "right"]:
		box.set("content_margin_" + side, HudTheme.px(15))
	for side in ["top", "bottom"]:
		box.set("content_margin_" + side, HudTheme.px(7))
	add_theme_stylebox_override("panel", box)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)

func say(text: String) -> void:
	_line.text = text
	# As wide as its words, up to most of the screen; longer ones wrap.
	var font := _line.get_theme_font("font")
	var room := HudTheme.px(290)
	_line.custom_minimum_size.x = minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _line.get_theme_font_size("font_size")).x + 4.0, room)
	visible = true
	offset_top = offset_bottom
	reset_size.call_deferred()
	if _move != null:
		_move.kill()
	if not is_inside_tree():
		return
	modulate.a = 0.0
	_move = create_tween()
	_move.tween_property(self, "modulate:a", 1.0, 0.14)
	_move.tween_interval(STAYS_S)
	_move.tween_property(self, "modulate:a", 0.0, 0.3)
	_move.tween_callback(func() -> void: visible = false)
