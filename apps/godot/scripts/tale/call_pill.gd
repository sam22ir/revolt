class_name CallPill
extends Button
## "Rabah wants to talk to you": a small face and a line under the top bar while a camp story waits. A tap opens it.

const FACE := 46.0

var _face := Picture.new()
var _label := UiKit.label("", UiKit.BODY, HudTheme.TEXT, true)
var _who := ""

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	visible = false
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	var box := HudTheme.flat(Color(0.16, 0.12, 0.08, 0.94), 24.0, HudTheme.RING, 1.6)
	box.shadow_color = HudTheme.SHADOW
	box.shadow_size = roundi(HudTheme.px(3))
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	row.position = Vector2.ONE * HudTheme.px(3)
	_face.custom_minimum_size = Vector2.ONE * HudTheme.px(FACE)
	_face.focus = Vector2(0.5, 0.22)
	_face.radius = FACE * 0.5
	_face.rim = HudTheme.RING
	row.add_child(_face)
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_label)
	row.resized.connect(func() -> void: custom_minimum_size = row.get_combined_minimum_size() + Vector2(HudTheme.px(20), HudTheme.px(6)))
	add_child(row)

func show_for(who: String) -> void:
	visible = who != ""
	if who == _who:
		return
	_who = who
	refresh()

func refresh() -> void:
	if _who == "":
		return
	_face.texture = Picture.texture_of("people/" + _who)
	_face.queue_redraw()
	_label.text = Loc.t("taleUi.waiting", {"name": Loc.t("people.%s.name" % _who)})
