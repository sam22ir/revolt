class_name VillagePanel
extends ScrollContainer
## The Village tab of the alliance page: how far the alliance is, and four parts to choose from. The village is one picture to tap
## (VillagePicture) with the place that was tapped, what it gives and what it wants; the lanterns, the academy and the shop have panels of
## their own. It draws what the session holds and asks the screen for every action; the server decides.

## kind: "build" (choose its place on the map), "donate", "workers", "raise" or "hq" (choose the headquarters' place).
signal action_requested(kind: String, building: String)
signal lesson_given(id: String)
signal first_marked(id: String)
signal bought(id: String)
signal look_requested(tile: Vector2i)

const PARTS: Array[String] = ["village", "lanterns", "academy", "shop"]

const MUTED := HudTheme.TEXT_SECOND
const FILLED := Color("7d9a3a")
const LEARNED := Color("c79a3a")

var picture := VillagePicture.new()
var chosen := ""
var part := "village"
var lanterns := LanternPanel.new()
var academy := AcademyPanel.new()
var shop := ShopPanel.new()
var _parts := HBoxContainer.new()
var _dots := {}
var _state := {}
var _now := 0.0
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
var _homes := VBoxContainer.new()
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
	_parts.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	var group := ButtonGroup.new()
	for id: String in PARTS:
		_parts.add_child(_part_button(id, group))
	_box.add_child(_parts)
	_homes.add_child(head)
	_homes.add_child(picture)
	_homes.add_child(_place)
	for home: VBoxContainer in [_homes, _place]:
		home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		home.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	for home: Control in [_homes, lanterns, academy, shop]:
		_box.add_child(home)
	lanterns.action_requested.connect(func(kind: String, building: String) -> void: action_requested.emit(kind, building))
	lanterns.look_requested.connect(func(tile: Vector2i) -> void: look_requested.emit(tile))
	academy.lesson_given.connect(func(id: String) -> void: lesson_given.emit(id))
	academy.first_marked.connect(func(id: String) -> void: first_marked.emit(id))
	shop.bought.connect(func(id: String) -> void: bought.emit(id))
	show_part(part)
	picture.picked.connect(choose)

## One of the four parts.
func _part_button(id: String, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.name = id
	button.text = Loc.t("together.rooms." + id)
	button.toggle_mode = true
	button.button_group = group
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	HudTheme.dress(button, "wood", "amber")
	button.pressed.connect(show_part.bind(id))
	_dots[id] = button
	return button

func show_part(id: String) -> void:
	part = id
	for one: String in _dots:
		(_dots[one] as Button).set_pressed_no_signal(one == id)
	_homes.visible = id == "village"
	lanterns.visible = id == "lanterns"
	academy.visible = id == "academy"
	shop.visible = id == "shop"
	scroll_vertical = 0

## Opens the card of a building (or of its empty place); a lantern's is its row among the others.
func choose(id: String) -> void:
	if AllianceBuildingsModel.is_lantern(id):
		show_part("lanterns")
		redraw()
		return
	show_part("village")
	chosen = id
	_key = ""
	_draw_all()

## Draws the tab from the alliance view. `era` is the server's era now, `held` the resources in store, `hq` the player's command post,
## `state` the player's camp (its sparks).
func render(alliance: Dictionary, era: String, held: Dictionary, hq: int, state := {}, now := 0.0) -> void:
	_state = state
	_now = maxf(_now, now)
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
	_now = now
	lanterns.tick(now)
	for set_time: Callable in _running:
		set_time.call(now)

func show_lessons() -> void:
	show_part("academy")

func _buildings() -> Array:
	return (_alliance["buildings"] as Array) if _alliance.get("buildings") is Array else []

func _built(id: String) -> Dictionary:
	for b: Variant in _buildings():
		if b is Dictionary and String(b.get("building", "")) == id:
			return b
	return {}

## The place shown first: one that is being built, else a standing one, else the first of the era.
func _first() -> String:
	var ids := AllianceBuildingsModel.village_ids(_era)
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
	var key := JSON.stringify([Fmt.lang(), _era, chosen, _alliance.get("hq"), _alliance.get("myRank"), _alliance.get("level"), _alliance.get("donationPoints"), _alliance.get("buildingSlots"), _buildings(), _alliance.get("lessons"), _alliance.get("today"), _hq, pays, _alliance.get("raid"), _alliance.get("firstLesson"), _alliance.get("lanternSlots"), _state.get("sparks")])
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
	lanterns.show_alliance(_alliance, _now)
	academy.show_alliance(_alliance, _held, _hq)
	shop.show_alliance(_alliance, _state)
	for id: String in _dots:
		(_dots[id] as Button).text = Loc.t("together.rooms." + id)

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

func _button(text: String, kind: String, id: String) -> Button:
	var button := UiKit.primary_button(text)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(func() -> void: action_requested.emit(kind, id))
	return button

static func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
