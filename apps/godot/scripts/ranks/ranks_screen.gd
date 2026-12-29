class_name RanksScreen
extends PageFrame
## The Rankings page: Players and Alliances tabs (two boards each), the viewer's own place pinned under the list, a card for any
## tapped row (an alliance card can jump to its HQ on the map), and the Hall of Heroes. It draws what RanksModel reads from the
## server's replies and never ranks anything itself.

signal closed
## "View on map" on an alliance card: the HQ tile.
signal map_tile_requested(tile: Vector2i)

var _session: Session
var _tab := RanksModel.TAB_PLAYERS
var _board := "power"
var _data: Dictionary = {}
var _hall: Variant = null
var _failed := false
var _loading := false
var _tabs := HBoxContainer.new()
var _boards := HBoxContainer.new()
var _pinned := PanelContainer.new()
var _pinned_label := UiKit.label("", UiKit.BODY, HudTheme.BUTTON_TEXT, true)
var _tab_buttons := {}
var _board_buttons := {}
var _overlay := Control.new()
var _overlay_box := VBoxContainer.new()
var _request := 0

func _init() -> void:
	super("trophy")

func _ready() -> void:
	back_pressed.connect(_on_back)
	_build()
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			_close_card()
			refresh()
			load_current())
	refresh()

func setup(session: Session) -> void:
	_session = session

## Opens the Hall of Heroes tab (the era scene shows it right after the jump).
func show_hall() -> void:
	_tab = RanksModel.TAB_HALL
	refresh()
	if is_visible_in_tree():
		load_current()

func current_tab() -> String:
	return _tab

func _on_back() -> void:
	if _overlay.visible:
		_close_card()
	else:
		closed.emit()

func _build() -> void:
	_tabs.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	for id in RanksModel.TABS:
		_tab_buttons[id] = _choice(id, _select_tab.bind(id))
		_tabs.add_child(_tab_buttons[id])
	_boards.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	for id in RanksModel.PLAYER_BOARDS + RanksModel.ALLIANCE_BOARDS:
		_board_buttons[id] = _choice(id, _select_board.bind(id))
		_dress_quiet(_board_buttons[id])
		_boards.add_child(_board_buttons[id])
	# The tabs and board choices stay put above the scrolling list; the pinned place stays under it.
	column.add_child(_tabs)
	column.move_child(_tabs, 1)
	column.add_child(_boards)
	column.move_child(_boards, 2)
	_pinned.add_theme_stylebox_override("panel", HudTheme.card(9.0, 8.0))
	_pinned.add_child(_pinned_label)
	_pinned_label.clip_text = true
	_pinned_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_pinned)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(centre)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = HudTheme.px(300)
	card.add_theme_stylebox_override("panel", HudTheme.sheet(18.0, 18.0))
	_overlay_box.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	card.add_child(_overlay_box)
	centre.add_child(card)
	_overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_close_card())
	add_child(_overlay)

func _choice(id: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.SMALL + 1.0))
	HudTheme.dress(b, "wood", "amber")
	b.pressed.connect(on_press)
	return b

## The second choice is a quieter one: flat words in a dark tray, the chosen one lit, so it does not look like a second row of tabs.
func _dress_quiet(b: Button) -> void:
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, HudTheme.flat(Color(0, 0, 0, 0.26), 8.0))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, HudTheme.flat(Color(HudTheme.GOLD, 0.16), 8.0, Color(HudTheme.GOLD, 0.75), 1.2))
	b.add_theme_color_override("font_pressed_color", HudTheme.GOLD)
	b.add_theme_color_override("font_hover_pressed_color", HudTheme.GOLD)

func _select_tab(id: String) -> void:
	_tab = id
	if id != RanksModel.TAB_HALL and RanksModel.tab_of(_board) != id:
		_board = RanksModel.boards_of(id)[0]
	refresh()
	load_current()

func _select_board(id: String) -> void:
	_board = id
	_tab = RanksModel.tab_of(id)
	refresh()
	load_current()

## Fetches what the current tab shows; a late answer for a tab the player has left is dropped.
func load_current() -> void:
	if _session == null:
		return
	_request += 1
	var mine := _request
	_loading = true
	var hall := _tab == RanksModel.TAB_HALL
	var path := "/v1/hall" if hall else "/v1/leaderboard?board=" + _board
	var result: Dictionary = await _session.api.get_json(path)
	if mine != _request:
		return
	_loading = false
	_failed = not result["ok"]
	if result["ok"]:
		if hall:
			_hall = result["data"]
		else:
			_data[_board] = result["data"]
	refresh()

## Draws the texts again (a language change, an answer).
func refresh() -> void:
	var tabs := RanksModel.tabs_of(_session.era if _session != null else {})
	if not tabs.has(_tab):
		_tab = RanksModel.TAB_PLAYERS
	var hall := _tab == RanksModel.TAB_HALL
	set_title(Loc.t("ranks.title"), Loc.t("settings.back"))
	for id: String in _tab_buttons:
		_tab_buttons[id].visible = tabs.has(id)
		_tab_buttons[id].text = Loc.t("ranks.tab." + id)
		_tab_buttons[id].set_pressed_no_signal(id == _tab)
	for id: String in _board_buttons:
		var shown := not hall and RanksModel.tab_of(id) == _tab
		_board_buttons[id].visible = shown
		_board_buttons[id].text = Loc.t(RanksModel.board_key(id))
		_board_buttons[id].set_pressed_no_signal(id == _board)
	_boards.visible = not hall
	_pinned.visible = not hall
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	if hall:
		_render_hall()
	else:
		_render_board()

func _render_board() -> void:
	var data: Variant = _data.get(_board)
	var rows := RanksModel.rows(data)
	var place := RanksModel.my_place(data)
	_pinned_label.text = Loc.t("ranks.pinned", {"rank": Fmt.amount(Fmt.lang(), place["rank"])}) + "  ·  " + Fmt.amount(Fmt.lang(), place["score"]) if place["rank"] > 0 else Loc.t("live.board.unranked")
	# No place to pin while there is no list to have a place in.
	_pinned.visible = not rows.is_empty()
	if rows.is_empty():
		if _loading:
			body.add_child(EmptyState.new("hourglass", Loc.t("live.loading")))
			return
		var empty := EmptyState.new("trophy", Loc.t("live.offlineEmpty" if _failed else "live.board.empty"), Loc.t("sync.retry") if _failed else "")
		empty.pressed.connect(func() -> void:
			load_current()
			refresh())
		body.add_child(empty)
		return
	for r: Dictionary in rows:
		body.add_child(_row(r))
	body.add_child(_note(Loc.t("live.board.note")))

func _note(text: String) -> Label:
	var l := UiKit.label(text, UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _row(r: Dictionary) -> ListRow:
	var row := ListRow.new("", true)
	var alliances := RanksModel.is_alliance_board(_board)
	row.title.text = String(r["name"])
	row.set_face(_place(int(r["rank"])))
	var sub := Fmt.amount(Fmt.lang(), r["score"])
	if alliances:
		sub += "  ·  " + Loc.t("ranks.members", {"count": Fmt.amount(Fmt.lang(), r["card"].get("members", 0))})
	else:
		var al := RanksModel.alliance_name(r)
		if al != "":
			sub += "  ·  " + al
	row.subtitle.text = sub
	if r["mine"]:
		row.set_rim(Color(1.3, 1.1, 0.6))
		row.title.text += "  (" + Loc.t("ranks.you") + ")"
	elif int(r["badge"]) > 0:
		row.set_rim(RanksModel.badge_colour(int(r["badge"])) * 1.25)
	if int(r["badge"]) > 0:
		row.trailing.add_child(UiKit.badge(Loc.t(RanksModel.badge_key(int(r["badge"]))), RanksModel.badge_colour(int(r["badge"])).darkened(0.35)))
	row.pressed.connect(_open_card.bind(r))
	return row

## The place as a round medal: gold, silver and bronze for the first three, plain after them.
func _place(rank: int) -> Control:
	var medal := PanelContainer.new()
	medal.name = "Place"
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.custom_minimum_size = Vector2.ONE * HudTheme.px(38)
	var tint: Color = {1: Color("b8862b"), 2: Color("8d8a83"), 3: Color("9a5f34")}.get(rank, Color("33251a"))
	medal.add_theme_stylebox_override("panel", HudTheme.round_style(tint, HudTheme.RING if rank <= 3 else HudTheme.BRASS, 38.0, 1.4))
	var number := UiKit.label(Fmt.amount(Fmt.lang(), rank), UiKit.BODY if rank < 100 else UiKit.SMALL, HudTheme.BUTTON_TEXT, true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	medal.add_child(number)
	return medal

func _render_hall() -> void:
	var intro := _note(Loc.t("ranks.hall.intro"))
	body.add_child(intro)
	if _failed and not RanksModel.is_hall(_hall):
		body.add_child(_note(Loc.t("live.offlineEmpty")))
		return
	if not RanksModel.hall_open(_hall):
		body.add_child(_note(Loc.t("live.loading") if _hall == null and _loading else Loc.t("ranks.hall.closed")))
		return
	var mine := RanksModel.my_badges(_hall)
	var badges := UiKit.card(Loc.t("ranks.hall.yourBadges"))
	var holder := UiKit.card_body(badges)
	if mine.is_empty():
		holder.add_child(_note(Loc.t("ranks.hall.none")))
	else:
		var flow := HFlowContainer.new()
		for b: int in mine:
			flow.add_child(UiKit.badge(Loc.t(RanksModel.badge_key(b)), RanksModel.badge_colour(b).darkened(0.35)))
		holder.add_child(flow)
	body.add_child(badges)
	for board in RanksModel.HALL_BOARDS:
		var card := UiKit.card(Loc.t(RanksModel.board_key(board)))
		var inner := UiKit.card_body(card)
		var list := RanksModel.hall_rows(_hall, board)
		if list.is_empty():
			inner.add_child(_note(Loc.t("ranks.hall.empty")))
		for e: Dictionary in list:
			var line := UiKit.label("%d  %s  ·  %s" % [e["rank"], e["name"], Fmt.amount(Fmt.lang(), e["score"])], UiKit.BODY, HudTheme.TEXT, bool(e["mine"]))
			line.clip_text = true
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.add_theme_color_override("font_color", RanksModel.badge_colour(int(e["rank"])).lightened(0.3))
			inner.add_child(line)
		body.add_child(card)

func _open_card(r: Dictionary) -> void:
	for child in _overlay_box.get_children():
		_overlay_box.remove_child(child)
		child.queue_free()
	var title := UiKit.label(r["name"], UiKit.BODY + 4.0, HudTheme.TEXT, true, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_box.add_child(title)
	if int(r["badge"]) > 0:
		var chip := UiKit.badge(Loc.t(RanksModel.badge_key(int(r["badge"]))), RanksModel.badge_colour(int(r["badge"])).darkened(0.35))
		chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_overlay_box.add_child(chip)
	for line: Array in RanksModel.card_lines(r, Fmt.lang()):
		var row := HBoxContainer.new()
		var key := UiKit.label(Loc.t(line[0]), UiKit.BODY, HudTheme.TEXT_SECOND)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)
		row.add_child(UiKit.label(line[1], UiKit.BODY, HudTheme.TEXT, true))
		_overlay_box.add_child(row)
	if not RanksModel.is_alliance_board(_board):
		var al := RanksModel.alliance_name(r)
		var row := HBoxContainer.new()
		var key := UiKit.label(Loc.t("ranks.card.alliance"), UiKit.BODY, HudTheme.TEXT_SECOND)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)
		row.add_child(UiKit.label(al if al != "" else Loc.t("ranks.card.noAlliance"), UiKit.BODY, HudTheme.TEXT, true))
		_overlay_box.add_child(row)
	else:
		var tile := RanksModel.hq_tile(r)
		if tile.x >= 0:
			var go := UiKit.primary_button(Loc.t("ranks.card.viewOnMap"))
			go.pressed.connect(func() -> void:
				_close_card()
				map_tile_requested.emit(tile))
			_overlay_box.add_child(go)
		else:
			_overlay_box.add_child(_note(Loc.t("ranks.card.noHq")))
	var close := Button.new()
	close.text = Loc.t("ranks.card.close")
	close.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(close, "wood")
	close.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	close.pressed.connect(_close_card)
	_overlay_box.add_child(close)
	_overlay.visible = true

func _close_card() -> void:
	_overlay.visible = false
