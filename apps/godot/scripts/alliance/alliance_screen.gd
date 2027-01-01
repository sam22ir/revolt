class_name AllianceScreen
extends PageFrame
## The Alliance page. Without an alliance: search and join, or found one. In one, four tabs: Home (what wants the player now, rallies, friends' jobs,
## what every member gets, the great fort), Village (VillagePanel), Members (with what one can send them, and Leave) and Chat.
## It draws what the Session holds and sends the player's intents through it; the server decides (names, tags, texts, who may leave).
## The joined view keeps its tabs and the chat's input in place and scrolls inside each tab. Fills the area between the HUD and the tab
## bar and is hidden on the other screens.

const MUTED := HudTheme.TEXT_SECOND
const GOLD := HudTheme.GOLD
const TAB_ICONS := {"home": "alliance", "village": "base", "members": "support", "chat": "chat"}
## Where the parts of the page that were tabs of their own are now.
const MOVED := {"help": "home", "rallies": "home", "fort": "home", "buildings": "village"}
const HELP_ICONS := {"upgrade": "upgrade", "upgrade2": "upgrade", "training": "train", "healing": "wounded"}
const FILLED := Color("7d9a3a")
## A rank's badge.
const RANK_COLOURS := {"leader": Color("8f5f1c"), "officer": Color("305561"), "member": Color("575148")}
const NOTE_SECONDS := 4.0
## Within this many px of the bottom the chat follows a new line.
const STICK_SLOP := 48.0

## The band's back button.
signal home_requested
## Join on a rally row: the rally ({id, leader, target, gatherUntil, ...}); the shell that owns the map opens the troop sheet.
signal rally_join_requested(rally: Dictionary)
## The build sheet asked to pick a building's spot on the map (the shell takes the player to the map and back).
signal pick_map_requested(building: String)
## Show a tile of the map (a lantern, or where the army is going).
signal look_requested(tile: Vector2i)
## The leader wants to choose the headquarters' place: the shell opens the map.
signal place_hq_requested
## Chests to open: the shell shows what is in them and awaits `collect`.
signal chests_requested(title: String, items: Array, collect: Callable)

## Sends a chat line on the alliance socket; false when it is not open (set by the shell).
var send_chat: Callable = func(_text: String) -> bool: return false

var _session: Session
var _view := ""
var _busy := false
var _connected := true
var _search_seq := 0
var _results: Variant = null
var _searching := false
## A confirmation waiting for an answer: {"kind": "kick"|"transfer"|"leave", "handle", "key"}; empty when none.
var _pending := {}
var _tab := "home"
var _stick := true
var _alliance_id := ""
var _note_key := ""
var _note_seq := 0

var _loading := UiKit.label("", UiKit.BODY, MUTED)
var _note := UiKit.label("", UiKit.BODY, HudTheme.BUTTON_TEXT, true, true)
var _search_timer := Timer.new()

var _browse_scroll := ScrollContainer.new()
var _intro := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _search_input := LineEdit.new()
var _results_box := VBoxContainer.new()
var _create_title: Label
var _create_hint := UiKit.label("", UiKit.SMALL, MUTED, false, true)
var _name_label := UiKit.label("", UiKit.SMALL, HudTheme.TEXT)
var _name_input := LineEdit.new()
var _tag_label := UiKit.label("", UiKit.SMALL, HudTheme.TEXT)
var _tag_input := LineEdit.new()
var _create_button := UiKit.primary_button("")

var _joined := VBoxContainer.new()
var _tab_buttons := {}
var _tab_labels := {}
var _chat_badge := UnreadBadge.new()
var _members_scroll := ScrollContainer.new()
var _hq_line := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _rows_box := VBoxContainer.new()
var _leader_note := UiKit.warning("")
## The member whose actions are open, by handle; "" for none.
var _open_member := ""
var _chat_panel := VBoxContainer.new()
var _home_scroll := ScrollContainer.new()
var _cards_box := VBoxContainer.new()
var _cards_key := ""
## The time left of the jobs the cards offer to ask help for, by kind.
var _card_times := {}
var _quiet := EmptyState.new("victory")
var _rallies_head := UiKit.label("", UiKit.BODY + 1.0, HudTheme.RING, true)
var _help_head := UiKit.label("", UiKit.BODY + 1.0, HudTheme.RING, true)
var _perks_card := UiKit.section("effects")
var _perks_fold := ListRow.new("effects", true, 40.0)
var _fort_fold := ListRow.new("npc_fortified_line", true, 40.0)
var _perks_rows := VBoxContainer.new()
var _guards_note := UiKit.note("", "lend_hand")
var _rallies_rows := VBoxContainer.new()
var _village := VillagePanel.new()
var _chat_menu := ChatMenu.new()
## The sheet for one building action (start, donate, send workers); it covers the page.
var _sheet := AllianceBuildingSheet.new()
## The sheet for sending a friend supplies or fighters.
var _friend_sheet := FriendSheet.new()
var _companions_card := UiKit.section("neighbours")
var _companions_rows := VBoxContainer.new()
var _companions_hint := UiKit.label("", UiKit.SMALL + 0.5, MUTED, false, true)
var fort := FortPanel.new()
var _live: LiveService
var _rallies_key := ""
## rally id to its countdown label, while the Rallies tab shows it.
var _rally_timers := {}
var _help_rows := VBoxContainer.new()
var _help_key := ""
## request id to its countdown label, while the Help tab shows it.
var _countdowns := {}
var _status := UiKit.warning("")
var _chat_scroll := ScrollContainer.new()
var _chat_box := VBoxContainer.new()
var _chat_input := LineEdit.new()
var _send_button := Button.new()
var _leave_button := Button.new()
var _confirm_box := KitDialog.new()
var _confirm_label := _confirm_box.message
var _yes_button := _confirm_box.yes
var _no_button := _confirm_box.no
var _offset_min := 0

func _init() -> void:
	super("alliance")
	back_pressed.connect(func() -> void: home_requested.emit())
	# This page scrolls inside its own parts, so the tabs and the chat's input stay put.
	scroll.visible = false

## The phone's back button: closes the open building sheet, if there is one.
func step_back() -> bool:
	var was := _sheet.visible or _friend_sheet.visible or _chat_menu.visible
	_chat_menu.visible = false
	_sheet.close()
	_friend_sheet.close()
	if not was and _joined.visible and _tab == "village":
		return _village.step_back()
	return was

func _ready() -> void:
	_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_loading)
	_build_browse()
	column.add_child(_browse_scroll)
	_build_joined()
	column.add_child(_joined)
	_note.add_theme_stylebox_override("normal", HudTheme.flat(Color("8a3426"), 8.0, HudTheme.BUTTON_INK, 1.6))
	_note.visible = false
	column.add_child(_note)
	add_child(_confirm_box)
	_confirm_box.answered.connect(_on_answered)
	add_child(_sheet)
	add_child(_friend_sheet)
	_search_timer.one_shot = true
	_search_timer.wait_time = AllianceModel.SEARCH_DEBOUNCE_S
	_search_timer.timeout.connect(_run_search)
	add_child(_search_timer)
	_offset_min = ReportTime.device_offset_min()
	visibility_changed.connect(_on_visibility_changed)
	_retranslate()
	_render_state()

## Shown: the views are drawn again and the browse search runs once. Hidden screens do no work (no search, no chat rebuild).
## The fort of the week and the race on it are on the first tab: asked for each time it comes into view.
func _ask_for_the_fort() -> void:
	if _live != null:
		_live.load_fort()
		_live.load_contest()

func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		if _tab == "home":
			_ask_for_the_fort()
		_view = ""
		_stick = true
		_render_state()
	_sync_chat_open()

## Connects the screen to the session it shows.
func setup(session: Session) -> void:
	_session = session
	_sheet.setup(session)
	_friend_sheet.setup(session)
	_village.action_requested.connect(_on_building_action)
	_village.lesson_given.connect(func(id: String) -> void: _tell(await _session.give_lesson(id)))
	_village.first_marked.connect(func(id: String) -> void: _tell(await _session.mark_first_lesson(id)))
	_village.bought.connect(func(id: String) -> void: _tell(await _session.buy_with_sparks(id)))
	add_child(_chat_menu)
	_chat_menu.report_requested.connect(func(id: int) -> void: _tell_chat(await _session.report_message(id), "chat.reported"))
	_chat_menu.block_requested.connect(func(handle: String) -> void: _tell_chat(await _session.block_player(handle, true), "chat.hidden"))
	_village.call_requested.connect(_call_for_soldiers)
	_village.look_requested.connect(func(tile: Vector2i) -> void: look_requested.emit(tile))
	# What the player holds decides whether they can give.
	session.state_changed.connect(func() -> void:
		if _village.is_visible_in_tree():
			_render_buildings())
	session.alliance_refreshed.connect(_render_state)
	session.chat_changed.connect(_on_chat_changed)

## The great fort's tab reads and claims through the live service.
func setup_live(live: LiveService) -> void:
	_live = live
	fort.setup(live)
	live.changed.connect(_open_for_prize)

func _on_chat_changed() -> void:
	_update_chat_badge()
	_render_chat()

## The alliance socket is open (or not): while it is not, the chat says it is reconnecting.
func set_connected(open: bool) -> void:
	_connected = open
	_status.visible = not open

## A refusal or server note for a few seconds (a reason code: `reason.<code>`, or a key such as chat.notSent).
func show_note(key: String) -> void:
	_note_key = key
	_note_seq += 1
	_note.text = _note_text()
	_note.visible = true
	var seq := _note_seq
	if is_inside_tree():
		await get_tree().create_timer(NOTE_SECONDS).timeout
		if seq == _note_seq:
			_note.visible = false

## Draws the texts again (the language changed).
func refresh() -> void:
	_retranslate()
	_render_state()

func _note_text() -> String:
	return Loc.t(_note_key) if _note_key.begins_with("chat.") else Loc.t("reason." + _note_key)

func _scroll_list(of: ScrollContainer, separation := 8.0) -> VBoxContainer:
	of.size_flags_vertical = Control.SIZE_EXPAND_FILL
	of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	of.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(HudTheme.px(separation)))
	of.add_child(box)
	return box

func _field(input: LineEdit, most := 0) -> void:
	input.max_length = most
	input.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	input.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 1.0))

func _build_browse() -> void:
	var box := _scroll_list(_browse_scroll)
	box.add_child(Picture.banner("story/ch3", 150.0, "", ""))
	var find := UiKit.section("alliance")
	UiKit.card_body(find).get_child(0).visible = false
	UiKit.card_body(find).get_child(1).visible = false
	UiKit.card_body(find).add_child(_intro)
	_field(_search_input)
	_search_input.text_changed.connect(func(_t: String) -> void: _search_timer.start())
	UiKit.card_body(find).add_child(_search_input)
	box.add_child(find)
	_results_box.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	box.add_child(_results_box)
	var found := UiKit.section("marches")
	_create_title = UiKit.section_title(found)
	var form := UiKit.card_body(found)
	form.add_child(_create_hint)
	# The name takes the room; the tag is four letters.
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	for pair: Array in [[_name_label, _name_input, AllianceModel.NAME_MAX, 2.4], [_tag_label, _tag_input, AllianceModel.TAG_MAX, 1.0]]:
		var part := VBoxContainer.new()
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.size_flags_stretch_ratio = pair[3]
		part.add_child(pair[0])
		_field(pair[1], pair[2])
		part.add_child(pair[1])
		fields.add_child(part)
	_tag_input.text_direction = Control.TEXT_DIRECTION_LTR
	form.add_child(fields)
	_create_button.pressed.connect(_on_create)
	form.add_child(_create_button)
	box.add_child(found)

func _build_joined() -> void:
	_joined.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_joined.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	var group := ButtonGroup.new()
	for id: String in TAB_ICONS:
		tabs.add_child(_tab_button(id, group))
	_tab_buttons["chat"].add_child(_chat_badge)
	_joined.add_child(tabs)
	_build_members()
	_joined.add_child(_members_scroll)
	_build_chat()
	_joined.add_child(_chat_panel)
	_build_home()
	_joined.add_child(_home_scroll)
	_joined.add_child(_village)

## A tab: its icon over its name, on a game button that is amber when chosen.
func _tab_button(id: String, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.button_group = group
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = HudTheme.px(62)
	HudTheme.dress(button, "wood", "amber")
	button.pressed.connect(select_tab.bind(id))
	var face := VBoxContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.offset_bottom = -HudTheme.LIP
	face.offset_top = 6.0
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	face.add_theme_constant_override("separation", -roundi(HudTheme.px(2)))
	var icon := HudIcon.new(TAB_ICONS[id], 29.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.add_child(icon)
	var label := UiKit.label("", UiKit.SMALL, HudTheme.BUTTON_TEXT, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
	label.add_theme_constant_override("outline_size", roundi(HudTheme.px(2.4)))
	face.add_child(label)
	button.add_child(face)
	_tab_buttons[id] = button
	_tab_labels[id] = label
	label.resized.connect(_fit_tab_label.bind(label))
	return button

## Makes a tab's word smaller until it fits the tab (French "Ralliements" is wider than a fifth of a phone's width), so it is never cut.
func _fit_tab_label(label: Label) -> void:
	if label.size.x <= 0.0:
		return
	var room := label.size.x - HudTheme.px(8) # clear of the tab's rounded edge
	var font := label.get_theme_font("font")
	var px := HudTheme.font(UiKit.SMALL)
	var least := px * 0.7
	while px > least and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x > room:
		px -= 1.0
	var size_px := roundi(px)
	if label.get_theme_font_size("font_size") != size_px:
		label.add_theme_font_size_override("font_size", size_px)

## Home, from what wants the player now down to what is only good to know.
func _build_home() -> void:
	var box := _scroll_list(_home_scroll)
	for rows: VBoxContainer in [_cards_box, _rallies_rows, _help_rows]:
		rows.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	_quiet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_perks_rows.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	UiKit.card_body(_perks_card).add_child(_perks_rows)
	for part: Control in [_cards_box, _quiet, _guards_note, _rallies_head, _rallies_rows, _help_head, _help_rows]:
		box.add_child(part)
	# What is only good to know stays shut until it is asked for, so the page is short.
	for pair: Array in [[_perks_fold, _perks_card], [_fort_fold, fort]]:
		var row: ListRow = pair[0]
		var inside: Control = pair[1]
		inside.visible = false
		row.trailing.add_child(UiKit.label("+", UiKit.BIG, HudTheme.RING, true))
		row.pressed.connect(_fold.bind(row, inside))
		box.add_child(row)
		box.add_child(inside)

func _fold(row: ListRow, inside: Control) -> void:
	inside.visible = not inside.visible
	(row.trailing.get_child(0) as Label).text = "−" if inside.visible else "+"
	if inside == fort and inside.visible:
		fort.refresh()

## A prize of the fort that waits is never hidden.
func _open_for_prize() -> void:
	if not fort.visible and FortModel.is_view(_live.fort) and (_live.fort["parts"] as Array).any(func(p: Dictionary) -> bool: return FortModel.part_state(_live.fort, p) == "ready"):
		_fold(_fort_fold, fort)

## Called every frame while the screen shows: the Help tab's rows are rebuilt only when what they show changes (the language, or
## a request's id, kind, helps, mine, helped, or the open set), and only the countdown texts change per frame, so a Help button is
## never replaced under a finger. `now_ms` is server time, as `endsAt`.
func tick(now_ms: int, rallies := []) -> void:
	if _session == null or not _joined.visible:
		return
	if _tab == "village":
		_village.tick(now_ms)
	if _tab != "home":
		return
	_tick_cards(now_ms)
	_tick_rallies(rallies, now_ms)
	fort.tick(now_ms)
	var open := HelpModel.open_requests(_session.help, now_ms)
	var key := Fmt.lang() + "|" + ",".join(open.map(func(r: Dictionary) -> String: return HelpModel.row_key(r)))
	if key != _help_key:
		_help_key = key
		_rebuild_help(open)
	for id: String in _countdowns:
		for r: Dictionary in open:
			if String(r["id"]) == id:
				(_countdowns[id] as Label).text = Loc.t("help.timeLeft", {"time": Fmt.duration(float(r["endsAt"]) - now_ms)})

## The cards of what wants the player (AllianceHomeModel): made again only when what they say changes, the time of a job in place.
func _tick_cards(now_ms: float) -> void:
	if not _session.alliance is Dictionary:
		return
	var cards := AllianceHomeModel.cards(_session.alliance, _session.help, _session.state, now_ms)
	var guards := (_session.state.get("guards", []) as Array).filter(func(g: Dictionary) -> bool: return now_ms >= float(g["from"]) and now_ms < float(g["until"])) if _session.state.get("guards") is Array else []
	var key := "%s|%s|%s|%s" % [Fmt.lang(), AllianceHomeModel.key_of(cards), _session.alliance.get("perks"), guards.map(func(g: Dictionary) -> String: return String(g["id"]))]
	if key != _cards_key:
		_cards_key = key
		_rebuild_cards(cards)
		_render_perks()
		_guards_note.visible = not guards.is_empty()
		(_guards_note.get_child(0).get_child(1) as Label).text = _guards_text(guards)
	for card: Dictionary in cards:
		if _card_times.has(card["what"]) and card["id"] == "ask":
			(_card_times[card["what"]] as Label).text = card["title"]

## Who stands guard in the player's camp. Their names are player text: after the words, never in a template.
func _guards_text(guards: Array) -> String:
	var men := 0
	var names := PackedStringArray()
	for g: Dictionary in guards:
		men += int((g["troops"] as Dictionary).get("infantry", 0))
		if not names.has(String(g["handle"])):
			names.append(String(g["handle"]))
	return "%s\n%s: %s" % [Loc.t("together.guardsHere", {"count": Fmt.amount(Fmt.lang(), men)}), Loc.t("together.guardsFrom"), ("، " if Fmt.lang() == "ar" else ", ").join(names)]

func _rebuild_cards(cards: Array) -> void:
	_clear(_cards_box)
	_card_times.clear()
	_quiet.visible = cards.is_empty()
	_quiet.text = "%s\n%s" % [Loc.t("together.quiet"), Loc.t("together.quietHint")]
	for card: Dictionary in cards:
		var row := ListRow.new(String(card["icon"]), false, 46.0)
		for label: Label in [row.title, row.subtitle]:
			label.clip_text = false
			label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.title.text = card["title"]
		row.subtitle.text = card["sub"] if card["names"] == "" else "%s: %s" % [card["sub"], card["names"]]
		if card["id"] == "ask":
			_card_times[card["what"]] = row.title
		if card["id"] in ["build", "raise"]:
			row.set_face(PlacePicture.new(MapArt.ally_piece(String(card["what"]), _level_of(String(card["what"]))), 46.0))
		if card["go"] != "":
			var go := _row_button(card["go"])
			go.pressed.connect(_on_card.bind(go, card))
			row.trailing.add_child(go)
		_cards_box.add_child(row)

## The level the alliance's `building` stands at, 1 at least (for its picture).
func _level_of(building: String) -> int:
	for b: Variant in _session.alliance.get("buildings", []):
		if b is Dictionary and String(b.get("building", "")) == building:
			return maxi(1, int(b.get("level", 1)))
	return 1

func _on_card(button: Button, card: Dictionary) -> void:
	match String(card["id"]):
		"hq":
			place_hq_requested.emit()
		"chests":
			var chests := AllianceHomeModel.chests_of(_session.alliance)
			chests_requested.emit(card["title"], AllianceHomeModel.chest_items(chests), _session.open_chests)
		"help_all":
			button.disabled = true
			_tell(await _session.help_everyone())
		"ask":
			button.disabled = true
			for kind: String in String(card["what"]).split(","):
				_tell(await _session.request_help(kind))
		"raid":
			show_buildings(String(card["what"]))
		"build":
			open_building(String(card["what"]))
		"raise":
			show_buildings(String(card["what"]))
		"give":
			select_tab("village")
			_village.show_lessons()

## What a report or a hidden player came to, over the chat.
func _tell_chat(verdict: Dictionary, said: String) -> void:
	_render_chat()
	_render_members()
	if verdict["ok"]:
		if said != "":
			show_note(said)
	elif String(verdict["reason"]) != "":
		show_note(String(verdict["reason"]))

## A refusal's reason as the page's note; the cards are then made again, so a held button is free.
func _tell(verdict: Dictionary) -> void:
	_cards_key = ""
	_village.redraw()
	if not verdict["ok"] and String(verdict["reason"]) != "":
		show_note(String(verdict["reason"]))

## What the alliance gives every member now.
func _render_perks() -> void:
	_clear(_perks_rows)
	var rows := PerkText.rows(_session.alliance.get("perks"))
	if rows.is_empty():
		_perks_rows.add_child(UiKit.label(Loc.t("together.perksNone"), UiKit.BODY, MUTED, false, true))
	for r: Dictionary in rows:
		_perks_rows.add_child(UiKit.fact(PerkText.icon(r["stat"]), PerkText.line(r["stat"], r["value"])))

static func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _rebuild_help(open: Array) -> void:
	var lang := Fmt.lang()
	for child in _help_rows.get_children():
		_help_rows.remove_child(child)
		child.queue_free()
	_countdowns.clear()
	_help_head.visible = not open.is_empty()
	for r: Dictionary in open:
		var row := ListRow.new(HELP_ICONS.get(String(r["kind"]), "upgrade"), false)
		row.title.text = "%s · %s" % [r.get("handle", ""), Loc.t("help.kind." + String(r["kind"]))]
		var helps := int(r.get("helps", 0))
		var most := int(r.get("maxHelps", 0))
		row.subtitle.text = Loc.t("help.progress", {"count": Fmt.amount(lang, helps), "max": Fmt.amount(lang, most)})
		row.extra.add_child(_meter(helps, most))
		var time := UiKit.label("", UiKit.SMALL, HudTheme.RING)
		_countdowns[String(r["id"])] = time
		row.extra.add_child(time)
		if bool(r.get("mine", false)) or bool(r.get("helped", false)):
			row.trailing.add_child(UiKit.badge(Loc.t("help.yours" if r.get("mine", false) else "help.helped"), ReportsScreen.RESULT_COLOURS["victory"]))
		# One's own request, or one already answered, says so and needs no dead button beside it.
		if HelpModel.can_give(r):
			var give := _row_button(Loc.t("help.give"))
			give.pressed.connect(_on_give.bind(give, String(r["id"])))
			row.trailing.add_child(give)
		_help_rows.add_child(row)

## A bar of how many of `most` there are.
func _meter(count: int, most: int) -> SegmentBar:
	var bar := SegmentBar.new(float(most), [[count, FILLED]])
	bar.custom_minimum_size.x = HudTheme.px(110)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar

## A row's own green button.
func _row_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	HudTheme.dress(button, "green")
	return button

## The Rallies tab: the alliance's rallies from the map snapshot, rebuilt only when what a row shows changes (the language, a rally's
## id, whether it is joined, its participants or whether it still gathers), with the gathering countdown set in place every frame, so a
## Join button is never replaced under a finger and is gone the moment the gathering ends.
func _tick_rallies(rallies: Array, now_ms: float) -> void:
	var key := Fmt.lang() + "|" + ",".join(rallies.map(func(r: Dictionary) -> String: return RallyModel.row_key(r, now_ms)))
	if key != _rallies_key:
		_rallies_key = key
		_rebuild_rallies(rallies, now_ms)
	for r: Dictionary in rallies:
		if _rally_timers.has(r["id"]):
			(_rally_timers[r["id"]] as Label).text = Loc.t("rally.gathering", {"time": Fmt.duration(float(r["gatherUntil"]) - now_ms)}) if now_ms < float(r["gatherUntil"]) else Loc.t("rally.marching")

func _rebuild_rallies(rallies: Array, now_ms: float) -> void:
	var lang := Fmt.lang()
	for child in _rallies_rows.get_children():
		_rallies_rows.remove_child(child)
		child.queue_free()
	_rally_timers.clear()
	_rallies_head.visible = not rallies.is_empty()
	for r: Dictionary in rallies:
		var row := ListRow.new("npc_" + String(r["target"]["kind"]), false)
		row.title.text = LadderModel.titled(Loc.t("npc.%s.name" % r["target"]["kind"]), String(r["target"]["kind"]), int(r["target"]["level"]))
		# The leader's handle is player text: it goes after the translated label, never through a template.
		row.subtitle.text = "%s %s" % [Loc.t("rally.led"), String(r["leader"])]
		var time := UiKit.label("", UiKit.SMALL, HudTheme.RING, true)
		_rally_timers[r["id"]] = time
		row.extra.add_child(time)
		if r.get("friends") is Dictionary:
			row.extra.add_child(UiKit.label(Loc.t("neighbour.rally", {"camps": Fmt.amount(lang, int(r["friends"]["camps"])), "fighters": Fmt.amount(lang, int(r["friends"]["fighters"]))}), UiKit.SMALL, Color("9cc25a"), true, true))
		row.extra.add_child(UiKit.label(Loc.t("rally.participants", {"count": Fmt.amount(lang, int(r["participants"])), "max": Fmt.amount(lang, int(r["maxParticipants"]))}), UiKit.SMALL, MUTED))
		row.extra.add_child(_meter(int(r["participants"]), int(r["maxParticipants"])))
		if bool(r["joined"]):
			var joined := UiKit.label(Loc.t("rally.joined"), UiKit.BODY, GOLD, true)
			joined.size_flags_horizontal = Control.SIZE_SHRINK_END
			row.trailing.add_child(joined)
		elif RallyModel.can_join(r, now_ms):
			var join := _row_button(Loc.t("rally.join"))
			join.pressed.connect(func() -> void: rally_join_requested.emit(r))
			row.trailing.add_child(join)
		_rallies_rows.add_child(row)

func _on_give(button: Button, id: String) -> void:
	button.disabled = true
	var verdict: Dictionary = await _session.give_help(id)
	if not verdict["ok"] and verdict["reason"] != "":
		show_note(String(verdict["reason"]))
		_help_key = ""

func _build_members() -> void:
	var box := _scroll_list(_members_scroll, 6.0)
	var hq := UiKit.card()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	line.add_child(HudIcon.new("base", 30.0))
	_hq_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hq_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_hq_line)
	UiKit.card_body(hq).add_child(line)
	box.add_child(hq)
	_rows_box.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	box.add_child(_rows_box)
	_companions_rows.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	UiKit.card_body(_companions_card).add_child(_companions_hint)
	UiKit.card_body(_companions_card).add_child(_companions_rows)
	box.add_child(_companions_card)
	box.add_child(_leader_note)
	HudTheme.dress(_leave_button, "red")
	_leave_button.mouse_filter = Control.MOUSE_FILTER_PASS
	_leave_button.focus_mode = Control.FOCUS_NONE
	_leave_button.pressed.connect(_on_leave)
	box.add_child(_leave_button)

func _on_answered(yes: bool) -> void:
	if yes:
		_on_confirm_yes()
	else:
		_pending = {}
		_render_leave()

func _build_chat() -> void:
	_chat_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_panel.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	_chat_panel.add_child(_status)
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_box.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	_chat_scroll.add_child(_chat_box)
	_chat_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _stick = _near_bottom())
	_chat_panel.add_child(_chat_scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	_field(_chat_input, AllianceModel.CHAT_MAX)
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.text_submitted.connect(func(_t: String) -> void: _on_send())
	row.add_child(_chat_input)
	_send_button.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_send_button, "green")
	_send_button.pressed.connect(_on_send)
	row.add_child(_send_button)
	_chat_panel.add_child(row)

## Shows a tab, by its id or by that of a part that moved into one. Chat counts as open (lines are seen) only while it is on screen.
func select_tab(id: String) -> void:
	_tab = String(MOVED.get(id, id))
	_pending = {}
	_stick = true
	_apply_tab()

func _apply_tab() -> void:
	var joined := _joined.visible
	_members_scroll.visible = _tab == "members"
	_chat_panel.visible = _tab == "chat"
	_village.visible = _tab == "village"
	var opens_fort := _tab == "home" and not _home_scroll.visible
	_home_scroll.visible = _tab == "home"
	if opens_fort:
		_ask_for_the_fort()
	fort.render()
	_rallies_key = ""
	_help_key = ""
	_cards_key = ""
	for t: String in _tab_buttons:
		_tab_buttons[t].set_pressed_no_signal(t == _tab)
	_render_leave()
	_sync_chat_open()
	if joined and _tab == "chat":
		_render_chat()
	if joined and _tab == "village":
		_render_buildings()

func _sync_chat_open() -> void:
	if _session != null:
		_session.set_chat_open(is_visible_in_tree() and _joined.visible and _tab == "chat")

func _retranslate() -> void:
	_loading.text = Loc.t("alliance.loading")
	_intro.text = Loc.t("alliance.none")
	_search_input.placeholder_text = Loc.t("alliance.searchPlaceholder")
	_create_title.text = Loc.t("alliance.createTitle")
	_create_hint.text = Loc.t("alliance.createHint")
	_name_label.text = Loc.t("alliance.nameLabel")
	_tag_label.text = Loc.t("alliance.tagLabel")
	_create_button.text = Loc.t("alliance.create")
	for id: String in TAB_ICONS:
		_tab_labels[id].text = Loc.t("together.tab." + id)
		_fit_tab_label(_tab_labels[id])
	_rallies_key = ""
	_help_key = ""
	_cards_key = ""
	_rallies_head.text = Loc.t("rally.list")
	_help_head.text = Loc.t("help.list")
	UiKit.section_title(_perks_card).text = Loc.t("together.perks")
	_perks_fold.title.text = Loc.t("together.perks")
	_perks_fold.subtitle.visible = false
	_fort_fold.title.text = Loc.t("raising.fort")
	_fort_fold.subtitle.text = Loc.t("raising.fortHint")
	UiKit.section_title(_companions_card).text = Loc.t("together.companions")
	_companions_hint.text = Loc.t("together.companionsHint")
	fort.refresh()
	UiKit.set_warning(_status, Loc.t("chat.reconnecting"))
	_chat_input.placeholder_text = Loc.t("chat.placeholder")
	_send_button.text = Loc.t("chat.send")
	_leave_button.text = Loc.t("alliance.leave")
	_yes_button.text = Loc.t("alliance.confirmYes")
	_no_button.text = Loc.t("alliance.confirmNo")
	if _note.visible:
		_note.text = _note_text()
	_render_leave()
	_render_results()
	if _session != null and _joined.visible:
		_render_members()

func _render_state() -> void:
	if _session == null:
		_set_band()
		_loading.visible = true
		_browse_scroll.visible = false
		_joined.visible = false
		return
	var known := _session.alliance_known
	var joined := known and _session.alliance != null
	_set_band()
	_loading.visible = not known
	_browse_scroll.visible = known and not joined
	_joined.visible = joined
	var view := "loading" if not known else ("joined" if joined else "browse")
	var id := AllianceModel.alliance_id(_session.alliance)
	if id != _alliance_id:
		_alliance_id = id
		_open_member = ""
		_members_scroll.scroll_vertical = 0
		_pending = {}
		_stick = true
	if joined:
		_status.visible = not _connected
		_render_members()
		_render_buildings()
		_apply_tab()
		_update_chat_badge()
	elif view == "browse" and _view != "browse" and is_visible_in_tree():
		_run_search()
	if joined or is_visible_in_tree():
		_view = view
	_sync_chat_open()

## The band: the alliance's own name (player text, never through a template) with its tag and member count, or the page's title.
func _set_band() -> void:
	var a: Variant = _session.alliance if _session != null else null
	if a is Dictionary:
		set_title(String(a["name"]), Loc.t("settings.back"))
		var count := Loc.t("alliance.memberCount", {"count": Fmt.amount(Fmt.lang(), (a["members"] as Array).size()), "max": Fmt.amount(Fmt.lang(), int(a["maxMembers"]))})
		set_subtitle("[%s] · %s" % [a["tag"], count])
	else:
		set_title(Loc.t("alliance.title"), Loc.t("settings.back"))
		set_subtitle("")

func _update_chat_badge() -> void:
	_chat_badge.set_count(_session.unread() if _session != null else 0, Fmt.lang())

func _render_leave() -> void:
	_confirm_box.visible = not _pending.is_empty()
	if not _pending.is_empty():
		var q := AllianceModel.confirm_text(_pending)
		_confirm_label.text = Loc.t(String(q["key"]), q["vars"])
	var a: Variant = _session.alliance if _session != null else null
	_leader_note.visible = a is Dictionary and AllianceModel.leave_plan(a).get("kind") == "blocked"
	UiKit.set_warning(_leader_note, Loc.t("alliance.leaderMustTransfer"))

func _render_members() -> void:
	if _session == null or not _session.alliance is Dictionary:
		return
	var a: Dictionary = _session.alliance
	var lang := Fmt.lang()
	var hq: Variant = a.get("hq")
	_hq_line.text = Loc.t("alliance.hqNone") if not hq is Dictionary else Loc.t("alliance.hqAt", {"x": Fmt.amount(lang, hq["x"]), "y": Fmt.amount(lang, hq["y"])})
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.queue_free()
	for m: Dictionary in a["members"]:
		_rows_box.add_child(_member(m, String(a["myRank"])))
	_render_companions(a)
	_render_leave()

## The computer-run camps that keep a small alliance company, apart from the players and marked for what they are.
func _render_companions(a: Dictionary) -> void:
	_clear(_companions_rows)
	var camps: Array = a["companions"] if a.get("companions") is Array else []
	_companions_card.visible = not camps.is_empty()
	for c: Dictionary in camps:
		var row := UiKit.stat_row(HudIcon.new("base", 26.0), NeighbourModel.name_of(int(c["name"])), "")
		row.add_child(UiKit.badge(Loc.t("together.byGame"), RANK_COLOURS["member"]))
		_companions_rows.add_child(row)

## The Buildings tab, from the alliance view and the era now (the sheet reads the rest from the session).
func _render_buildings() -> void:
	if _session == null or not _session.alliance is Dictionary:
		return
	_village.render(_session.alliance, EraModel.era_of(_session.era), _session.resources, int(_session.levels.get("hq", 1)), _session.state, _session.clock.now_ms(Time.get_ticks_msec()))

## A building row asked for a sheet: "build" places the building's ghost on the map; donate or workers opens that sheet.
func _on_building_action(kind: String, building: String) -> void:
	match kind:
		"build":
			pick_map_requested.emit(building)
		"hq":
			place_hq_requested.emit()
		"raise":
			_tell(await _session.raise_building(building))
		_:
			_sheet.open(kind, building)

## Asks for soldiers at a building where everybody reads it: the alliance's chat, in the player's own name and language.
func _call_for_soldiers(building: String) -> void:
	if bool(send_chat.call(Loc.t("raising.callText", {"building": AllianceBuildingsModel.name_of(building)}))):
		_village.called(building)
	else:
		show_note("chat.notSent")

## Shows the Village tab (after a build starts on the map), with the card of `building` open.
func show_buildings(building := "") -> void:
	select_tab("village")
	if building != "":
		_village.choose(building)

## A tapped building on the map: its card in the village, and for one under way the sheet for what it wants now: supplies first, then workers.
func open_building(building: String) -> void:
	show_buildings(building)
	if _session == null or not _session.alliance is Dictionary:
		return
	for b: Variant in _session.alliance.get("buildings", []):
		if b is Dictionary and String(b.get("building", "")) == building:
			if AllianceBuildingsModel.can_donate(b):
				_sheet.open("donate", building)
			elif AllianceBuildingsModel.can_send_workers(b):
				_sheet.open("workers", building)

## A member's row and, under it, what the player may do about them: closed until the row is tapped, so a long list stays short.
func _member(m: Dictionary, my_rank: String) -> Control:
	var handle := String(m["handle"])
	var me: bool = m.get("me", false)
	var actions := AllianceModel.member_actions(my_rank, m)
	var sends: Array = [] if me else [["together.send", false], ["together.guard", true]]
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", roundi(HudTheme.px(3)))
	var row := ListRow.new("avatar", not (actions.is_empty() and sends.is_empty()), 40.0)
	row.title.text = handle
	row.title.add_theme_color_override("font_color", GOLD if me else HudTheme.BUTTON_TEXT)
	row.subtitle.text = Loc.t("alliance.you") if me else ""
	row.subtitle.visible = me
	var rank := String(m["rank"])
	row.trailing.add_child(UiKit.badge(Loc.t("alliance.rank." + rank), RANK_COLOURS.get(rank, HudTheme.DISABLED)))
	group.add_child(row)
	if actions.is_empty() and sends.is_empty():
		return group
	var strip := HFlowContainer.new()
	strip.add_theme_constant_override("h_separation", roundi(HudTheme.px(6)))
	strip.add_theme_constant_override("v_separation", roundi(HudTheme.px(4)))
	strip.visible = _open_member == handle
	for send: Array in sends:
		var button := Button.new()
		button.text = Loc.t(send[0])
		button.focus_mode = Control.FOCUS_NONE
		HudTheme.dress(button, "green")
		button.pressed.connect(func() -> void: _friend_sheet.open(handle, send[1]))
		strip.add_child(button)
	for action: String in actions:
		var button := Button.new()
		button.text = Loc.t("alliance.action." + action)
		button.focus_mode = Control.FOCUS_NONE
		button.disabled = _busy
		HudTheme.dress(button, "red" if action == "kick" else "wood")
		button.pressed.connect(_on_member_action.bind(action, handle))
		strip.add_child(button)
	if not me:
		var hidden_now := _session.blocked.has(handle)
		var hide_button := Button.new()
		hide_button.text = Loc.t("chat.unblock" if hidden_now else "chat.block")
		hide_button.focus_mode = Control.FOCUS_NONE
		HudTheme.dress(hide_button, "wood")
		hide_button.pressed.connect(func() -> void:
			hide_button.disabled = true
			_tell_chat(await _session.block_player(handle, not hidden_now), "chat.hidden" if not hidden_now else ""))
		strip.add_child(hide_button)
	group.add_child(strip)
	row.pressed.connect(func() -> void:
		_open_member = "" if _open_member == handle else handle
		_render_members())
	return group

func _on_member_action(action: String, handle: String) -> void:
	if _busy or _session == null:
		return
	if action == "kick" or action == "transfer":
		_pending = {"kind": action, "handle": handle}
		_render_leave()
		return
	await _act(_session.member_action.bind(action, handle))

func _on_leave() -> void:
	if _session == null or _session.alliance == null or _busy:
		return
	var plan := AllianceModel.leave_plan(_session.alliance)
	if plan["kind"] == "blocked":
		show_note(String(plan["reason"]))
		return
	_pending = {"kind": "leave", "key": plan["key"]}
	_render_leave()

func _on_confirm_yes() -> void:
	var pending := _pending
	_pending = {}
	_render_leave()
	match pending.get("kind"):
		"kick", "transfer":
			await _act(_session.member_action.bind(pending["kind"], pending["handle"]))
		"leave":
			await _act(_session.leave_alliance)

## Runs one alliance request with the buttons held, then shows a refusal's reason; a success changes the view by itself
## (the session announces the new alliance and `alliance_refreshed` redraws).
func _act(request: Callable) -> void:
	if _busy:
		return
	_busy = true
	_set_busy_look(true)
	var verdict: Dictionary = await request.call()
	_busy = false
	_set_busy_look(false)
	if not verdict["ok"]:
		show_note(String(verdict["reason"]))

func _set_busy_look(busy: bool) -> void:
	_create_button.disabled = busy
	_leave_button.disabled = busy
	for b in _rows_box.find_children("*", "Button", true, false):
		(b as Button).disabled = busy
	for child in _results_box.get_children():
		for b in child.find_children("*", "Button", true, false):
			(b as Button).disabled = busy or not b.get_meta("can_join", true)

func _on_create() -> void:
	if _session == null:
		return
	var v := AllianceModel.create_values(_name_input.text, _tag_input.text)
	await _act(_session.create_alliance.bind(v["name"], v["tag"]))

func _on_join(id: String) -> void:
	await _act(_session.join_alliance.bind(id))

func _run_search() -> void:
	if _session == null:
		return
	_search_seq += 1
	var seq := _search_seq
	_searching = true
	_render_results()
	var found: Variant = await _session.search_alliances(_search_input.text.strip_edges())
	if seq != _search_seq:
		return
	_searching = false
	_results = found
	_render_results()

func _render_results() -> void:
	for child in _results_box.get_children():
		_results_box.remove_child(child)
		child.queue_free()
	if _searching:
		_results_box.add_child(UiKit.label(Loc.t("alliance.searching"), UiKit.BODY, MUTED))
		return
	if _results == null:
		if _view == "browse" and _search_seq > 0:
			_results_box.add_child(UiKit.warning(Loc.t("alliance.searchFailed")))
		return
	var rows := AllianceModel.search_rows(_results)
	if rows.is_empty():
		_results_box.add_child(UiKit.label(Loc.t("alliance.noResults"), UiKit.BODY, MUTED))
	var lang := Fmt.lang()
	for r: Dictionary in rows:
		var row := ListRow.new("alliance", false)
		row.title.text = "%s · %s" % [r["name"], r["tag"]]
		var vars: Dictionary = r["count_vars"]
		row.subtitle.text = Loc.t("alliance.memberCount", {"count": Fmt.amount(lang, vars["count"]), "max": Fmt.amount(lang, vars["max"])})
		row.extra.add_child(_meter(int(vars["count"]), int(vars["max"])))
		var join := _row_button(Loc.t("alliance.join"))
		join.disabled = not r["can_join"] or _busy
		join.set_meta("can_join", r["can_join"])
		join.pressed.connect(_on_join.bind(r["id"]))
		row.trailing.add_child(join)
		_results_box.add_child(row)

func _on_send() -> void:
	var text := AllianceModel.chat_text(_chat_input.text)
	if text == "":
		return
	if bool(send_chat.call(text)):
		_chat_input.text = ""
		_stick = true
	else:
		show_note("chat.notSent")

func _render_chat() -> void:
	if _session == null or not _joined.visible or not _chat_panel.visible or not is_visible_in_tree():
		return
	var stick := _stick
	for child in _chat_box.get_children():
		_chat_box.remove_child(child)
		child.queue_free()
	var lang := Fmt.lang()
	var me := AllianceModel.my_handle(_session.alliance)
	if _session.chat.is_empty():
		_chat_box.add_child(EmptyState.new("chat", Loc.t("chat.empty")))
	for line: Dictionary in _session.chat:
		var mine := String(line["handle"]) == me
		var meta := "%s · %s · %s" % [line["handle"], Loc.t("alliance.rank." + String(line["rank"])), ReportTime.clock(lang, int(line["at"]), _offset_min)]
		if _session.blocked.has(String(line["handle"])):
			continue
		var bubble := ChatBubble.new(meta, String(line["text"]), mine)
		bubble.pressed.connect(_chat_menu.open.bind(line))
		_chat_box.add_child(bubble)
	if stick and is_inside_tree():
		await get_tree().process_frame
		_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)

func _near_bottom() -> bool:
	var bar := _chat_scroll.get_v_scroll_bar()
	return bar.max_value - (bar.value + bar.page) <= STICK_SLOP
