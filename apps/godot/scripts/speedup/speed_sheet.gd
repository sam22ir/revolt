class_name SpeedSheet
extends Control
## The speed-up sheet: what is running (one tab each when there is more), its bar and time, and the speed-ups in the bag that work on it. A
## tap on a tile picks one more; "Best choice" picks what finishes the job with the least waste; the green button spends them. The time that
## would be left shows as they are picked. The store's own tokens, for who bought some, have their row under it with their daily limit.
## It decides nothing: the Session sends the picks and the server's answer is drawn.

signal gifts_requested

var _session: Session
var _job := ""
var _picked := {}
var _pending := false
var _notice := ""
var _key := ""
var _dim := ColorRect.new()
var _sheet := PanelContainer.new()
var _body := VBoxContainer.new()
var _tabs := HFlowContainer.new()
var _bar := UiKit.progress_bar()
var _time := UiKit.label("", UiKit.BIG, HudTheme.TEXT, true)
var _after := UiKit.label("", UiKit.BODY, HudTheme.GOLD, true, true)
var _tiles := {}
var _use := UiKit.primary_button("")
var _tokens := SpeedupRow.new()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_dim.color = Color(0, 0, 0, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sheet.offset_left = 16
	_sheet.offset_right = -16
	_sheet.offset_bottom = -HudTheme.px(14)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.add_theme_stylebox_override("panel", HudTheme.sheet(19.0, 17.0))
	add_child(_sheet)
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	_sheet.add_child(_body)
	_tokens.pressed.connect(_use_token)
	for l: Label in [_time, _after]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_use.pressed.connect(_spend)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n: Node in [_tabs, _bar, _time, _after, _use, _tokens]:
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()

func setup(session: Session) -> void:
	_session = session

func is_open() -> bool:
	return visible

## Opens on `job` ("" for whatever runs first). `item` is picked once if it works on it.
func open(job := "", item := "") -> void:
	_job = job
	_picked = {}
	_notice = ""
	_key = ""
	visible = true
	GameSound.play("open")
	_refresh()
	if item != "":
		for r: Dictionary in _jobs():
			if job == "" and ItemModel.works_on(item, r["job"]):
				_job = r["job"]
				break
		if ItemModel.works_on(item, _job) and _running().size() > 0:
			_pick(item)
	_refresh()

func close() -> void:
	if visible:
		visible = false
		GameSound.play("close")

func refresh() -> void:
	_key = ""

func _now() -> float:
	return float(_session.clock.now_ms(_session.ticks.call()))

func _jobs() -> Array:
	return ItemModel.running(_session.state, _now())

## The job on show, or {} once it is over.
func _running() -> Dictionary:
	for r: Dictionary in _jobs():
		if r["job"] == _job:
			return r
	return {}

func _left() -> float:
	var r := _running()
	return maxf(0.0, float(r["ends"]) - _now()) if not r.is_empty() else 0.0

func _process(_delta: float) -> void:
	if visible and _session != null:
		_refresh()

func _refresh() -> void:
	var jobs := _jobs()
	if _running().is_empty() and not _pending:
		if jobs.is_empty():
			if _tiles.size() > 0 or _key != "":
				# What it was about is done.
				close()
				return
		elif _job == "" or not jobs.any(func(r: Dictionary) -> bool: return r["job"] == _job):
			_job = jobs[0]["job"]
			_picked = {}
	var bag := ItemModel.bag(_session.state)
	for id: String in _picked.keys():
		if int(_picked[id]) > int(bag.get(id, 0)):
			_picked.erase(id)
	var key := "|".join([TranslationServer.get_locale(), _job, JSON.stringify(bag), str(jobs.map(func(r: Dictionary) -> String: return "%s%s" % [r["job"], r["title"]])), _notice])
	if key != _key:
		_key = key
		_build(jobs, bag)
	_update()

func _build(jobs: Array, bag: Dictionary) -> void:
	for keep: Node in [_tabs, _bar, _time, _after, _use, _tokens]:
		if keep.get_parent() != null:
			keep.get_parent().remove_child(keep)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_tiles = {}
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	head.add_child(HudIcon.new("hourglass", 38.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(UiKit.label(Loc.t("speed.title"), UiKit.TITLE, HudTheme.TEXT, true))
	var r := _running()
	words.add_child(UiKit.label(String(r["title"]) if not r.is_empty() else Loc.t("speed.noJob"), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true))
	head.add_child(words)
	head.add_child(UiKit.close_button(close))
	_body.add_child(head)
	if jobs.size() > 1:
		for c in _tabs.get_children():
			_tabs.remove_child(c)
			c.queue_free()
		_tabs.add_theme_constant_override("h_separation", roundi(HudTheme.px(6)))
		_tabs.add_theme_constant_override("v_separation", roundi(HudTheme.px(6)))
		for j: Dictionary in jobs:
			_tabs.add_child(_button(Loc.t("speed.job." + String(j["job"])), "green" if j["job"] == _job else "wood", func() -> void:
				_job = j["job"]
				_picked = {}
				_notice = ""))
		_body.add_child(_tabs)
	_body.add_child(_bar)
	_body.add_child(_time)
	var useful := ItemModel.useful(bag, _job)
	if useful.is_empty():
		_body.add_child(UiKit.note(Loc.t("speed.none"), "gift"))
		_body.add_child(_button(Loc.t("speed.toGifts"), "green", func() -> void:
			close()
			gifts_requested.emit()))
	else:
		var flow := HFlowContainer.new()
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("h_separation", roundi(HudTheme.px(11)))
		flow.add_theme_constant_override("v_separation", roundi(HudTheme.px(12)))
		for id: String in useful:
			var tile := ItemTile.new(id, int(bag[id]), 64.0, true)
			tile.tapped.connect(_pick)
			flow.add_child(tile)
			_tiles[id] = tile
		var room := MarginContainer.new()
		for edge in ["margin_top", "margin_bottom"]:
			room.add_theme_constant_override(edge, roundi(HudTheme.px(6)))
		room.add_child(flow)
		_body.add_child(room)
		_body.add_child(_after)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
		row.add_child(_button(Loc.t("speed.best"), "blue", func() -> void: _picked = ItemModel.best(ItemModel.bag(_session.state), _job, _left())))
		row.add_child(_button(Loc.t("speed.clear"), "wood", func() -> void: _picked = {}))
		_body.add_child(row)
		_body.add_child(_use)
	if _notice != "":
		_body.add_child(UiKit.warning(Loc.t("reason." + _notice)))
	_tokens.kind = "training" if _job == "training" else "upgrade"
	_body.add_child(_tokens)

func _update() -> void:
	var r := _running()
	var left := _left()
	_time.text = Loc.t("speed.left", {"time": Fmt.duration(left)})
	if not r.is_empty():
		_bar.value = clampf(1.0 - left / maxf(1.0, float(r["ends"]) - float(r["started"])), 0.0, 1.0) * 100.0
	var off := ItemModel.total_ms(_picked)
	_after.text = " " if off <= 0.0 else (Loc.t("speed.done") if off >= left else Loc.t("speed.after", {"time": Fmt.duration(left - off)}))
	_use.text = Loc.t("speed.finish") if off >= left and off > 0.0 else Loc.t("speed.use")
	_use.disabled = _pending or off <= 0.0 or r.is_empty()
	for id: String in _tiles:
		_tiles[id].set_picked(int(_picked.get(id, 0)))
	var view := SpeedupModel.view(_job, _session.state.get(ItemModel.FIELDS.get(_job, "queue")), _session.wallet, int(_now())) if _job in ["upgrade", "upgrade2", "training"] else {"visible": false}
	# Only for who has bought some: the bag's own speed-ups are the way.
	view["visible"] = bool(view["visible"]) and int(view.get("tokens", 0)) > 0
	_tokens.update_view(view)
	_sheet.offset_top = _sheet.offset_bottom - _sheet.get_combined_minimum_size().y

func _pick(id: String) -> void:
	_notice = ""
	var held := int(ItemModel.bag(_session.state).get(id, 0))
	var n := int(_picked.get(id, 0)) + 1
	# More than the job needs, or than there are, starts over: a tile is never stuck.
	if n > held or ItemModel.total_ms(_picked) >= _left():
		_picked.erase(id)
	else:
		_picked[id] = n

func _spend() -> void:
	if _pending or _picked.is_empty():
		return
	_pending = true
	var verdict: Dictionary = await _session.use_items(_job, _picked)
	_pending = false
	if verdict["ok"]:
		_picked = {}
		_notice = ""
		GameSound.play("reward")
	elif verdict["reason"] != "":
		_notice = "unreachable" if verdict["reason"] == "error" else String(verdict["reason"])

func _use_token() -> void:
	_tokens.set_pending(true)
	var verdict: Dictionary = await _session.speed_up(_job)
	_tokens.set_pending(false)
	if not verdict["ok"] and verdict["reason"] != "":
		_tokens.show_note(String(verdict["reason"]))

func _button(text: String, look: String, then: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	HudTheme.dress(b, look)
	b.pressed.connect(then)
	return b

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		close()
