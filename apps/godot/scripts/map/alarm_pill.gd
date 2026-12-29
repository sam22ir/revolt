class_name AlarmPill
extends Button
## "Eagle's Nest calls for help!": a red line under the top bar while raiders stand at a neighbour's gate near the player. A tap goes there;
## the cross puts it away until the next call.

signal answered(tile: Vector2i)

var _label := UiKit.label("", UiKit.BODY, HudTheme.TEXT, true)
var _time := UiKit.label("", UiKit.SMALL, HudTheme.GOLD, true)
var _row := HBoxContainer.new()
var _call := {}
## The raiders whose call was answered or put away, by id.
var _heard := {}

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	visible = false
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	var box := HudTheme.flat(Color(0.42, 0.09, 0.05, 0.95), 22.0, Color("f0a34a"), 1.8)
	box.shadow_color = HudTheme.SHADOW
	box.shadow_size = roundi(HudTheme.px(3))
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, box)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row.offset_left = HudTheme.px(10)
	_row.offset_right = -HudTheme.px(5)
	var icon_ := HudIcon.new("alarm", 34.0)
	icon_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(icon_)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -roundi(HudTheme.px(3)))
	words.add_child(_label)
	words.add_child(_time)
	_row.add_child(words)
	var away := Button.new()
	away.text = "✕"
	away.flat = true
	away.focus_mode = Control.FOCUS_NONE
	away.custom_minimum_size = Vector2.ONE * HudTheme.px(38)
	away.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	away.pressed.connect(_hear)
	_row.add_child(away)
	add_child(_row)
	pressed.connect(func() -> void:
		var n: Dictionary = _call["npc"]
		_hear()
		answered.emit(Vector2i(int(n["x"]), int(n["y"]))))

func _hear() -> void:
	if not _call.is_empty():
		_heard[String(_call["npc"]["id"])] = true
	visible = false

## Shows `call` (NeighbourModel.nearest_call), or nothing for {} or one already heard.
func show_for(call: Dictionary) -> void:
	var on := not call.is_empty() and not _heard.has(String(call["npc"]["id"]))
	if on and not visible:
		GameSound.play("open")
	visible = on
	if not on:
		return
	_call = call
	_label.text = Loc.t("neighbour.call", {"camp": NeighbourModel.camp_name(call["camp"])})
	_time.text = NeighboursSheet._line(call)
	custom_minimum_size = Vector2(_row.get_combined_minimum_size().x + HudTheme.px(15), HudTheme.px(48))

func has_heard(id: String) -> bool:
	return _heard.has(id)
