class_name TilePanel
extends PanelContainer
## The sheet over the map for the tapped tile: your camp, another camp, an alliance HQ, a target (name, level, defenders, the
## rally-only note, the Send march, Start rally and Join rally buttons), a resource site (what it yields, its holder, the Harvest or
## Recall button) or just land (its terrain). It draws TileModel.view and sends nothing itself: the buttons ask the screen to open a
## sheet or to recall a march. It takes input, so a press on it never reaches the map, and it redraws only when what it shows changes.

signal closed
## "Send the best" on a target: the lookouts' march goes at once.
signal quick_requested(npc: Dictionary)
## The Send march button on a target: the snapshot's entry for it ({id, kind, level, x, y, region}).
signal march_requested(npc: Dictionary)
## Start rally on a target (leader or officer) and Join rally on a rally gathering at it (any member).
## Place or move the alliance HQ on the shown land tile (the leader only).
signal hq_requested(tile: Vector2i)
signal rally_start_requested(npc: Dictionary)
signal rally_join_requested(npc: Dictionary, rally: Dictionary)
## Harvest on a free resource site (the snapshot's entry for it).
signal harvest_requested(site: Dictionary)
## Help on a village: the aid sheet opens for it.
signal aid_requested(village: Dictionary)
## Recall on your harvest march at the site, by the march's id.
signal recall_requested(march_id: String)

const ICON := 56.0

var _tile := Vector2i(-1, -1)
var _key := ""
var _rallies: Array = []
var _rank := ""
var _now := 0.0
var _snapshot: Dictionary = {}
var _marches: Array = []
var _state: Dictionary = {}
## Why the last HQ placement here was refused (a reason code), shown under the button until another tile is shown.
var _notice := ""
var _body := VBoxContainer.new()
## How long raiders' victims hold out, counted down in place. Null when the sheet has none.
var _countdown: Label

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_theme_stylebox_override("panel", HudTheme.sheet(21.0, 19.0))
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	add_child(_body)

## Shows the panel for a tile (and forgets what was drawn).
func show_tile(tile: Vector2i) -> void:
	_tile = tile
	_notice = ""
	_key = ""
	visible = tile.x >= 0

func hide_tile() -> void:
	show_tile(Vector2i(-1, -1))

func tile() -> Vector2i:
	return _tile

## The player's own fighters at home and what their heroes are worth (DangerModel.strength); set before update_view.
var home := {}
var worth := {}
## Fighters sent from this card leave from the expedition's tents (ExpeditionModel.leaves_from_tents).
var from_tents := false
## "Leave from the camp" or "from the tents": the player chose the other of the two.
signal front_switched
## Whether there is another place to leave from.
var two_fronts := false
## What moving is about, set before update_view: {can_move (this tile takes a camp), can_pitch (and there is no expedition out), to_alliance (the
## alliance has ground to move to), abroad, sheltered (the player's own camp)}.
var ground := {}
## Move the whole camp to the shown tile; pitch an expedition's tents on it; move the camp onto the alliance's ground.
signal move_requested(tile: Vector2i)
signal tents_requested(tile: Vector2i)
signal alliance_move_requested
signal call_home_requested
## A quick march is being sent.
var sending := false

## Call every frame while a tile is selected: the snapshot, the terrain under the tile, the player's own alliance name (or ""), their rank in
## it ("" for none), the synced server time in ms (a rally stops being joinable when its gathering ends) and the player's marches (a
## harvest's Recall shows only while it is at its site).
## About the free region the tile is in ({text, danger}, MapLifeModel.region_line), or {}; set before update_view.
var region_line := {}
## The name of the region the tile is in, and the sight that stands on it (Sights) or {}; set before update_view.
var region := ""
## The map's landmark flags (WorldMap.flags), so no hall is offered on water.
var flags := PackedByteArray()
var sight := {}

func update_view(snapshot: Dictionary, terrain: String, own_alliance_name: String, rank := "", now_ms := 0.0, marches: Array = [], state: Dictionary = {}) -> void:
	if not visible:
		return
	_state = state
	_rank = rank
	_now = now_ms
	_rallies = snapshot.get("rallies", [])
	_marches = marches
	_snapshot = snapshot
	var info := TileModel.info(snapshot, _tile.x, _tile.y, terrain)
	if _countdown != null:
		_countdown.text = _holds_out(float(info["npc"].get("until", 0.0)) if info["kind"] == "npc" else 0.0)
	var key := _signature(info, own_alliance_name)
	if key == _key:
		return
	_key = key
	_render(info, own_alliance_name)

## Says why placing the HQ here was refused.
func show_notice(reason: String) -> void:
	_notice = reason
	_key = ""

func refresh() -> void:
	_key = ""

func _signature(info: Dictionary, alliance_name: String) -> String:
	var what: Array = [info["kind"], info["terrain"]]
	for k in ["base", "hq", "npc", "site", "village", "neighbour", "liberation"]:
		if info.has(k):
			what.append(JSON.stringify(info[k]))
	if info["kind"] == "empty":
		what.append("%s|%s|%s" % [TileModel.can_place_hq(_rank), TileModel.hq_button_key(_snapshot), _notice])
	if info["kind"] == "neighbour":
		what.append("%d|%s" % [NeighbourModel.helps(_state, int(info["neighbour"]["ally"])), float(info["neighbour"].get("hurtUntil", 0.0)) > _now])
	if info["kind"] == "site":
		what.append("%s|%s" % [TileModel.site_holder(info["site"], _marches, _now), TileModel.recall_march(info["site"], _marches, _now)])
	if info["kind"] == "village":
		var vid := String(info["village"]["id"])
		what.append("%s|%d" % [JSON.stringify(VillageModel.record(_state, vid)), VillageModel.level_of(VillageModel.trust(_state, vid, _now))])
	if info["kind"] == "npc":
		what.append(str(RallyModel.can_start(_rank)))
		what.append("%s|%s|%s|%s" % [home, worth, sending, "%s%s" % [from_tents, two_fronts]])
		what.append(str(LadderModel.beaten(_state).has(int(info["npc"]["level"]))))
		for r: Dictionary in RallyModel.open_at(_rallies, String(info["npc"]["id"]), _now):
			what.append(RallyModel.row_key(r, _now))
	if (info.get("base", {}) as Dictionary).has("tents"):
		var e := ExpeditionModel.of(_state)
		what.append("%d|%s|%s|%d" % [ExpeditionModel.fighters(e), _notice, ExpeditionModel.phase(e, _now), ceili(ExpeditionModel.left(e, _now) / 60000.0)])
	if info["kind"] in ["empty", "own"]:
		what.append(str(ground))
	what.append(str(region_line))
	what.append(region + String(sight.get("id", "")))
	return "%s|%s|%s|%s|%s" % [TranslationServer.get_locale(), Loc.background_id, str(_tile), alliance_name, "|".join(what.map(func(v: Variant) -> String: return str(v)))]

## What the lookouts see of a target, and the plan that suits it.
func _lookouts(npc: Dictionary) -> Control:
	var stands := TacticModel.posture(String(npc["id"]), String(npc["kind"]))
	return UiKit.chips([UiKit.stat_chip("search", Loc.t("posture." + stands)), UiKit.stat_chip("power", Loc.t("tactic.%s.name" % TacticModel.best(stands))), UiKit.stat_chip("troop_" + KindModel.best(stands), Loc.t("troop.%s.name" % KindModel.best(stands)))])

static func _time(ms: float) -> String:
	return Fmt.duration(maxf(ms, 0.0))

func _holds_out(until: float) -> String:
	return Loc.t("neighbour.holdsOut", {"time": _time(until - _now)})

## A neighbouring camp: whose it is, its fighters, and how the player stands with them.
func _neighbour_card(c: Dictionary) -> Control:
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	var lang := Fmt.lang()
	var ally := int(c["ally"])
	var times := NeighbourModel.helps(_state, ally)
	var step := NeighbourModel.standing(times)
	v.add_child(UiKit.chips([UiKit.stat_chip("power", Loc.t("neighbour.fighters", {"count": Fmt.amount(lang, int(c["fighters"]))})), UiKit.stat_chip("support", Loc.t("neighbour.helped", {"count": Fmt.amount(lang, times)}))]))
	v.add_child(UiKit.label(Loc.t("neighbour.standing.%d" % step), UiKit.BODY + 1.0, NeighbourModel.color(ally).lightened(0.25), true, true))
	var from: Array = Balance.data()["neighbours"]["standingFrom"]
	var next := NeighbourModel.to_next(times)
	if next > 0:
		var part := float(times - int(from[step])) / float(int(from[step + 1]) - int(from[step]))
		v.add_child(SegmentBar.new(float(from.size() - 1), [[step + part, NeighbourModel.color(ally)]]))
		v.add_child(UiKit.label(Loc.t("neighbour.next", {"count": Fmt.amount(lang, next), "standing": Loc.t("neighbour.standing.%d" % (step + 1))}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	return card

## Raiders at a neighbour's gate: how long it holds, and what its people will give.
func _raiders_card(npc: Dictionary) -> Control:
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	_countdown = UiKit.label(_holds_out(float(npc["until"])), UiKit.BODY + 1.0, HudTheme.LACKING, true, true)
	v.add_child(_countdown)
	v.add_child(UiKit.label(Loc.t("neighbour.thanks"), UiKit.SMALL + 1.0, HudTheme.GOLD, true))
	v.add_child(RewardChips.build(MissionsModel.reward_items(NeighbourModel.thanks(int(npc["level"])))))
	return card

## The free region's time stands on the freed fortress's own card; only when the army is close does the player's camp say it too. On every
## card of a free region it was one green line all over the map.
static func tells_region(kind: String, line: Dictionary) -> bool:
	return not line.is_empty() and (kind == "freed" or (kind == "own" and bool(line["danger"])))

func _render(info: Dictionary, own_alliance_name: String) -> void:
	_countdown = null
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var v := TileModel.view(info, _tile.x, _tile.y, own_alliance_name, _marches, _now, _state)
	if info["kind"] == "empty" and not sight.is_empty():
		info["sight"] = sight["id"]
		v["title"] = Sights.title(String(sight["id"]))
		v["desc"] = Sights.about(String(sight["id"]))
	_body.add_child(_head(info, v))
	if tells_region(String(info["kind"]), region_line):
		_body.add_child(UiKit.label("⚑ " + String(region_line["text"]), UiKit.BODY, HudTheme.LACKING if region_line["danger"] else Color("9cc25a"), true, true))
	for line: String in _about(v):
		_body.add_child(UiKit.label(line, UiKit.BODY, HudTheme.TEXT, false, true))
	if info["kind"] == "site":
		_body.add_child(_site_chips(info["site"], v["lines"]))
	if info["kind"] == "neighbour":
		_body.add_child(_neighbour_card(info["neighbour"]))
	if info["kind"] == "freed":
		for line: String in v["lines"]:
			_body.add_child(UiKit.fact("victory", line, HudTheme.TEXT))
	if info["kind"] == "npc" and not (info.get("besieged", {}) as Dictionary).is_empty():
		_body.add_child(_raiders_card(info["npc"]))
	if info["kind"] == "village":
		_body.add_child(_village_card(info["village"], v["lines"]))
	var danger: Dictionary = DangerModel.of(info["npc"], home, worth) if info["kind"] == "npc" else {}
	if not danger.is_empty():
		_body.add_child(DangerBar.new(danger))
		_body.add_child(_lookouts(info["npc"]))
	elif v.has("fighters"):
		# Who is in the tents: they are a march like any other.
		_body.add_child(troop_chips(v["fighters"]))
	elif v["defenders"] is Dictionary:
		var defence := HBoxContainer.new()
		defence.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
		var word := UiKit.label(Loc.t("map.defenders"), UiKit.SMALL + 1.0, HudTheme.RING, true)
		word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		defence.add_child(word)
		var troops := troop_chips(v["defenders"])
		troops.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		defence.add_child(troops)
		_body.add_child(defence)
		if not v["rally_only"] and info["kind"] == "npc" and not Loc.era_id == "modern":
			_body.add_child(_lookouts(info["npc"]))
	if info["kind"] == "npc" and (info.get("besieged", {}) as Dictionary).is_empty() and not LadderModel.beaten(_state).has(int(info["npc"]["level"])):
		var prize := LadderModel.first_win(int(info["npc"]["level"]))
		if not prize.is_empty():
			_body.add_child(UiKit.label(Loc.t("search.firstWin"), UiKit.SMALL + 1.0, HudTheme.GOLD, true))
			_body.add_child(RewardChips.build(prize))
	if v["rally_only"]:
		_body.add_child(UiKit.warning(Loc.t("rally.needed")))
	if _notice != "":
		_body.add_child(UiKit.warning(Loc.t("reason." + _notice)))
	if info["kind"] == "own" and not v["call_home"] and ground.get("abroad", false):
		_body.add_child(UiKit.fact("victory", Loc.t("world.sheltered")) if ground.get("sheltered", false) else UiKit.warning(Loc.t("world.lossNow")))
	if v["can_march"] and two_fronts:
		_body.add_child(UiKit.fact("troop_infantry", Loc.t("world.fromTents" if from_tents else "world.fromCamp"), HudTheme.GOLD))
	var actions := _actions(info, v)
	if actions.get_child_count() > 0:
		_body.add_child(actions)
	else:
		actions.free()

## The medallion of what is here, its name and level, where it is, and the close button.
func _head(info: Dictionary, v: Dictionary) -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(11)))
	var picture := PlacePicture.of_tile(info)
	if picture != null:
		head.add_child(picture)
	else:
		var icon := HudIcon.new(icon_of(info), ICON)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", roundi(HudTheme.px(1)))
	var title := UiKit.label(String(v["title"]), UiKit.TITLE, HudTheme.TEXT, true, true)
	words.add_child(title)
	# Two pieces, so a long region name gives the coordinates a line of their own.
	var facts: Array = [UiKit.label(String(v["coords"]), UiKit.SMALL, HudTheme.TEXT_SECOND)]
	if region != "":
		facts.push_front(UiKit.label(region + "  ·", UiKit.SMALL, HudTheme.TEXT_SECOND))
	var across := MapGround.span_of("sight", {}) if not sight.is_empty() and info["kind"] == "empty" else TileModel.span_of(info)
	if across > 0:
		facts.append(UiKit.label("·  " + Loc.t("map.squares" if across > 1 else "map.square", {"count": Fmt.amount(Fmt.lang(), across)}), UiKit.SMALL, HudTheme.TEXT_SECOND))
	if int(v["level"]) >= 0:
		facts.push_front(UiKit.badge(Loc.t("panel.level", {"level": Fmt.amount(Fmt.lang(), v["level"])}), Color("575148")))
	words.add_child(UiKit.chips(facts))
	head.add_child(words)
	head.add_child(UiKit.close_button(func() -> void: closed.emit()))
	return head

## What stands for the thing on a tile.
static func icon_of(info: Dictionary) -> String:
	match info["kind"]:
		"own":
			return "base"
		"camp", "neighbour":
			return "avatar"
		"freed":
			return "victory"
		"hq":
			return "alliance"
		"npc":
			return "npc_" + String(info["npc"]["kind"])
		"site":
			return SitesModel.kind_resource(String(info["site"]["kind"]))
		"village":
			return VillageModel.NEED_ICONS.get(String(info["village"]["need"]), "map")
	return "map"

## The plain sentences: what it is, and the player's own alliance by name (player text, after the translated word, never in a template).
func _about(v: Dictionary) -> Array:
	var out: Array = []
	if String(v["desc"]) != "":
		out.append(String(v["desc"]))
	if String(v["alliance_name"]) != "":
		out.append("%s: %s" % [Loc.t("map.allianceName"), String(v["alliance_name"])])
	return out

## What a village needs today and what it teaches: a card with the need first, since that is what the button answers.
func _village_card(village: Dictionary, lines: Array) -> Control:
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	var t := VillageModel.trust(_state, String(village["id"]), _now)
	var level := VillageModel.level_of(t)
	var icons := village_icons(village, VillageModel.helped_today(_state, village), lines.size())
	for i in range(1, lines.size()):
		v.add_child(UiKit.fact(icons[i], String(lines[i]), HudTheme.TEXT if i < 3 else HudTheme.TEXT_SECOND))
	v.add_child(UiKit.divider())
	v.add_child(UiKit.label(String(lines[0]), UiKit.SMALL, HudTheme.TEXT_SECOND))
	# One step per level of trust, the one being earned part full.
	var bar := SegmentBar.new(float(VillageModel.max_level()), [[float(level) + (VillageModel.level_progress(t) if level < VillageModel.max_level() else 0.0), Color("7d9a3a")]])
	v.add_child(bar)
	return card

## An icon for each of a village's lines (TileModel): its trust, the need and how to answer it, then what it teaches.
static func village_icons(village: Dictionary, helped: bool, count: int) -> Array[String]:
	var need := String(VillageModel.NEED_ICONS.get(String(village["need"]), "info"))
	var out: Array[String] = ["support"]
	if helped:
		out.append("victory")
	else:
		out.append_array([need, "marches"] as Array[String])
		if village["need"] == "protection":
			out.append("search")
	out.append("book")
	while out.size() < count:
		out.append("clock")
	return out

## A site's lines (what it yields, how fast, who holds it) as chips.
func _site_chips(site: Dictionary, lines: Array) -> Control:
	return UiKit.chips([
		UiKit.stat_chip(SitesModel.kind_resource(String(site["kind"])), String(lines[0])),
		UiKit.stat_chip("clock", String(lines[1])),
		UiKit.stat_chip("marches", String(lines[2])),
	])

## Troops as their medallions and counts, the ones there are none of left out.
static func troop_chips(troops: Dictionary) -> HFlowContainer:
	var out: Array = []
	for id: String in Balance.data()["troopIds"]:
		if int(troops.get(id, 0)) > 0:
			out.append(UiKit.stat_chip("troop_" + id, Fmt.amount(Fmt.lang(), int(troops[id]))))
	return UiKit.chips(out)

## The buttons, side by side while they fit: the main one in green, the rest in wood.
func _actions(info: Dictionary, v: Dictionary) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", roundi(HudTheme.px(8)))
	row.add_theme_constant_override("v_separation", roundi(HudTheme.px(6)))
	if v["can_march"]:
		var danger := DangerModel.of(info["npc"], home, worth)
		# A fight that can be won leaves in one tap; choosing is there for who wants it.
		if not danger.is_empty() and danger["tone"] != "hard":
			var quick := _action(row, Loc.t("march.sending") if sending else Loc.t("danger.quick"), "green", func() -> void: quick_requested.emit(info["npc"]))
			quick.disabled = sending
			quick.size_flags_stretch_ratio = 1.7
		_action(row, Loc.t("danger.choose") if row.get_child_count() > 0 else Loc.t("map.sendMarch"), "wood" if row.get_child_count() > 0 or not danger.is_empty() else "green", func() -> void: march_requested.emit(info["npc"]))
	if info["kind"] == "empty" and sight.is_empty() and TileModel.can_place_hq(_rank) and MapMath.base_site_ok(int(_snapshot.get("terrainSeed", 0)), int(_snapshot.get("size", 0)), _tile.x, _tile.y, _snapshot.get("zones", []), flags):
		if not ground.get("hq_fits", true):
			_body.add_child(UiKit.label(Loc.t("map.hqNeeds", {"count": Fmt.amount(Fmt.lang(), MapGround.span_of("hq", {}))}), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true))
	if info["kind"] == "empty" and sight.is_empty() and ground.get("hq_fits", true) and TileModel.can_place_hq(_rank) and MapMath.base_site_ok(int(_snapshot.get("terrainSeed", 0)), int(_snapshot.get("size", 0)), _tile.x, _tile.y, _snapshot.get("zones", []), flags):
		var place := _action(row, Loc.t(TileModel.hq_button_key(_snapshot)), "green", func() -> void:
			_notice = ""
			hq_requested.emit(_tile))
		place.pressed.connect(func() -> void: place.disabled = true)
	if info["kind"] == "empty" and ground.get("can_move", false):
		_action(row, Loc.t("world.move"), "wood", func() -> void: move_requested.emit(_tile))
		if ground.get("can_pitch", false):
			_action(row, Loc.t("world.expedition"), "blue", func() -> void: tents_requested.emit(_tile))
	if v["to_alliance"] and ground.get("to_alliance", false):
		_action(row, Loc.t("world.moveAlliance"), "blue", func() -> void: alliance_move_requested.emit())
	if v["can_march"] and two_fronts:
		_action(row, Loc.t("world.leaveFromCamp" if from_tents else "world.leaveFromTents"), "wood", func() -> void: front_switched.emit())
	if v["call_home"]:
		var home_call := _action(row, Loc.t("world.callHome"), "blue", func() -> void: call_home_requested.emit())
		home_call.pressed.connect(func() -> void: home_call.disabled = true)
	if v["can_aid"]:
		_action(row, Loc.t("village.help"), "green", func() -> void: aid_requested.emit(info["village"]))
	if v["harvest_action"] == "harvest":
		_action(row, Loc.t("harvest.button"), "green", func() -> void: harvest_requested.emit(info["site"]))
	elif v["harvest_action"] == "recall":
		var march := String(v["recall_march"])
		var recall := _action(row, Loc.t("harvest.recall"), "blue", func() -> void: recall_requested.emit(march))
		recall.pressed.connect(func() -> void: recall.disabled = true)
	if info["kind"] == "npc":
		# Joining is for each rally still gathering at it; starting one, for every target (it is the only way at a rally-only one).
		for r: Dictionary in RallyModel.open_at(_rallies, String(info["npc"]["id"]), _now):
			_action(row, Loc.t("rally.join"), "blue", func() -> void: rally_join_requested.emit(info["npc"], r))
		if RallyModel.can_start(_rank):
			_action(row, Loc.t("rally.start"), "wood" if v["can_march"] else "green", func() -> void: rally_start_requested.emit(info["npc"]))
	return row

func _action(row: Container, text: String, kind: String, then: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	button.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 2.0))
	button.add_theme_font_override("font", load(UiKit.BOLD))
	HudTheme.dress(button, kind)
	button.pressed.connect(then)
	row.add_child(button)
	return button
