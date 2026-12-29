class_name NeighboursSheet
extends PanelContainer
## The neighbours' sheet over the map: who is calling for help now, with the way there, then each alliance the game runs: its colour, how
## the player stands with it, its camps and the region it holds.

signal closed
signal go(tile: Vector2i)

var _key := ""
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()
var _times: Array = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_theme_stylebox_override("panel", HudTheme.sheet(21.0, 19.0))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_scroll.add_child(_body)

func open() -> void:
	_key = ""
	_scroll.scroll_vertical = 0
	visible = true
	GameSound.play("open")

func close() -> void:
	visible = false

func refresh() -> void:
	_key = ""

## Call every frame while it shows: the snapshot, the player's own camp's tile, their base and the synced clock. `room` is the most height
## it may take.
func update_view(snapshot: Dictionary, own: Vector2i, state: Dictionary, now: float, room: float) -> void:
	var calls := NeighbourModel.calls(snapshot, own, now).slice(0, 4)
	var key := "|".join([TranslationServer.get_locale(), str(calls.map(func(c: Dictionary) -> String: return String(c["npc"]["id"]))), JSON.stringify(state.get("friends", {})), str(NeighbourModel.camps(snapshot).size()), JSON.stringify(snapshot.get("liberations", []))])
	if key != _key:
		_key = key
		_build(snapshot, calls, state)
	for i in mini(calls.size(), _times.size()):
		(_times[i] as Label).text = _line(calls[i])
	_scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y, room - get_theme_stylebox("panel").get_minimum_size().y)
	offset_top = offset_bottom - get_combined_minimum_size().y

static func _line(call: Dictionary) -> String:
	return Loc.t("neighbour.callLine", {"level": Fmt.amount(Fmt.lang(), int(call["npc"]["level"])), "time": Fmt.duration(float(call["left_ms"]))})

func _build(snapshot: Dictionary, calls: Array, state: Dictionary) -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_times = []
	var lang := Fmt.lang()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(9)))
	head.add_child(HudIcon.new("neighbours", 38.0))
	var title := UiKit.label(Loc.t("neighbour.title"), UiKit.TITLE, HudTheme.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiKit.close_button(func() -> void: closed.emit()))
	_body.add_child(head)
	_body.add_child(UiKit.label(Loc.t("neighbour.about"), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true))
	_body.add_child(UiKit.label(Loc.t("neighbour.calls"), UiKit.BODY, HudTheme.RING, true))
	if calls.is_empty():
		_body.add_child(UiKit.label(Loc.t("neighbour.noCalls"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	for c: Dictionary in calls:
		var card := UiKit.card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_child(UiKit.label(NeighbourModel.camp_name(c["camp"]), UiKit.BODY + 1.0, NeighbourModel.color(int(c["camp"]["ally"])).lightened(0.25), true, true))
		var line := UiKit.label(_line(c), UiKit.SMALL, HudTheme.LACKING, true, true)
		_times.append(line)
		words.add_child(line)
		row.add_child(words)
		var b := Button.new()
		b.text = Loc.t("neighbour.go")
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
		HudTheme.dress(b, "green")
		b.pressed.connect(func() -> void: go.emit(Vector2i(int(c["npc"]["x"]), int(c["npc"]["y"]))))
		row.add_child(b)
		UiKit.card_body(card).add_child(row)
		_body.add_child(card)
	for ally in NeighbourModel.allies():
		_body.add_child(_alliance(snapshot, state, ally, lang))
	_body.add_child(UiKit.note(Loc.t("neighbour.friendRule")))

func _alliance(snapshot: Dictionary, state: Dictionary, ally: int, lang: String) -> Control:
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	var color := NeighbourModel.color(ally)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	head.add_child(UiKit.badge(NeighbourModel.tag(ally), color.darkened(0.35)))
	var name_ := UiKit.label(NeighbourModel.ally_name(ally), UiKit.BODY + 1.0, color.lightened(0.25), true, true)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_)
	var camps := NeighbourModel.camps(snapshot).filter(func(c: Dictionary) -> bool: return int(c["ally"]) == ally).size()
	var count := UiKit.label(Loc.t("neighbour.camps", {"count": Fmt.amount(lang, camps)}), UiKit.SMALL, HudTheme.TEXT_SECOND)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(count)
	v.add_child(head)
	var times := NeighbourModel.helps(state, ally)
	var step := NeighbourModel.standing(times)
	var from: Array = Balance.data()["neighbours"]["standingFrom"]
	var next := NeighbourModel.to_next(times)
	var part := float(times - int(from[step])) / float(int(from[step + 1]) - int(from[step])) if next > 0 else 0.0
	v.add_child(UiKit.label(Loc.t("neighbour.standing.%d" % step), UiKit.BODY, HudTheme.TEXT, true, true))
	v.add_child(SegmentBar.new(float(from.size() - 1), [[step + part, color]]))
	if next > 0:
		v.add_child(UiKit.label(Loc.t("neighbour.next", {"count": Fmt.amount(lang, next), "standing": Loc.t("neighbour.standing.%d" % (step + 1))}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	var regions := NeighbourModel.regions_of(snapshot, ally).map(func(id: int) -> String: return Country.name_of(id))
	v.add_child(UiKit.fact("npc_fortified_line", Loc.t("neighbour.holds", {"region": ", ".join(PackedStringArray(regions))}) if not regions.is_empty() else Loc.t("neighbour.holdsNone"), HudTheme.TEXT_SECOND))
	return card
