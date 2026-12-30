class_name LanternPanel
extends VBoxContainer
## The Lanterns part of the village: the army on its way to one of them, how many stand and how many more there may be, the next one to
## place, and a row for each. It draws what the alliance view holds and asks for every action; the server decides.

## kind: "build" (place the next), "donate", "workers", "raise".
signal action_requested(kind: String, building: String)
signal look_requested(tile: Vector2i)

const RED := Color("d9644a")
const LIT := Color("ffce5c")

var _raid_left: Label
var _raid_at := 0.0

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(HudTheme.px(8)))

func show_alliance(alliance: Dictionary, now: float) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_raid_left = null
	var raid := LanternModel.raid(alliance, now)
	if not raid.is_empty():
		add_child(_raid_card(raid, now))
	add_child(_head(alliance))
	var posts := LanternModel.posts(alliance)
	if not posts.is_empty():
		var card := UiKit.card()
		var body := UiKit.card_body(card)
		for i in posts.size():
			if i > 0:
				body.add_child(UiKit.divider())
			body.add_child(_row(alliance, posts[i], String(raid.get("post", "")) == String(posts[i]["building"])))
		add_child(card)

func tick(now: float) -> void:
	if _raid_left != null:
		_raid_left.text = Loc.t("together.lantern.raidIn", {"time": Fmt.duration(maxf(0.0, _raid_at - now))})

func _raid_card(raid: Dictionary, now: float) -> Control:
	var lang := Fmt.lang()
	var card := UiKit.section("alarm", Loc.t("together.lantern.raid"))
	var body := UiKit.card_body(card)
	_raid_at = raid["at"]
	_raid_left = UiKit.label("", UiKit.BODY + 1.0, RED.lightened(0.25), true)
	body.add_child(_raid_left)
	tick(now)
	body.add_child(UiKit.label(Loc.t("together.lantern.raidDone" if raid["held"] else "together.lantern.raidHint"), UiKit.BODY, HudTheme.TEXT, false, true))
	body.add_child(UiKit.label(Loc.t("together.lantern.raidWins", {"count": Fmt.amount(lang, raid["wins"]), "max": Fmt.amount(lang, raid["need"])}), UiKit.SMALL + 0.5, HudTheme.TEXT_SECOND, true))
	body.add_child(SegmentBar.new(float(raid["need"]), [[float(raid["wins"]), Color("7d9a3a")]]))
	var look := UiKit.primary_button(Loc.t("together.lantern.look"))
	look.mouse_filter = Control.MOUSE_FILTER_PASS
	look.pressed.connect(func() -> void: look_requested.emit(Vector2i(int(raid["x"]), int(raid["y"]))))
	body.add_child(look)
	return card

func _head(alliance: Dictionary) -> Control:
	var lang := Fmt.lang()
	var standing := LanternModel.posts(alliance).size()
	var card := UiKit.section("lantern", Loc.t("together.lantern.title"))
	UiKit.section_value(card, Loc.t("together.lantern.count", {"count": Fmt.amount(lang, standing), "max": Fmt.amount(lang, LanternModel.room_for(alliance))}))
	var body := UiKit.card_body(card)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	top.add_child(PlacePicture.new(MapArt.ally_piece("lantern_1", 1), 78.0))
	var words := UiKit.label(Loc.t("together.lantern.hint"), UiKit.BODY, HudTheme.TEXT, false, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(words)
	body.add_child(top)
	var leader := String(alliance.get("myRank", "")) == "leader"
	if not alliance.get("hq") is Dictionary:
		body.add_child(_quiet(Loc.t("together.noHqLeader" if leader else "together.noHqMember")))
	elif not LanternModel.may_place(alliance):
		body.add_child(_quiet(Loc.t("together.lantern.full")))
	else:
		var need := AllianceBuildingsModel.first_need(AllianceBuildingsModel.LANTERN)
		body.add_child(UiKit.chips(need.keys().filter(func(r: String) -> bool: return int(need[r]) > 0).map(func(r: String) -> Control: return UiKit.cost_chip(r, Fmt.amount(lang, need[r]), false))))
		if leader:
			body.add_child(_button(Loc.t("together.lantern.place"), "build", AllianceBuildingsModel.LANTERN))
		else:
			body.add_child(_quiet(Loc.t("together.lantern.leader")))
	return card

func _row(alliance: Dictionary, b: Dictionary, threatened: bool) -> Control:
	var lang := Fmt.lang()
	var id := String(b["building"])
	var level := int(b.get("level", 0))
	var state := AllianceBuildingsModel.marker_state(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	row.add_child(PlacePicture.new(MapArt.ally_piece(id, level), 52.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", roundi(HudTheme.px(1)))
	words.add_child(UiKit.label(AllianceBuildingsModel.name_of(id), UiKit.BODY + 1.0, HudTheme.BUTTON_TEXT, true, true))
	var line := Loc.t("together.lantern.lit", {"level": Fmt.amount(lang, level)})
	var colour := LIT
	if threatened:
		line = Loc.t("together.raidCard")
		colour = RED.lightened(0.25)
	elif state == AllianceBuildingsModel.MARKER_INACTIVE:
		line = Loc.t("together.lantern.cut")
		colour = HudTheme.TEXT_SECOND
	elif state == AllianceBuildingsModel.MARKER_BUILDING:
		line = Loc.t("together.raising", {"level": Fmt.amount(lang, level + 1)}) if level > 0 else Loc.t("together.building")
		colour = HudTheme.RING
	words.add_child(UiKit.label(line, UiKit.SMALL + 0.5, colour, true, true))
	row.add_child(words)
	if AllianceBuildingsModel.can_donate(b):
		row.add_child(_small(Loc.t("alliance.buildings.donate"), "green", action_requested.emit.bind("donate", id)))
	elif AllianceBuildingsModel.can_send_workers(b):
		row.add_child(_small(Loc.t("alliance.buildings.sendWorkers"), "green", action_requested.emit.bind("workers", id)))
	elif String(alliance.get("myRank", "")) == "leader" and AllianceBuildingsModel.raise_lock(b, int(alliance.get("level", 1))) == "":
		row.add_child(_small(Loc.t("together.lantern.raise"), "green", action_requested.emit.bind("raise", id)))
	else:
		row.add_child(_small(Loc.t("together.lantern.look"), "wood", look_requested.emit.bind(Vector2i(int(b["x"]), int(b["y"])))))
	return row

static func _quiet(text: String) -> Label:
	return UiKit.label(text, UiKit.SMALL + 0.5, HudTheme.TEXT_SECOND, false, true)

func _small(text: String, look: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(74.0, UiKit.TAP) * HudTheme.SCALE
	HudTheme.dress(button, look)
	button.pressed.connect(act)
	return button

func _button(text: String, kind: String, id: String) -> Button:
	var button := UiKit.primary_button(text)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(func() -> void: action_requested.emit(kind, id))
	return button
