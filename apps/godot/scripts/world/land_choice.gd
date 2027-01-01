class_name LandChoice
extends Control
## "Choose your revolution": before a new player's account is made, the lands they may start in, one great picture at a time that breathes
## slowly, the others waiting as small pictures below. A closed land shows through fog. Only for a start with more than one open land.

## The land the player begins in, or null when they went back.
signal answered(land: Variant)
signal back_pressed

const CREAM := Color("f6e8c8")
const INK := Color("2a190d")
const THUMB := Vector2(84.0, 108.0)

var _open: Array = []
var _land := ""
var _back := Picture.new()
var _front := Picture.new()
var _title := UiKit.label("", 34.0, CREAM, true)
var _head := UiKit.label("", UiKit.BIG, CREAM, true)
var _desc := UiKit.label("", UiKit.BODY + 1.0, CREAM, false, true)
var _state := UiKit.label("", UiKit.SMALL + 1.0, HudTheme.GOLD, true)
var _begin := Button.new()
var _back_button := Button.new()
var _back_icon := HudIcon.new("back", 26.0)
var _thumbs := HBoxContainer.new()
var _t := 0.0
var _drag := NAN

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for p: Picture in [_back, _front]:
		# A little past the screen's edges, where its inked outline is not seen.
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -roundi(HudTheme.px(4)))
		p.radius = 0.0
		p.rim = Color.TRANSPARENT
		p.focus = Vector2(0.5, 0.5)
		p.shade = 0.92
		add_child(p)
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_top", roundi(HudTheme.px(44)))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_head)
	add_child(top)
	var foot := VBoxContainer.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_left = HudTheme.px(22)
	foot.offset_right = -HudTheme.px(22)
	foot.offset_bottom = -HudTheme.px(26)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	for l: Label in [_head, _title, _desc, _state]:
		l.add_theme_color_override("font_outline_color", Color(INK, 0.9))
		l.add_theme_constant_override("outline_size", roundi(HudTheme.px(5)))
		if l != _head:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			foot.add_child(l)
	_thumbs.alignment = BoxContainer.ALIGNMENT_CENTER
	_thumbs.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_thumbs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_thumbs)
	_begin.focus_mode = Control.FOCUS_NONE
	_begin.custom_minimum_size = Vector2(HudTheme.px(250), HudTheme.px(56))
	_begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_begin.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BIG))
	_begin.add_theme_font_override("font", load(UiKit.BOLD))
	HudTheme.dress(_begin, "green")
	_begin.pressed.connect(func() -> void: answered.emit(_land))
	back_pressed.connect(func() -> void: answered.emit(null))
	foot.add_child(_begin)
	add_child(foot)
	_build_back()
	set_process(false)

func _build_back() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = HudTheme.px(14)
	row.offset_right = -HudTheme.px(14)
	row.offset_top = HudTheme.px(36)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.custom_minimum_size = Vector2(UiKit.TAP, UiKit.TAP) * HudTheme.SCALE
	HudTheme.dress(_back_button, "wood")
	_back_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_back_icon.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_back_icon.grow_vertical = Control.GROW_DIRECTION_BOTH
	_back_button.add_child(_back_icon)
	_back_button.pressed.connect(func() -> void: back_pressed.emit())
	row.add_child(_back_button)
	add_child(row)

func back_button() -> Button:
	return _back_button

## The lands of a GET /v1/lands reply that this build knows; [] for anything else.
static func open_lands(reply: Variant) -> Array:
	if not reply is Dictionary or not reply.get("open") is Array:
		return []
	return (reply["open"] as Array).filter(func(l: Variant) -> bool: return LandModel.ids().has(l))

func open(lands: Array) -> void:
	_open = lands
	visible = true
	_back_icon.flip_h = Fmt.lang() == "ar"
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)
	set_process(true)
	for c in _thumbs.get_children():
		_thumbs.remove_child(c)
		c.queue_free()
	for land: String in LandModel.ids():
		_thumbs.add_child(_thumb(land))
	pick(lands[0] if not lands.is_empty() else LandLook.FIRST)

func _thumb(land: String) -> Button:
	var b := Button.new()
	b.name = "Land_" + land
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = THUMB * HudTheme.px(1.0)
	for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var p := Picture.new("lands/" + land)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.focus = Vector2(0.5, 0.55)
	b.add_child(p)
	b.pressed.connect(func() -> void: pick(land))
	return b

func thumb(land: String) -> Button:
	return _thumbs.get_node("Land_" + land)

func begin_button() -> Button:
	return _begin

func land() -> String:
	return _land

func pick(land: String) -> void:
	if land == _land:
		return
	_land = land
	_back.texture = _front.texture
	_back.zoom = _front.zoom
	_back.queue_redraw()
	_front.texture = Picture.texture_of("lands/" + land)
	_front.modulate.a = 0.0
	_t = 0.0
	create_tween().tween_property(_front, "modulate:a", 1.0, 0.6)
	var is_open := _open.has(land)
	_head.text = Loc.t("background.pick.title")
	_title.text = LandLook.title(land)
	_desc.text = Loc.t("background.%s.desc" % land)
	_state.text = "" if is_open else Loc.t("world.soon")
	_state.visible = not is_open
	_begin.text = Loc.t("background.pick.begin")
	_begin.disabled = not is_open
	for c: Button in _thumbs.get_children():
		var on := c.name == "Land_" + land
		var p: Picture = c.get_child(0)
		p.rim = HudTheme.GOLD if on else Color("6b5236")
		p.modulate = Color.WHITE if on else Color(0.62, 0.62, 0.64)
		p.queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	_front.zoom = 1.04 + 0.05 * (1.0 - cos(_t * 0.22))

## A swipe across the picture turns to the next land.
func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_drag = event.position.x
	elif not is_nan(_drag):
		var by: float = event.position.x - _drag
		_drag = NAN
		if absf(by) > HudTheme.px(46):
			var ids := LandModel.ids()
			var step := -1 if by > 0.0 else 1
			if is_layout_rtl():
				step = -step
			pick(ids[posmod(ids.find(_land) + step, ids.size())])

func close() -> void:
	set_process(false)
	visible = false
