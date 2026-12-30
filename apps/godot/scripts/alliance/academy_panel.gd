class_name AcademyPanel
extends VBoxContainer
## The Academy part of the village: how high it teaches, and the lessons in its three rooms, which every member gives to a little each day.
## The leader and the officers may mark one as first. It asks for every action; the server decides.

signal lesson_given(id: String)
## The lesson to give to first; "" takes the mark away.
signal first_marked(id: String)

const LEARNED := Color("c79a3a")
const ROOM_ICONS := {"people": "support", "ground": "lantern", "war": "victory"}

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(HudTheme.px(8)))

## `held` are the resources in store, `hq` the level of the player's command post.
func show_alliance(alliance: Dictionary, held: Dictionary, hq: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not alliance.get("lessons") is Dictionary:
		return
	var pays := AllianceHomeModel.can_pay(AllianceHomeModel.give_cost(hq), held)
	add_child(_head(alliance, held, hq))
	var may := AllianceHomeModel.gives_left(alliance) > 0 and pays
	var marks := String(alliance.get("myRank", "")) in ["leader", "officer"]
	for room: String in ROOM_ICONS:
		var card := UiKit.section(ROOM_ICONS[room], Loc.t("together.room." + room))
		var body := UiKit.card_body(card)
		for id: String in Balance.data()["allianceLessonIds"]:
			var l := AllianceHomeModel.lesson(alliance, id)
			if l["branch"] == room:
				body.add_child(_row(l, may, marks))
		add_child(card)

func _head(alliance: Dictionary, held: Dictionary, hq: int) -> Control:
	var lang := Fmt.lang()
	var top := AllianceHomeModel.lesson_top(alliance)
	var free := int(Balance.data()["allianceLessonFree"])
	var card := UiKit.section("book", Loc.t("together.lessons"))
	UiKit.section_value(card, Loc.t("together.givesLeft", {"count": Fmt.amount(lang, AllianceHomeModel.gives_left(alliance)), "max": Fmt.amount(lang, int(Balance.data()["allianceGive"]["perDay"]))}))
	var body := UiKit.card_body(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	row.add_child(PlacePicture.new(MapArt.ally_piece("academy", maxi(1, top - free)), 78.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(Loc.t("together.lessonsHint") + " " + Loc.t("together.sparksEach"), UiKit.SMALL + 0.5, HudTheme.TEXT, false, true))
	words.add_child(UiKit.label(Loc.t("together.academyTop" if top > free else "together.academyNone", {"level": Fmt.amount(lang, top)}), UiKit.SMALL + 0.5, HudTheme.RING, true, true))
	row.add_child(words)
	body.add_child(row)
	var cost := AllianceHomeModel.give_cost(hq)
	body.add_child(UiKit.chips(cost.keys().map(func(r: String) -> Control: return UiKit.cost_chip(r, Fmt.amount(lang, cost[r]), float(held.get(r, 0.0)) < float(cost[r])))))
	return card

func _row(l: Dictionary, may: bool, marks: bool) -> Control:
	var lang := Fmt.lang()
	var id := String(l["id"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	var icon := HudIcon.new(PerkText.icon(l["stat"]), 34.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", roundi(HudTheme.px(1)))
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	var name_ := UiKit.label("%s · %s" % [Loc.t("together.lesson." + id), Fmt.amount(lang, l["level"])], UiKit.BODY, HudTheme.BUTTON_TEXT, true, true)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(name_)
	if l["first"]:
		title.add_child(UiKit.badge(Loc.t("together.first"), Color("a8622c")))
	words.add_child(title)
	var learned: bool = int(l["level"]) > 0
	words.add_child(UiKit.label(PerkText.line(l["stat"], l["value"] if learned else l["then"]), UiKit.SMALL, HudTheme.TEXT if learned else HudTheme.TEXT_SECOND, false, true))
	var done: bool = l["lock"] == "done"
	words.add_child(SegmentBar.new(1.0 if done else float(int(l["next"]) - int(l["from"])), [[1.0 if done else float(int(l["points"]) - int(l["from"])), LEARNED]]))
	var left := Loc.t("together.lessonDone")
	if l["lock"] == "academy":
		left = Loc.t("together.needAcademy", {"level": Fmt.amount(lang, int(l["level"]) + 1 - int(Balance.data()["allianceLessonFree"]))})
	elif not done:
		left = Loc.t("together.lessonLeft", {"count": Fmt.amount(lang, int(l["next"]) - int(l["points"])), "level": Fmt.amount(lang, int(l["level"]) + 1)})
	words.add_child(UiKit.label(left, UiKit.SMALL - 0.5, HudTheme.TEXT_SECOND, false, true))
	row.add_child(words)
	if l["lock"] != "":
		return row
	var side := VBoxContainer.new()
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	var give := _button(Loc.t("together.give"), "green")
	give.disabled = not may
	give.pressed.connect(func() -> void:
		give.disabled = true
		lesson_given.emit(id))
	side.add_child(give)
	if marks and not l["first"]:
		var mark := _button(Loc.t("together.first"), "wood")
		mark.tooltip_text = Loc.t("together.markFirst")
		mark.pressed.connect(func() -> void:
			mark.disabled = true
			first_marked.emit(id))
		side.add_child(mark)
	row.add_child(side)
	return row

func _button(text: String, look: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.custom_minimum_size = Vector2(74.0, UiKit.TAP) * HudTheme.SCALE
	HudTheme.dress(button, look)
	return button
