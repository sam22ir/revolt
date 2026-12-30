class_name GearCard
extends PanelContainer
## A hero's equipment on their page: five places in a row, and under them the pieces of the place that was tapped, to wear, take off or sew.

signal wear_requested(piece: String)
signal off_requested(slot: String)
signal merge_requested(piece: String)
signal slot_picked(slot: String)

const GRADES := [Color("6b5a48"), Color("5f7d4a"), Color("3f7f97"), Color("8a5aa8"), Color("d29a34")]

func _init(state: Dictionary, hero: String, open: String, busy: bool, note: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var card := UiKit.section("gear_cloak", Loc.t("gear.title"))
	add_child(card)
	var v := UiKit.card_body(card)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	for s: String in GearModel.slots():
		row.add_child(_slot(state, hero, s, s == open))
	v.add_child(row)
	if note != "":
		v.add_child(UiKit.warning(Loc.t("reason." + note)))
	if open == "":
		return
	v.add_child(UiKit.divider())
	var on := GearModel.worn(state, hero, open)
	v.add_child(UiKit.label(Loc.t("gear." + open), UiKit.BODY + 2.0, HudTheme.GOLD, true))
	if on > 0:
		v.add_child(_line(open, on, 0, [[Loc.t("gear.off"), "wood", busy, func() -> void: off_requested.emit(open)]]))
	var pieces := GearModel.pieces(state, open)
	for p: Dictionary in pieces:
		var piece := GearModel.id(open, int(p["grade"]))
		var actions := [[Loc.t("gear.wear"), "green" if int(p["grade"]) > on else "wood", busy, func() -> void: wear_requested.emit(piece)]]
		if GearModel.can_merge(state, open, int(p["grade"])):
			actions.append([Loc.t("gear.merge"), "blue", false, func() -> void: merge_requested.emit(piece)])
		v.add_child(_line(open, int(p["grade"]), int(p["count"]), actions))
	if pieces.is_empty():
		v.add_child(UiKit.label(Loc.t("gear.none"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))

## A place: what is worn there in its grade's colour, dim when empty, with a dot when the chest holds better.
func _slot(state: Dictionary, hero: String, slot: String, open: bool) -> Control:
	var grade := GearModel.worn(state, hero, slot)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = HudTheme.px(64)
	b.tooltip_text = Loc.t("gear." + slot)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, frame(grade, open))
	var icon := HudIcon.new("gear_" + slot, 40.0)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(HudTheme.px(8)))
	icon.set_dimmed(grade == 0)
	b.add_child(icon)
	if grade > 0:
		var n := UiKit.badge(Fmt.amount(Fmt.lang(), grade), GRADES[grade - 1])
		n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		n.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		n.grow_vertical = Control.GROW_DIRECTION_BEGIN
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
	if GearModel.better_waits(state, hero, slot):
		var dot := UiKit.badge("+", Color("3f7d2a"))
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
	b.pressed.connect(func() -> void: slot_picked.emit("" if open else slot))
	return b

static func frame(grade: int, open := false) -> StyleBox:
	var box := HudTheme.flat(Color("2b2019"), 10.0, HudTheme.GOLD if open else (GRADES[grade - 1] if grade > 0 else Color("4a3a2c")), 3.0)
	return box

func _line(slot: String, grade: int, count: int, actions: Array) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var holder := PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_stylebox_override("panel", frame(grade))
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_child(HudIcon.new("gear_" + slot, 40.0))
	row.add_child(holder)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(UiKit.label(Loc.t("gear.grade", {"n": Fmt.amount(Fmt.lang(), grade)}) + ("  ×%s" % Fmt.amount(Fmt.lang(), count) if count > 0 else ""), UiKit.BODY + 1.0, GRADES[grade - 1].lightened(0.45), true))
	words.add_child(UiKit.label(GearModel.effect_text(slot, grade), UiKit.BODY, HudTheme.TEXT, false, true))
	row.add_child(words)
	var buttons := VBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	for a: Array in actions:
		var b := Button.new()
		b.text = a[0]
		b.disabled = a[2]
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(104, UiKit.TAP) * HudTheme.SCALE
		b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
		b.add_theme_font_override("font", load(UiKit.BOLD))
		HudTheme.dress(b, a[1])
		b.pressed.connect(a[3])
		buttons.add_child(b)
	row.add_child(buttons)
	return row
