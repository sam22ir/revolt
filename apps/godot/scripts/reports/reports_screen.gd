class_name ReportsScreen
extends PageFrame
## The Reports page: the battle reports as a list of cards, and one report in full. The band's back button returns from a report to the
## list, and from the list home. It draws what ReportsModel gives it, in the shell's language; it never decides anything. Fills the area
## between the HUD and the tab bar, and is hidden (no drawing, no input) on the other screens.

signal home_requested
signal map_requested
## "Watch the battle" on a report that has a fight to show (BattleModel).
signal watch_requested(id: String)

const RESULT_COLOURS := {
	"victory": Color("4f6c24"),
	"defeat": Color("8a3426"),
	"target_gone": Color("575148"),
}
## The card rims in the list, tinting their brown.
const RESULT_RIMS := {
	"victory": Color(0.95, 1.3, 0.75),
	"defeat": Color(1.45, 0.85, 0.75),
	"target_gone": Color.WHITE,
}
const RESULT_ICONS := {"victory": "victory", "defeat": "defeat", "target_gone": "gone"}
const SURVIVED := Color("7d9a3a")
const WOUNDED := Color("d29a3a")
const LOST := Color("b04a36")
## Defenders left standing: neither good news nor a loss.
const STANDING := Color("8b8578")

var _reports: Array = []
var _open_id := ""
var _offset_min := 0

func _init() -> void:
	super("reports", "table")
	back_pressed.connect(_on_back)

func _ready() -> void:
	_offset_min = ReportTime.device_offset_min()
	_render()

## The list as the session holds it (newest first).
func set_reports(list: Array) -> void:
	_reports = list
	_render()

## Opens one report in full (or the list again, when the id is no longer held).
func open_report(id: String) -> void:
	_open_id = id
	scroll.scroll_vertical = 0
	_render()

## Draws the texts again (the language changed).
func refresh() -> void:
	_render()

func is_report_open() -> bool:
	return _open_id != ""

func _on_back() -> void:
	if is_report_open():
		open_report("")
	else:
		home_requested.emit()

func _render() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var found := _find(_open_id)
	if found.is_empty():
		_open_id = ""
	set_title(Loc.t("report.title"), Loc.t("report.back" if is_report_open() else "settings.back"))
	# An empty list stands in the middle of the page.
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL if _reports.is_empty() else Control.SIZE_FILL
	if found.is_empty():
		_render_list()
	else:
		_render_detail(ReportsModel.detail(found))
		if BattleModel.can_show(found):
			_add_watch(String(found["id"]))
		if PaperModel.worth(found) != "":
			_add_front_page(found)
	# Reports are papers on the table.
	for c in body.get_children():
		if c is PanelContainer or c is ListRow:
			Paper.dress(c, false, _paper_tint(c))

## A won fight's paper is a little green, a lost one's a little red.
static func _paper_tint(c: Control) -> Color:
	return PAPER_TINTS.get(String(c.get_meta("result", "")), Color.WHITE)

const PAPER_TINTS := {"victory": Color(0.98, 1.0, 0.91), "defeat": Color(1.02, 0.93, 0.89)}

signal front_page_requested(report: Dictionary)

## The newspaper wrote about this one.
func _add_front_page(report: Dictionary) -> void:
	var button := Button.new()
	button.name = "FrontPage"
	button.text = Loc.t("paper.open")
	button.icon = HudIcon.load_texture("newspaper")
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", roundi(HudTheme.px(34)))
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	HudTheme.dress(button, "wood")
	button.pressed.connect(func() -> void: front_page_requested.emit(report))
	body.add_child(button)
	body.move_child(button, mini(2, body.get_child_count() - 1))

## The button to the fight itself, right under the banner.
func _add_watch(id: String) -> void:
	var button := UiKit.primary_button(Loc.t("battle.watch"))
	button.name = "Watch"
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(func() -> void: watch_requested.emit(id))
	body.add_child(button)
	body.move_child(button, 1)

func _find(id: String) -> Dictionary:
	if id == "":
		return {}
	for r: Dictionary in _reports:
		if String(r["id"]) == id:
			return r
	return {}

func _render_list() -> void:
	if _reports.is_empty():
		var empty := EmptyState.new("reports", Loc.t("report.empty"), Loc.t("nav.map"), "scenes/ambush")
		empty.pressed.connect(func() -> void: map_requested.emit())
		body.add_child(empty)
		return
	for r: Dictionary in _reports:
		body.add_child(_row(r))

func _row(report: Dictionary) -> ListRow:
	var lang := Fmt.lang()
	var m := ReportsModel.row(report)
	var result := String(m["result"])
	var kind := String(m["target_kind"])
	var swept := String(m["sweep"]) != ""
	var row := ListRow.new("npc_patrol" if swept else ("reports" if m["raid"] else _target_icon(kind)))
	row.set_rim(RESULT_RIMS.get(result, Color.WHITE))
	row.set_meta("result", result)
	var raid: bool = m["raid"]
	row.title.text = Loc.t("sweep.report.title") if swept else (Loc.t("raid.reportTitle") if raid else target_name(kind))
	var time := ReportTime.format(lang, int(m["at"]), _offset_min)
	row.subtitle.text = time if kind in ["", "fortified_line"] or raid else "%s · %s" % [Loc.t("panel.level", {"level": Fmt.amount(lang, m["level"])}), time]
	var loot: Array = (ReportsModel.detail(report)["loot"] as Array).map(func(item: Dictionary) -> Array: return [item["id"], Fmt.amount(lang, item["amount"])])
	if not loot.is_empty():
		var line := UiKit.amounts(loot)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.extra.add_child(line)
	row.trailing.add_child(UiKit.badge(result_word(result, String(m["sweep"])), RESULT_COLOURS.get(result, HudTheme.DISABLED)))
	var id := String(m["id"])
	row.pressed.connect(func() -> void: open_report(id))
	return row

## The result in words: a camp that hid is not "gone", it came through.
static func result_word(result: String, sweep: String) -> String:
	if sweep == "":
		return Loc.t("march.result." + result)
	return Loc.t("sweep.report." + {"victory": "held", "defeat": "lost", "target_gone": "hid"}.get(result, "hid"))

func _render_detail(d: Dictionary) -> void:
	var lang := Fmt.lang()
	var swept := String(d["sweep"]) != ""
	if swept:
		body.add_child(Picture.banner("scenes/sweep", 150.0, result_word(d["result"], d["sweep"]), Loc.t("sweep.report.title") + " · " + ReportTime.format(lang, int(d["at"]), _offset_min)))
	else:
		body.add_child(_banner(d, lang))
	if swept and d["gone"]:
		var told := UiKit.card()
		UiKit.card_body(told).add_child(UiKit.label(Loc.t("sweep.report.hidBody"), UiKit.BODY, HudTheme.TEXT, false, true))
		body.add_child(told)
		body.add_child(_goods("storage", Loc.t("sweep.report.left"), d["stolen"], Loc.t("sweep.nothing"), lang))
		return
	if swept:
		if not (d["stolen"] as Array).is_empty():
			body.add_child(_goods("storage", Loc.t("sweep.report.left"), d["stolen"], "", lang))
		if not (d["loot"] as Array).is_empty():
			body.add_child(_goods("storage", Loc.t("sweep.report.won"), d["loot"], "", lang))
		_add_mine(d["mine"], lang, Loc.t("sweep.report.garrison"))
		_add_theirs(d, lang)
		return
	if d["gone"]:
		var card := UiKit.card()
		UiKit.card_body(card).add_child(UiKit.label(Loc.t("report.targetGone"), UiKit.BODY, HudTheme.TEXT, false, true))
		body.add_child(card)
		return
	if d["raid"]:
		var stolen := UiKit.section("storage", Loc.t("raid.stolen"))
		if (d["stolen"] as Array).is_empty():
			UiKit.card_body(stolen).add_child(UiKit.label(Loc.t("raid.nothingStolen"), UiKit.BODY, HudTheme.TEXT_SECOND))
		else:
			UiKit.card_body(stolen).add_child(UiKit.chips((d["stolen"] as Array).map(func(item: Dictionary) -> Control:
				return UiKit.cost_chip(item["id"], Fmt.amount(lang, item["amount"]), false))))
		body.add_child(stolen)
	var loot := UiKit.section("storage", Loc.t("raid.supplies") if d["raid"] else Loc.t("report.loot"))
	if (d["loot"] as Array).is_empty():
		UiKit.card_body(loot).add_child(UiKit.label(Loc.t("raid.noSupplies") if d["raid"] else Loc.t("report.noLoot"), UiKit.BODY, HudTheme.TEXT_SECOND))
	else:
		UiKit.card_body(loot).add_child(UiKit.chips((d["loot"] as Array).map(func(item: Dictionary) -> Control:
			return UiKit.cost_chip(item["id"], Fmt.amount(lang, item["amount"]), false))))
	body.add_child(loot)
	if String(d["gear"]) != "":
		var piece := String(d["gear"]).split("_")
		var found := UiKit.section("gear_" + piece[0], Loc.t("gear.found"))
		UiKit.card_body(found).add_child(UiKit.label("%s · %s" % [Loc.t("gear." + piece[0]), Loc.t("gear.grade", {"n": Fmt.amount(lang, int(piece[1]))})], UiKit.BODY + 1.0, HudTheme.GOLD, true))
		UiKit.card_body(found).add_child(UiKit.label(GearModel.effect_text(piece[0], int(piece[1])), UiKit.BODY, HudTheme.TEXT, false, true))
		body.add_child(found)
	if not (d["first_win"] as Array).is_empty():
		var first := UiKit.section("trophy", Loc.t("report.firstWin", {"level": Fmt.amount(lang, int(d["level"]))}))
		UiKit.card_body(first).add_child(RewardChips.build(d["first_win"]))
		body.add_child(first)
	if not (d["plan"] as Dictionary).is_empty():
		body.add_child(_plan(d["plan"]))
	_add_mine(d["mine"], lang, Loc.t("raid.garrison") if d["raid"] else Loc.t("report.sent"))
	_add_theirs(d, lang)
	if not (d["heroes"] as Array).is_empty():
		var heroes := UiKit.section("heroes", Loc.t("report.heroes"))
		var chips := (d["heroes"] as Array).map(func(id: String) -> Control: return UiKit.stat_chip("hero_" + id, Loc.t("hero.%s.name" % id)))
		UiKit.card_body(heroes).add_child(UiKit.chips(chips))
		body.add_child(heroes)

## Resources under a heading, or a line that says there were none.
func _goods(icon_name: String, title: String, items: Array, none: String, lang: String) -> Control:
	var card := UiKit.section(icon_name, title)
	if items.is_empty():
		UiKit.card_body(card).add_child(UiKit.label(none, UiKit.BODY, HudTheme.TEXT_SECOND))
	else:
		UiKit.card_body(card).add_child(UiKit.chips(items.map(func(item: Dictionary) -> Control: return UiKit.cost_chip(item["id"], Fmt.amount(lang, item["amount"]), false))))
	return card

## The battle plan the march fought with, as its picture, and how it met the way the target stood.
func _plan(plan: Dictionary) -> Control:
	var card := UiKit.card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	var picture := Picture.new("scenes/" + String(plan["tactic"]))
	picture.custom_minimum_size = Vector2.ONE * HudTheme.px(72)
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(UiKit.label(Loc.t("tactic.%s.name" % plan["tactic"]), UiKit.BODY + 2.0, HudTheme.TEXT, true))
	words.add_child(UiKit.label(Loc.t("posture." + String(plan["posture"])), UiKit.BODY, HudTheme.TEXT_SECOND))
	var found := String(plan["match"])
	words.add_child(UiKit.label("%s %s" % [TacticCard.MARKS[found], Loc.t("tactic.match." + found)], UiKit.BODY, {"strong": Color("9cc25a"), "even": HudTheme.GOLD, "weak": HudTheme.LACKING}[found], true))
	row.add_child(words)
	UiKit.card_body(card).add_child(row)
	return card

## The result across the page in its own colour: its emblem, the word, the target and where and when it was.
func _banner(d: Dictionary, lang: String) -> Control:
	var result := String(d["result"])
	var banner := MarginContainer.new()
	var fill := Gauge.new()
	fill.custom_minimum_size.y = HudTheme.px(92)
	fill.set_fill(1.0, (RESULT_COLOURS.get(result, HudTheme.DISABLED) as Color).lightened(0.12))
	banner.add_child(fill)
	var pad := MarginContainer.new()
	for side in ["margin_left", "margin_right"]:
		pad.add_theme_constant_override(side, roundi(HudTheme.px(12)))
	pad.add_theme_constant_override("margin_top", roundi(HudTheme.px(6)))
	pad.add_theme_constant_override("margin_bottom", roundi(HudTheme.px(9)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	var icon := HudIcon.new(RESULT_ICONS.get(result, "reports"), 74.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", -roundi(HudTheme.px(1)))
	column.add_child(_outlined(Loc.t("march.result." + result), UiKit.BIG + 4.0))
	if d["raid"]:
		column.add_child(_outlined(Loc.t("raid.reportTitle"), UiKit.BODY))
	elif d["target_kind"] != "":
		column.add_child(_outlined(LadderModel.titled(target_name(d["target_kind"]), d["target_kind"], int(d["level"])), UiKit.BODY))
	var when := ReportTime.format(lang, int(d["at"]), _offset_min)
	column.add_child(_outlined(when if d["raid"] else "%s · %s" % [Loc.t("map.coords", {"x": Fmt.amount(lang, d["x"]), "y": Fmt.amount(lang, d["y"])}), when], UiKit.SMALL))
	row.add_child(column)
	pad.add_child(row)
	banner.add_child(pad)
	return banner

func _outlined(text: String, size_px: float) -> Label:
	var label := UiKit.label(text, size_px, HudTheme.BUTTON_TEXT, true)
	label.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
	label.add_theme_constant_override("outline_size", roundi(HudTheme.px(2.4)))
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

## The troops sent: one bar each of who survived, was wounded and was lost, with the numbers under it.
func _add_mine(mine: Array, lang: String, title: String) -> void:
	var total := 0
	for m: Dictionary in mine:
		total += int(m["sent"])
	var card := UiKit.section("train", title)
	UiKit.section_value(card, Fmt.amount(lang, total))
	for m: Dictionary in mine:
		var parts := [[int(m["survivors"]), SURVIVED], [int(m["wounded"]), WOUNDED], [int(m["lost"]), LOST]]
		var notes := [[Loc.t("report.survivors"), m["survivors"], SURVIVED], [Loc.t("report.wounded"), m["wounded"], WOUNDED], [Loc.t("report.lost"), m["lost"], LOST]]
		UiKit.card_body(card).add_child(_troop(m["troop"], int(m["sent"]), parts, notes, lang))
	body.add_child(card)

func _add_theirs(d: Dictionary, lang: String) -> void:
	var card := UiKit.section("npc_patrol", Loc.t("sweep.report.force")) if String(d["sweep"]) != "" else UiKit.section("reports" if d["raid"] else _target_icon(d["target_kind"]), Loc.t("raid.legion") if d["raid"] else Loc.t("report.defenders"))
	UiKit.section_value(card, Loc.t("report.rounds", {"count": Fmt.amount(lang, d["rounds"])}))
	for m: Dictionary in d["theirs"]:
		var standing := int(m["defenders"]) - int(m["defeated"])
		var parts := [[standing, STANDING], [int(m["defeated"]), LOST]]
		UiKit.card_body(card).add_child(_troop(m["troop"], int(m["defenders"]), parts, [[Loc.t("report.defendersKilled"), m["defeated"], LOST]], lang, true))
	body.add_child(card)

## A troop's medallion, its name and count, its bar, and the numbers by their colours.
func _troop(troop: String, count: int, parts: Array, notes: Array, lang: String, enemy := false) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	# The first era's enemy is a plain army, not our fighters.
	var plain := enemy and Loc.era_id != "modern"
	var medallion := HudIcon.new("npc_patrol", 50.0) if plain else UiKit.troop_medallion(troop, 50.0)
	medallion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(medallion)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", roundi(HudTheme.px(2)))
	column.add_child(UiKit.stat_row(null, Loc.t("kind.soldiers") if plain else Loc.t("troop.%s.name" % troop), Fmt.amount(lang, count)))
	(column.get_child(0).get_child(0) as Label).add_theme_color_override("font_color", HudTheme.TEXT)
	column.add_child(SegmentBar.new(float(count), parts))
	# What didn't happen isn't listed; many numbers wrap to a second line.
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", roundi(HudTheme.px(12)))
	for note: Array in notes:
		if int(note[1]) <= 0:
			continue
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
		item.add_child(_dot(note[2]))
		item.add_child(UiKit.label("%s %s" % [note[0], Fmt.amount(lang, note[1])], UiKit.SMALL, HudTheme.TEXT))
		line.add_child(item)
	column.add_child(line)
	row.add_child(column)
	return row

func _dot(colour: Color) -> Control:
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", HudTheme.flat(colour, 5.0, HudTheme.BUTTON_INK, 1.0))
	dot.custom_minimum_size = Vector2.ONE * HudTheme.px(10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return dot

func _target_icon(kind: String) -> String:
	var icon := "npc_" + kind
	return icon if HudIcon.NAMES.has(icon) else "gone"

static func target_name(kind: String) -> String:
	return Loc.t("march.result.target_gone") if kind == "" else Loc.t("npc.%s.name" % kind)
