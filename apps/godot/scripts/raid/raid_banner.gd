class_name RaidBanner
extends Button
## "Ash Legion raid in 24:10: 12 Infantry" over the tab bar from 30 minutes before a raid arrives (RaidModel). Informational.

var _box: StyleBoxFlat
var _icon := HudIcon.new("npc_patrol", 30.0)
var _label := UiKit.label("", UiKit.BODY, HudTheme.BUTTON_TEXT, true)

func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	focus_mode = Control.FOCUS_NONE
	visible = false
	_box = HudTheme.flat(Color("7a2218"), 14.0, HudTheme.BUTTON_INK, 2.0)
	var box := _box
	box.content_margin_left = HudTheme.px(10)
	box.content_margin_right = HudTheme.px(14)
	box.content_margin_top = HudTheme.px(3)
	box.content_margin_bottom = HudTheme.px(4)
	box.shadow_color = HudTheme.SHADOW
	box.shadow_size = roundi(HudTheme.px(4))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	row.add_child(_icon)
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
	_label.add_theme_constant_override("outline_size", roundi(HudTheme.px(2.6)))
	row.add_child(_label)
	add_child(row)
	row.position = Vector2(HudTheme.px(10), HudTheme.px(3))
	row.resized.connect(func() -> void: custom_minimum_size = row.get_combined_minimum_size() + Vector2(HudTheme.px(24), HudTheme.px(7)))

## Shows the countdown for the `raid` warning at `now_ms`, or hides the banner.
func show_for(raid: Dictionary, now_ms: int) -> void:
	show_line(RaidModel.banner_text(raid, now_ms))

## Shows any warning in the same dress; "" hides it. `calm` is one that has its answer already (an order given).
func show_line(line: String, calm := false) -> void:
	_box.bg_color = Color("3f4a26") if calm else Color("7a2218")
	visible = line != ""
	if line != _label.text:
		_label.text = line

func text_shown() -> String:
	return _label.text if visible else ""
