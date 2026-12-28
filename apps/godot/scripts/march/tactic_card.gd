class_name TacticCard
extends PanelContainer
## The choice of a battle plan on the march sheet: what the lookouts see of the target, and the three plans as pictures to tap, each with a mark
## for how it suits (green, amber, red). The words under them explain the chosen one.

signal chosen(tactic: String)

const COLOURS := {"strong": Color("5d7d2a"), "even": Color("9a7430"), "weak": Color("8a3426")}
const MARKS := {"strong": "▲", "even": "●", "weak": "▼"}
const HEIGHT := 104.0

var _stands: String
var _chosen := ""
var _pictures := {}
var _title := UiKit.label("", UiKit.BODY + 1.0, HudTheme.TEXT, true)
var _match := UiKit.label("", UiKit.SMALL + 1.0, HudTheme.TEXT, true)
var _desc := UiKit.label("", UiKit.BODY, HudTheme.TEXT_SECOND, false, true)
var _effect := UiKit.label("", UiKit.BODY, HudTheme.GOLD, true, true)

func _init(stands: String, tactic: String) -> void:
	_stands = stands
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override("panel", HudTheme.card())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var eye := HudIcon.new("search", 26.0)
	eye.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(eye)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -roundi(HudTheme.px(2)))
	words.add_child(UiKit.label(Loc.t("posture.seen"), UiKit.SMALL, HudTheme.TEXT_SECOND))
	words.add_child(UiKit.label(Loc.t("posture." + stands), UiKit.BODY + 1.0, HudTheme.RING, true))
	head.add_child(words)
	v.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(7)))
	for id: String in TacticModel.ids():
		row.add_child(_choice(id))
	v.add_child(row)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_title)
	line.add_child(_match)
	v.add_child(line)
	v.add_child(_desc)
	v.add_child(_effect)
	select(tactic)

func tactic() -> String:
	return _chosen

func select(id: String) -> void:
	_chosen = id
	for other: String in _pictures:
		var p: Picture = _pictures[other]
		p.rim = HudTheme.GOLD if other == id else Color("4a3a28")
		p.self_modulate = Color.WHITE if other == id else Color(0.55, 0.52, 0.5)
		p.queue_redraw()
	var found := TacticModel.match_of(id, _stands)
	_title.text = Loc.t("tactic.%s.name" % id)
	_match.text = "%s %s" % [MARKS[found], Loc.t("tactic.match." + found)]
	_match.add_theme_color_override("font_color", {"strong": Color("9cc25a"), "even": HudTheme.GOLD, "weak": HudTheme.LACKING}[found])
	_desc.text = Loc.t("tactic.%s.desc" % id)
	_effect.text = TacticModel.effect_text(found)
	_effect.visible = _effect.text != ""

func _choice(id: String) -> Control:
	var tap := Button.new()
	tap.focus_mode = Control.FOCUS_NONE
	tap.mouse_filter = Control.MOUSE_FILTER_PASS
	tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tap.custom_minimum_size.y = HudTheme.px(HEIGHT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.tooltip_text = Loc.t("tactic.%s.name" % id)
	var p := Picture.new("scenes/" + id)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.shade = 0.7
	p.radius = 9.0
	tap.add_child(p)
	_pictures[id] = p
	var name_label := Picture.outlined(Loc.t("tactic.%s.name" % id), UiKit.SMALL, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(HudTheme.px(7)))
	tap.add_child(name_label)
	var found := TacticModel.match_of(id, _stands)
	var mark := UiKit.badge(MARKS[found], COLOURS[found])
	mark.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mark.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	mark.offset_right = -HudTheme.px(6)
	mark.offset_top = HudTheme.px(6)
	tap.add_child(mark)
	tap.pressed.connect(func() -> void:
		select(id)
		chosen.emit(id))
	return tap
