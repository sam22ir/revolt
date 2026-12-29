class_name DangerBar
extends VBoxContainer
## The player's fighters and the target's face to face: a number at each end, one bar between them that is the player's as far as they are the
## stronger, and in words how it is likely to go (DangerModel).

const HEIGHT := 16.0

func _init(d: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	var lang := Fmt.lang()
	var colour: Color = DangerModel.COLORS[d["tone"]]
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	row.add_child(_side("troop_infantry", Loc.t("danger.you"), Fmt.amount(lang, d["home"]), true))
	var word := UiKit.label(Loc.t("danger." + String(d["tone"])), UiKit.BODY + 1.0, colour.lightened(0.25), true, true)
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(word)
	row.add_child(_side("npc_patrol", Loc.t("danger.them"), Fmt.amount(lang, d["them"]), false))
	add_child(row)
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = HudTheme.px(HEIGHT)
	bar.draw.connect(_draw_bar.bind(bar, float(d["share"]), colour))
	add_child(bar)
	if d["tone"] != "easy":
		var need := UiKit.label(Loc.t("danger.need", {"count": Fmt.amount(lang, d["needed"]), "home": Fmt.amount(lang, d["home"])}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
		need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(need)

func _side(icon_name: String, who: String, count: String, first: bool) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	var icon := HudIcon.new(icon_name, 34.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", -roundi(HudTheme.px(4)))
	words.add_child(UiKit.label(who, UiKit.SMALL, HudTheme.TEXT_SECOND))
	words.add_child(UiKit.label(count, UiKit.BIG, HudTheme.BUTTON_TEXT, true))
	if not first:
		(words.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		(words.get_child(1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(icon if first else words)
	row.add_child(words if first else icon)
	return row

func _draw_bar(bar: Control, share: float, colour: Color) -> void:
	var all := Rect2(Vector2.ZERO, bar.size)
	var lean := all.size.y * 0.6
	bar.draw_style_box(HudTheme.flat(HudTheme.BUTTON_INK, HEIGHT * 0.5), all)
	var inside := all.grow(-HudTheme.px(2.0))
	var wide := inside.size.x * share
	var rtl := bar.is_layout_rtl()
	var mine := Rect2(inside.end.x - wide if rtl else inside.position.x, inside.position.y, wide, inside.size.y)
	bar.draw_style_box(HudTheme.flat(Color("8a3426"), (HEIGHT - 4.0) * 0.5), inside)
	bar.draw_style_box(HudTheme.flat(colour, (HEIGHT - 4.0) * 0.5), mine)
	# A slanted cut where the two meet.
	var x := mine.position.x if rtl else mine.end.x
	bar.draw_line(Vector2(x + lean * 0.5, inside.position.y - 2.0), Vector2(x - lean * 0.5, inside.end.y + 2.0), HudTheme.BUTTON_TEXT, HudTheme.px(1.6), true)
