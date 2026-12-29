class_name AllianceBuildingsPanel
extends ScrollContainer
## The Buildings tab of the alliance page: the leader's list of buildings the era offers, and the alliance's buildings with their
## donation and worker progress. Its buttons ask the screen for a sheet (AllianceBuildingSheet); it draws what the session holds
## and never decides (the server checks every start, donation and send).

## A button was pressed: kind "build" (building is the id to start, placed on the map), "donate" or "workers" (building is the building's id).
signal action_requested(kind: String, building: String)

const MUTED := HudTheme.TEXT_SECOND
const FILLED := Color("7d9a3a")
const BUTTON_STYLE := "green"

var _box := VBoxContainer.new()
var _intro_note := UiKit.note("", "base")
var _intro := _intro_note.get_child(0).get_child(1) as Label
var _level := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _next := UiKit.label("", UiKit.SMALL, MUTED, false, true)
var _slots := UiKit.label("", UiKit.SMALL, MUTED, false, true)
var _build_card := UiKit.section("base", "")
var _build_rows := VBoxContainer.new()
var _build_empty := UiKit.label("", UiKit.BODY, MUTED, false, true)
var _build_full := UiKit.label("", UiKit.SMALL, MUTED, false, true)
var _list_card := UiKit.section("base", "")
var _list_rows := VBoxContainer.new()
var _list_empty := UiKit.label("", UiKit.BODY, MUTED, false, true)

func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	add_child(_box)
	_box.add_child(_intro_note)
	_box.add_child(_level)
	_box.add_child(_next)
	_box.add_child(_slots)
	_box.add_child(_build_card)
	UiKit.card_body(_build_card).add_child(_build_rows)
	UiKit.card_body(_build_card).add_child(_build_empty)
	UiKit.card_body(_build_card).add_child(_build_full)
	_box.add_child(_list_card)
	UiKit.card_body(_list_card).add_child(_list_rows)
	UiKit.card_body(_list_card).add_child(_list_empty)
	for rows: VBoxContainer in [_build_rows, _list_rows]:
		rows.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL

## Draws the tab from the alliance view. `era` is the server's era now ("liberation" or "modern"). Sections a player may not use are
## hidden, not greyed out.
func render(alliance: Dictionary, era: String) -> void:
	var built: Array = alliance.get("buildings") if alliance.get("buildings") is Array else []
	var has_hq: bool = alliance.get("hq") is Dictionary
	var leader := String(alliance.get("myRank", "")) == "leader"
	_intro.text = Loc.t("alliance.buildings.noHq") if not has_hq else ""
	_intro_note.visible = not has_hq
	_render_level(alliance)
	_build_card.visible = has_hq and leader
	if _build_card.visible:
		UiKit.section_title(_build_card).text = Loc.t("alliance.buildings.buildTitle")
		var s := AllianceBuildingsModel.level_summary(alliance)
		_render_build_list(AllianceBuildingsModel.startable(era, built), int(s["slots_used"]) >= int(s["slots_total"]))
	_list_card.visible = has_hq
	UiKit.section_title(_list_card).text = Loc.t("alliance.buildings.title")
	_render_buildings(built)

## The level line, the points to the next level and the slots used. Shown with an HQ only (buildings need one).
func _render_level(alliance: Dictionary) -> void:
	var lang := Fmt.lang()
	var s := AllianceBuildingsModel.level_summary(alliance)
	var on := alliance.get("hq") is Dictionary
	_level.visible = on
	_next.visible = on
	_slots.visible = on
	if not on:
		return
	_level.text = Loc.t("alliance.buildings.levelLine", {"level": Fmt.amount(lang, s["level"]), "points": Fmt.amount(lang, s["points"])})
	_next.text = Loc.t("alliance.buildings.topLevel") if int(s["next_points"]) < 0 else Loc.t("alliance.buildings.nextLevel", {
		"points": Fmt.amount(lang, int(s["next_points"]) - int(s["points"])), "level": Fmt.amount(lang, int(s["level"]) + 1)})
	_slots.text = Loc.t("alliance.buildings.slotsLine", {"used": Fmt.amount(lang, s["slots_used"]), "total": Fmt.amount(lang, s["slots_total"])})

## The offered buildings to start. With every slot in use the Start buttons are off and say why.
func _render_build_list(offered: Array[String], slots_full: bool) -> void:
	_clear(_build_rows)
	_build_empty.visible = offered.is_empty()
	_build_empty.text = Loc.t("alliance.buildings.nothingLeft")
	_build_full.visible = slots_full and not offered.is_empty()
	_build_full.text = Loc.t("alliance.buildings.slotsFull")
	for id: String in offered:
		var row := _wrap(ListRow.new("base", false))
		row.title.text = Loc.t("alliance.buildingDef.%s.name" % id)
		row.subtitle.text = Loc.t("alliance.buildingDef.%s.effect" % id, AllianceBuildingsModel.effect_vars(id))
		var start := _row_button(Loc.t("alliance.buildings.build"))
		start.disabled = slots_full
		start.pressed.connect(func() -> void: action_requested.emit("build", id))
		row.extra.add_child(start)
		_build_rows.add_child(row)

func _render_buildings(built: Array) -> void:
	_clear(_list_rows)
	_list_empty.visible = built.is_empty()
	_list_empty.text = Loc.t("alliance.buildings.empty")
	for b: Variant in built:
		if b is Dictionary:
			_list_rows.add_child(_building_row(b))

func _building_row(b: Dictionary) -> ListRow:
	var lang := Fmt.lang()
	var id := String(b.get("building", ""))
	var p := AllianceBuildingsModel.progress(b)
	var row := _wrap(ListRow.new("base", false))
	row.title.text = Loc.t("alliance.buildingDef.%s.name" % id)
	row.subtitle.text = Loc.t("alliance.buildings.status." + AllianceBuildingsModel.marker_state(b))
	row.extra.add_child(UiKit.label(Loc.t("alliance.buildings.progressDonation", {"count": Fmt.amount(lang, p["donation_given"]), "max": Fmt.amount(lang, p["donation_total"])}), UiKit.SMALL, MUTED))
	row.extra.add_child(_meter(float(p["donation_fraction"])))
	row.extra.add_child(UiKit.label(Loc.t("alliance.buildings.progressWorkers", {"count": Fmt.amount(lang, p["workers"]), "max": Fmt.amount(lang, p["workers_need"])}), UiKit.SMALL, MUTED))
	row.extra.add_child(_meter(float(p["workers_fraction"])))
	if int(p["workers_on_way"]) > 0:
		row.extra.add_child(UiKit.label(Loc.t("alliance.buildings.onTheWay", {"count": Fmt.amount(lang, p["workers_on_way"])}), UiKit.SMALL, MUTED))
	if AllianceBuildingsModel.can_donate(b):
		var donate := _row_button(Loc.t("alliance.buildings.donate"))
		donate.pressed.connect(func() -> void: action_requested.emit("donate", id))
		row.extra.add_child(donate)
	# Send workers is always there while the build stands; until the donation is complete (or when none is wanted) it is off, with the reason.
	if String(b.get("status", "")) == AllianceBuildingsModel.STATUS_BUILDING:
		var lock := AllianceBuildingsModel.send_lock(b)
		var send := _row_button(Loc.t("alliance.buildings.sendWorkers"))
		send.disabled = lock != AllianceBuildingsModel.LOCK_NONE
		send.pressed.connect(func() -> void: action_requested.emit("workers", id))
		row.extra.add_child(send)
		if lock != AllianceBuildingsModel.LOCK_NONE:
			row.subtitle.text += "\n" + Loc.t("alliance.buildings.sendLock." + lock)
	return row

## A bar filled to `fraction` (0 to 1) of its width.
func _meter(fraction: float) -> SegmentBar:
	var bar := SegmentBar.new(1.0, [[clampf(fraction, 0.0, 1.0), FILLED]])
	bar.custom_minimum_size.x = HudTheme.px(120)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar

## A row's name and line wrap onto more lines rather than ending in "...". Its buttons sit under the text (not at the end), so a long
## name in French or Arabic keeps the full width of the row instead of breaking inside a word.
func _wrap(row: ListRow) -> ListRow:
	for label: Label in [row.title, row.subtitle]:
		label.clip_text = false
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return row

func _row_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	HudTheme.dress(button, BUTTON_STYLE)
	return button

func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
