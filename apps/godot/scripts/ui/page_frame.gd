class_name PageFrame
extends Control
## A full page of the kit: the backdrop, a title row (back button at the start edge, the page's icon, its title, and `trailing` at the end)
## over a groove, and a scrolling body. Put sections in `body`.

signal back_pressed

var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
## The page under the band, for what must not scroll with the body (tabs, a pinned input).
var column := VBoxContainer.new()
## The end of the title row: a number or a small button that belongs to the whole page.
var trailing := HBoxContainer.new()
var _back := Button.new()
var _back_icon := HudIcon.new("back", 22.0)
var _title := UiKit.label("", UiKit.TITLE + 2.0, HudTheme.TEXT, true)
var _subtitle := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND)

## The page's title row, in mockup px, for a place that starts under it.
const BAND := 62.0

## `place` puts the page somewhere (PlaceBackdrop) instead of on the plain wall.
func _init(icon_name := "", place := "") -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(PageBackdrop.new() if place == "" else PlaceBackdrop.new(place, HudTheme.px(BAND) if place == "book" else 0.0))
	var page := column
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(HudTheme.px(PageBackdrop.MARGIN - 2.0)))
	page.offset_top = HudTheme.px(7)
	# Clear of the tab bar's raised tab, so nothing pinned at the foot is covered.
	page.offset_bottom = -HudTheme.px(NavTab.RISE)
	page.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	add_child(page)
	page.add_child(_title_band(icon_name))
	if place != "":
		# Over a picture the title needs its own edge.
		_title.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
		_title.add_theme_constant_override("outline_size", roundi(HudTheme.px(4)))
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", roundi(HudTheme.px(7)))
	scroll.add_child(body)

func _title_band(icon_name: String) -> Control:
	var band := VBoxContainer.new()
	band.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	band.add_child(row)
	band.add_child(UiKit.divider())
	_back.custom_minimum_size = Vector2.ONE * HudTheme.px(UiKit.TAP)
	_back.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_back, "wood")
	_back.pressed.connect(func() -> void: back_pressed.emit())
	_back.button_down.connect(_place_back_icon.bind(true))
	_back.button_up.connect(_place_back_icon.bind(false))
	_place_back_icon(false)
	_back.add_child(_back_icon)
	row.add_child(_back)
	if icon_name != "":
		var icon := HudIcon.new(icon_name, 34.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -roundi(HudTheme.px(3)))
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle.clip_text = true
	_subtitle.text_direction = Control.TEXT_DIRECTION_INHERITED # it may begin with a Latin tag and still reads from the page's start
	_subtitle.visible = false
	words.add_child(_title)
	words.add_child(_subtitle)
	row.add_child(words)
	trailing.alignment = BoxContainer.ALIGNMENT_END
	trailing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trailing.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	row.add_child(trailing)
	return band

## A quieter line under the title; "" for none.
func set_subtitle(text: String) -> void:
	_subtitle.text = text
	_subtitle.visible = text != ""

func subtitle_text() -> String:
	return _subtitle.text

## Keeps the arrow on the button's face: above the lip, or lower while it is pressed.
func _place_back_icon(down: bool) -> void:
	_back_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(HudTheme.px(9)))
	var shift := (HudTheme.PRESS if down else 0.0) - HudTheme.LIP * 0.5
	_back_icon.offset_top += shift
	_back_icon.offset_bottom += shift

func set_title(text: String, back_hint: String) -> void:
	_title.text = text
	_back.tooltip_text = back_hint
	_back_icon.flip_h = Fmt.lang() == "ar"

func title_text() -> String:
	return _title.text

func back_button() -> Button:
	return _back
