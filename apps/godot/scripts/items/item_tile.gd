class_name ItemTile
extends Button
## One item of the bag as a tile: its kind's colour and picture, the time it takes off on a dark foot, and how many in the corner. It can be
## pressed (`tapped`) or only be looked at.

signal tapped(id: String)

var id := ""
var _count := UiKit.label("", UiKit.SMALL, HudTheme.TEXT, true)
var _count_box := PanelContainer.new()
var _picked := UiKit.label("", UiKit.BODY, Color.WHITE, true)
var _picked_box := PanelContainer.new()
var _side := 62.0

func _init(item := "any_5", count := -1, side := 62.0, live := false) -> void:
	id = item
	_side = side
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS if live else Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * HudTheme.px(side)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var c: Color = ItemModel.COLORS[ItemModel.kind(item)]
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var box := HudTheme.flat(c.darkened(0.12) if state.contains("pressed") else c, side * 0.17, c.lightened(0.42), 2.0)
		box.shadow_color = Color(0, 0, 0, 0.35)
		box.shadow_size = roundi(HudTheme.px(2))
		add_theme_stylebox_override(state, box)
	var shine := Panel.new()
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(HudTheme.px(3)))
	shine.anchor_bottom = 0.42
	shine.offset_bottom = 0.0
	shine.add_theme_stylebox_override("panel", HudTheme.flat(Color(1, 1, 1, 0.16), side * 0.12))
	add_child(shine)
	var icon_ := HudIcon.new(ItemModel.icon(item), side * 0.56)
	icon_.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	icon_.offset_left = -HudTheme.px(side * 0.28)
	icon_.offset_right = HudTheme.px(side * 0.28)
	icon_.offset_top = HudTheme.px(side * 0.09)
	icon_.offset_bottom = HudTheme.px(side * 0.65)
	add_child(icon_)
	# A plain panel, not a container: the letters' line is taller than the foot, and must not stretch it over the picture.
	var foot := Panel.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -HudTheme.px(side * 0.33)
	foot.offset_left = HudTheme.px(2.0)
	foot.offset_right = -HudTheme.px(2.0)
	foot.offset_bottom = -HudTheme.px(2.0)
	foot.add_theme_stylebox_override("panel", HudTheme.flat(Color(0.10, 0.07, 0.04, 0.82), side * 0.12))
	var time := UiKit.label(ItemModel.time_text(item), side * 0.21, Color("fff3d2"), true)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	time.grow_horizontal = Control.GROW_DIRECTION_BOTH
	time.grow_vertical = Control.GROW_DIRECTION_BOTH
	foot.add_child(time)
	add_child(foot)
	_count.add_theme_font_size_override("font_size", HudTheme.font(clampf(side * 0.2, 9.0, 13.0)))
	_corner(_count_box, _count, Color(0.10, 0.07, 0.04, 0.88), Control.PRESET_TOP_RIGHT)
	_corner(_picked_box, _picked, Color("4f7d2c"), Control.PRESET_TOP_LEFT)
	set_count(count)
	set_picked(0)
	pressed.connect(func() -> void: tapped.emit(id))

func _corner(box: PanelContainer, label: Label, fill: Color, preset: Control.LayoutPreset) -> void:
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := HudTheme.flat(fill, 9.0, Color(1, 0.95, 0.8, 0.75), 1.2)
	face.content_margin_left = HudTheme.px(5)
	face.content_margin_right = HudTheme.px(5)
	box.add_theme_stylebox_override("panel", face)
	box.set_anchors_and_offsets_preset(preset)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END
	var out := HudTheme.px(_side * 0.11)
	box.offset_top = -out
	box.offset_bottom = -out
	box.offset_right = out if preset == Control.PRESET_TOP_RIGHT else -out
	box.offset_left = -out if preset == Control.PRESET_TOP_LEFT else out
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	add_child(box)

## How many there are; below zero shows nothing.
func set_count(count: int) -> void:
	_count.text = "×" + Fmt.amount(Fmt.lang(), count)
	_count_box.visible = count >= 0
	modulate = Color(0.55, 0.52, 0.5) if count == 0 else Color.WHITE

## How many of them are picked to be used; none shows nothing.
func set_picked(count: int) -> void:
	_picked.text = Fmt.amount(Fmt.lang(), count)
	_picked_box.visible = count > 0
