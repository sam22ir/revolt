class_name VillagePanel
extends ScrollContainer
## The Village tab of the alliance page: the village as one picture to tap (VillagePicture), the place that was tapped with what it gives
## and what it wants, how far the alliance is, and the lessons everyone gives to. It draws what the session holds and asks the screen for
## every action; the server decides.

## kind: "build" (choose its place on the map), "donate", "workers", "raise" or "hq" (choose the headquarters' place).
signal action_requested(kind: String, building: String)
signal lesson_given(id: String)

const MUTED := HudTheme.TEXT_SECOND
const FILLED := Color("7d9a3a")
const LEARNED := Color("c79a3a")

var picture := VillagePicture.new()
var chosen := ""
var _alliance := {}
var _era := "liberation"
var _held := {}
var _hq := 1
var _key := ""
var _box := VBoxContainer.new()
var _title := UiKit.label("", UiKit.TITLE, HudTheme.BUTTON_TEXT, true)
var _next := UiKit.label("", UiKit.SMALL, MUTED, false, true)
var _level_bar := SegmentBar.new()
var _place := VBoxContainer.new()
var _lessons := VBoxContainer.new()
## What sets the running times of the open card, called with the time now.
var _running: Array[Callable] = []

func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	add_child(_box)
	var head := UiKit.card()
	var top := UiKit.card_body(head)
	top.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	top.add_child(_title)
	top.add_child(_level_bar)
	top.add_child(_next)
	_box.add_child(head)
	_box.add_child(picture)
	_box.add_child(_place)
	_box.add_child(_lessons)
	for part: VBoxContainer in [_place, _lessons]:
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	picture.picked.connect(choose)

## Opens the card of a building (or of its empty place).
func choose(id: String) -> void:
	chosen = id
	_key = ""
	_draw_all()

## Draws the tab from the alliance view. `era` is the server's era now, `held` the resources in store, `hq` the player's command post.
func render(alliance: Dictionary, era: String, held: Dictionary, hq: int) -> void:
	_alliance = alliance
	_era = era
	_held = held
	_hq = hq
	_draw_all()

## Draws everything again at the next look (a refusal leaves a held button free).
func redraw() -> void:
	_key = ""
	_draw_all()

## The times of the open card, every frame while the tab shows.
func tick(now: float) -> void:
	for set_time: Callable in _running:
		set_time.call(now)

## Scrolls down to the lessons.
func show_lessons() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	ensure_control_visible(_lessons)
	scroll_vertical = maxi(scroll_vertical, roundi(_lessons.position.y))

func _buildings() -> Array:
	return (_alliance["buildings"] as Array) if _alliance.get("buildings") is Array else []

func _built(id: String) -> Dictionary:
	for b: Variant in _buildings():
		if b is Dictionary and String(b.get("building", "")) == id:
			return b
	return {}

## The place shown first: one that is being built, else a standing one, else the first of the era.
func _first() -> String:
	var ids := AllianceBuildingsModel.ids().filter(func(id: String) -> bool: return AllianceBuildingsModel.era_of(id) == _era)
	for want: String in [AllianceBuildingsModel.STATUS_BUILDING, AllianceBuildingsModel.STATUS_DONE]:
		for id: String in ids:
			if String(_built(id).get("status", "")) == want:
				return id
	return String(ids[0]) if not ids.is_empty() else ""

func _draw_all() -> void:
	if _alliance.is_empty():
		return
	if chosen == "" or AllianceBuildingsModel.era_of(chosen) != _era:
		chosen = _first()
	var pays := AllianceHomeModel.can_pay(AllianceHomeModel.give_cost(_hq), _held)
	var key := JSON.stringify([Fmt.lang(), _era, chosen, _alliance.get("hq"), _alliance.get("myRank"), _alliance.get("level"), _alliance.get("donationPoints"), _alliance.get("buildingSlots"), _buildings(), _alliance.get("lessons"), _alliance.get("today"), _hq, pays])
	if key == _key:
		return
	_key = key
	var has_hq := _alliance.get("hq") is Dictionary
	_draw_level()
	picture.visible = has_hq
	picture.show_village(_alliance, _era, chosen)
	_clear(_place)
	_running.clear()
	if has_hq:
		_place.add_child(_building_card(chosen))
	else:
		_place.add_child(_no_hq())
	_clear(_lessons)
	if _alliance.get("lessons") is Dictionary:
		_lessons.add_child(_lessons_card(pays))

func _draw_level() -> void:
	var lang := Fmt.lang()
	var s := AllianceBuildingsModel.level_summary(_alliance)
	_title.text = "%s · %s" % [Loc.t("together.village"), Loc.t("together.levelShort", {"level": Fmt.amount(lang, s["level"])})]
	var levels: Array = Balance.data()["allianceLevels"]
	var from := int(levels[clampi(int(s["level"]) - 1, 0, levels.size() - 1)]["donationPoints"])
	var top := int(s["next_points"]) < 0
	_level_bar.total = 1.0 if top else maxf(1.0, float(int(s["next_points"]) - from))
	_level_bar.parts = [[1.0 if top else float(int(s["points"]) - from), LEARNED]]
	_level_bar.queue_redraw()
	_next.text = Loc.t("alliance.buildings.topLevel") if top else Loc.t("alliance.buildings.nextLevel", {"points": Fmt.amount(lang, int(s["next_points"]) - int(s["points"])), "level": Fmt.amount(lang, int(s["level"]) + 1)})
	_next.text += " · " + Loc.t("alliance.buildings.slotsLine", {"used": Fmt.amount(lang, s["slots_used"]), "total": Fmt.amount(lang, s["slots_total"])})

func _leader() -> bool:
	return String(_alliance.get("myRank", "")) == "leader"

func _no_hq() -> Control:
	var card := UiKit.section("base", Loc.t("together.noHq"))
	UiKit.card_body(card).add_child(UiKit.label(Loc.t("together.noHqLeader" if _leader() else "together.noHqMember"), UiKit.BODY, HudTheme.TEXT, false, true))
	if _leader():
		UiKit.card_body(card).add_child(_button(Loc.t("together.place"), "hq", ""))
	return card

## The tapped place: what stands there, what every member gets from it now and from its next level, and the one thing to do about it.
func _building_card(id: String) -> Control:
	var lang := Fmt.lang()
	var b := _built(id)
	var level := int(b.get("level", 1 if String(b.get("status", "")) == AllianceBuildingsModel.STATUS_DONE else 0)) if not b.is_empty() else 0
	var card := UiKit.card()
	var body := UiKit.card_body(card)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	head.add_child(PlacePicture.new(MapArt.ally_piece(id, maxi(level, 1)), 74.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", roundi(HudTheme.px(2)))
	words.add_child(UiKit.label(Loc.t("alliance.buildingDef.%s.name" % id), UiKit.BODY + 2.0, HudTheme.BUTTON_TEXT, true, true))
	var state := Loc.t("together.empty")
	if not b.is_empty():
		if AllianceBuildingsModel.marker_state(b) == AllianceBuildingsModel.MARKER_INACTIVE:
			state = Loc.t("alliance.buildings.status.inactive")
		elif String(b["status"]) == AllianceBuildingsModel.STATUS_BUILDING:
			state = Loc.t("together.raising", {"level": Fmt.amount(lang, level + 1)}) if level > 0 else Loc.t("together.building")
		else:
			state = Loc.t("together.levelShort", {"level": Fmt.amount(lang, level)})
	words.add_child(UiKit.label(state, UiKit.SMALL + 0.5, HudTheme.RING, true, true))
	words.add_child(UiKit.label(AllianceBuildingsModel.effect_text(id, maxi(level, 1)), UiKit.BODY, HudTheme.TEXT, false, true))
	head.add_child(words)
	body.add_child(head)
	if b.is_empty():
		_empty_place(body, id)
	elif String(b["status"]) == AllianceBuildingsModel.STATUS_BUILDING:
		_under_way(body, b)
	else:
		_standing(body, b, level)
	return card

func _empty_place(body: VBoxContainer, id: String) -> void:
	var s := AllianceBuildingsModel.level_summary(_alliance)
	var need := AllianceBuildingsModel.first_need(id)
	body.add_child(UiKit.chips(need.keys().filter(func(r: String) -> bool: return int(need[r]) > 0).map(func(r: String) -> Control: return UiKit.cost_chip(r, Fmt.amount(Fmt.lang(), need[r]), false))))
	if int(s["slots_used"]) >= int(s["slots_total"]):
		body.add_child(UiKit.label(Loc.t("together.emptyHint"), UiKit.SMALL + 0.5, MUTED, false, true))
	elif _leader():
		body.add_child(_button(Loc.t("together.place"), "build", id))
	else:
		body.add_child(UiKit.label(Loc.t("together.noHqMember"), UiKit.SMALL + 0.5, MUTED, false, true))

func _under_way(body: VBoxContainer, b: Dictionary) -> void:
	var lang := Fmt.lang()
	var p := AllianceBuildingsModel.progress(b)
	if AllianceBuildingsModel.finish_at(b) > 0.0:
		# Everyone is there: only the time counts now.
		body.add_child(UiKit.fact("hammer", Loc.t("together.atIt")))
		var bar := SegmentBar.new(1.0, [[0.0, FILLED]])
		body.add_child(bar)
		var left := UiKit.label("", UiKit.BODY, HudTheme.RING, true)
		body.add_child(left)
		_running.append(func(now: float) -> void:
			left.text = Loc.t("together.doneIn", {"time": Fmt.duration(maxf(0.0, AllianceBuildingsModel.finish_at(b) - now))})
			bar.parts = [[AllianceBuildingsModel.built_share(b, now), FILLED]]
			bar.queue_redraw())
		return
	for line: Array in [["progressDonation", p["donation_given"], p["donation_total"], p["donation_fraction"]], ["progressWorkers", p["workers"], p["workers_need"], p["workers_fraction"]]]:
		body.add_child(UiKit.label(Loc.t("alliance.buildings." + String(line[0]), {"count": Fmt.amount(lang, line[1]), "max": Fmt.amount(lang, line[2])}), UiKit.SMALL + 0.5, HudTheme.TEXT))
		body.add_child(SegmentBar.new(1.0, [[clampf(float(line[3]), 0.0, 1.0), FILLED]]))
	if int(p["workers_on_way"]) > 0:
		var coming := UiKit.label("", UiKit.SMALL + 0.5, HudTheme.RING, true, true)
		body.add_child(coming)
		var last := 0.0
		for m: Variant in b.get("marches", []) if b.get("marches") is Array else []:
			last = maxf(last, float(m["arriveAt"]))
		_running.append(func(now: float) -> void: coming.text = Loc.t("together.comingIn", {"count": Fmt.amount(lang, p["workers_on_way"]), "time": Fmt.duration(maxf(0.0, last - now))}))
	if WireCheck.is_num(b.get("buildMs")):
		body.add_child(UiKit.label(Loc.t("together.takes", {"time": Fmt.duration(float(b["buildMs"]))}), UiKit.SMALL, MUTED, false, true))
	if AllianceBuildingsModel.can_donate(b):
		body.add_child(_button(Loc.t("alliance.buildings.donate"), "donate", String(b["building"])))
	elif AllianceBuildingsModel.can_send_workers(b):
		body.add_child(_button(Loc.t("alliance.buildings.sendWorkers"), "workers", String(b["building"])))

func _standing(body: VBoxContainer, b: Dictionary, level: int) -> void:
	var lang := Fmt.lang()
	var id := String(b["building"])
	var lock := AllianceBuildingsModel.raise_lock(b, int(_alliance.get("level", 1)))
	if lock == "top":
		body.add_child(UiKit.label(Loc.t("together.top"), UiKit.SMALL + 0.5, MUTED, false, true))
		return
	body.add_child(UiKit.label(Loc.t("together.next", {"level": Fmt.amount(lang, level + 1), "effect": AllianceBuildingsModel.effect_text(id, level + 1)}), UiKit.SMALL + 0.5, Color("9cc25a"), false, true))
	if lock == "alliance":
		body.add_child(UiKit.label(Loc.t("together.needAlliance", {"level": Fmt.amount(lang, level + 1)}), UiKit.SMALL + 0.5, MUTED, false, true))
	elif _leader():
		body.add_child(_button(Loc.t("together.raise", {"level": Fmt.amount(lang, level + 1)}), "raise", id))
	else:
		body.add_child(UiKit.label(Loc.t("together.leaderRaises"), UiKit.SMALL + 0.5, MUTED, false, true))

## The lessons: how far each is, what it gives every member, and Give while the day still allows it.
func _lessons_card(pays: bool) -> Control:
	var lang := Fmt.lang()
	var left := AllianceHomeModel.gives_left(_alliance)
	var card := UiKit.section("book", Loc.t("together.lessons"))
	UiKit.section_value(card, Loc.t("together.givesLeft", {"count": Fmt.amount(lang, left), "max": Fmt.amount(lang, int(Balance.data()["allianceGive"]["perDay"]))}))
	var body := UiKit.card_body(card)
	body.add_child(UiKit.label(Loc.t("together.lessonsHint"), UiKit.SMALL + 0.5, MUTED, false, true))
	var cost := AllianceHomeModel.give_cost(_hq)
	body.add_child(UiKit.chips(cost.keys().map(func(r: String) -> Control: return UiKit.cost_chip(r, Fmt.amount(lang, cost[r]), float(_held.get(r, 0.0)) < float(cost[r])))))
	for id: String in Balance.data()["allianceLessonIds"]:
		body.add_child(_lesson_row(AllianceHomeModel.lesson(_alliance, id), left > 0, pays))
	return card

func _lesson_row(l: Dictionary, may: bool, pays: bool) -> Control:
	var lang := Fmt.lang()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	var icon := HudIcon.new(PerkText.icon(l["stat"]), 34.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", roundi(HudTheme.px(1)))
	words.add_child(UiKit.label("%s · %s" % [Loc.t("together.lesson." + String(l["id"])), Fmt.amount(lang, l["level"])], UiKit.BODY, HudTheme.BUTTON_TEXT, true, true))
	var done: bool = l["next"] < 0
	words.add_child(UiKit.label(PerkText.line(l["stat"], l["value"] if int(l["level"]) > 0 else l["then"]), UiKit.SMALL, HudTheme.TEXT if int(l["level"]) > 0 else MUTED, false, true))
	words.add_child(SegmentBar.new(1.0 if done else float(int(l["next"]) - int(l["from"])), [[1.0 if done else float(int(l["points"]) - int(l["from"])), LEARNED]]))
	words.add_child(UiKit.label(Loc.t("together.lessonDone") if done else Loc.t("together.lessonLeft", {"count": Fmt.amount(lang, int(l["next"]) - int(l["points"])), "level": Fmt.amount(lang, int(l["level"]) + 1)}), UiKit.SMALL - 0.5, MUTED, false, true))
	row.add_child(words)
	if not done:
		var give := Button.new()
		give.text = Loc.t("together.give")
		give.focus_mode = Control.FOCUS_NONE
		give.mouse_filter = Control.MOUSE_FILTER_PASS
		give.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		give.custom_minimum_size = Vector2(74.0, UiKit.TAP) * HudTheme.SCALE
		HudTheme.dress(give, "green")
		give.disabled = not may or not pays
		give.pressed.connect(func() -> void:
			give.disabled = true
			lesson_given.emit(String(l["id"])))
		row.add_child(give)
	return row

func _button(text: String, kind: String, id: String) -> Button:
	var button := UiKit.primary_button(text)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(func() -> void: action_requested.emit(kind, id))
	return button

static func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
