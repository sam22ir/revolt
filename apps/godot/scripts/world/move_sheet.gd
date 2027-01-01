class_name MoveSheet
extends PanelContainer
## The question over the map before a camp leaves its ground (rules: src/lands.ts, src/expedition.ts): the whole camp to a tapped tile
## ("camp") or onto the alliance's ground ("alliance"), or an expedition's tents to a tapped tile ("tents"). It says what it costs and what
## the land there takes; main.gd asks the server.

signal closed
signal move_requested(tile: Vector2i, alliance: bool)
signal tents_requested(tile: Vector2i, troops: Dictionary)

var mode := ""
var tile := Vector2i(-1, -1)
var _land := ""
var _home := ""
var _sheltered := false
var _state := {}
var _resources := {}
var _hq := 1
var _rest := 0.0
var _count := 0
## The number of fighters, to type or to step; and the four quick choices, who goes, and how long the road is.
var count_field: Stepper
var _shares := {}
var _who: HFlowContainer
var _road: HBoxContainer
var _camp := Vector2i(-1, -1)
var _busy := false
var _note := ""
var _body := VBoxContainer.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_theme_stylebox_override("panel", HudTheme.sheet(21.0, 19.0))
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	add_child(_body)

## `where`: {tile, land (of the tile), sheltered (the tile is the alliance's ground)}. `camp`: {state, resources, hq, home (the player's own
## land), rest (ms until the camp may move again)}.
func open(what: String, where: Dictionary, camp: Dictionary) -> void:
	mode = what
	tile = where.get("tile", Vector2i(-1, -1))
	_land = String(where.get("land", ""))
	_sheltered = bool(where.get("sheltered", false))
	_state = camp["state"]
	_resources = camp["resources"]
	_camp = camp.get("at", Vector2i(-1, -1))
	_hq = int(camp["hq"])
	_home = String(camp["home"])
	_rest = float(camp.get("rest", 0.0))
	_busy = false
	_note = ""
	_count = 0
	visible = true
	GameSound.play("open")
	_render()

func close() -> void:
	visible = false
	mode = ""

## The server said no.
func show_refusal(reason: String) -> void:
	_busy = false
	_note = reason
	_render()

func _render() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_shares.clear()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(11)))
	head.add_child(PlacePicture.new("expedition" if mode == "tents" else MapArt.camp_piece(MapArt.look_of(_hq), _home), 76.0))
	var title := UiKit.label(_title(), UiKit.TITLE, HudTheme.TEXT, true, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	head.add_child(UiKit.close_button(func() -> void: closed.emit()))
	_body.add_child(head)
	if mode == "tents":
		_render_tents()
	else:
		_render_camp()
	offset_top = offset_bottom

func _title() -> String:
	match mode:
		"alliance":
			return Loc.t("world.moveAllianceTitle")
		"tents":
			return Loc.t("world.expeditionTitle", {"land": LandLook.title(_land)})
	return Loc.t("world.moveTitle", {"land": LandLook.title(_land)})

func _render_camp() -> void:
	_body.add_child(UiKit.label(Loc.t("world.moveText"), UiKit.BODY, HudTheme.TEXT, false, true))
	var price := LandModel.cost(_hq)
	_body.add_child(_price(price))
	if mode == "alliance" or (_sheltered and _land != _home):
		_body.add_child(UiKit.fact("victory", Loc.t("world.sheltered")))
	elif _land == _home:
		_body.add_child(UiKit.fact("base", Loc.t("world.homeText")))
	else:
		var loss := LandModel.losses()
		var shown := {}
		for k: String in loss:
			shown[k] = Fmt.amount(Fmt.lang(), loss[k])
		_body.add_child(UiKit.fact("info", Loc.t("world.abroadText", shown)))
		_body.add_child(UiKit.fact("alliance", Loc.t("world.abroadSafe")))
	_body.add_child(UiKit.fact("clock", Loc.t("world.restLeft", {"time": Fmt.duration(_rest)}) if _rest > 0.0 else Loc.t("world.rest", {"hours": Fmt.amount(Fmt.lang(), LandModel.rest_hours())}), HudTheme.LACKING if _rest > 0.0 else HudTheme.TEXT_SECOND))
	_answers(Loc.t("world.go"), LandModel.can_pay(price, _resources) and _rest <= 0.0, func() -> void: move_requested.emit(tile, mode == "alliance"))

func _render_tents() -> void:
	var lang := Fmt.lang()
	_body.add_child(UiKit.label(Loc.t("world.expeditionText"), UiKit.BODY, HudTheme.TEXT, false, true))
	var home: Dictionary = _state.get("troops", {})
	var most := mini(ExpeditionModel.room(_hq), KindModel.count(home))
	# Half of them to begin with; then whatever the player chose.
	_count = clampi(_count if _count > 0 else ceili(most * 0.5), mini(1, most), most)
	var price := ExpeditionModel.cost(_hq)
	var small := _hq < ExpeditionModel.min_hq()
	if small:
		_body.add_child(UiKit.warning(Loc.t("world.expeditionNeeds", {"level": Fmt.amount(lang, ExpeditionModel.min_hq())})))
	else:
		_body.add_child(UiKit.label(Loc.t("world.expeditionCount"), UiKit.SMALL + 1.0, HudTheme.RING, true))
		count_field = Stepper.new()
		count_field.set_maximum(most)
		count_field.set_value(_count)
		count_field.retranslate(Loc.t("world.expeditionCount"))
		count_field.changed.connect(_choose)
		_body.add_child(count_field)
		var shares := HBoxContainer.new()
		shares.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
		for s: float in [0.25, 0.5, 0.75, 1.0]:
			var n := ceili(most * s)
			_shares[n] = _button(shares, Fmt.amount(lang, n), "wood", func() -> void: count_field.set_value(n))
		_body.add_child(shares)
		_who = UiKit.chips([])
		_body.add_child(_who)
		_body.add_child(UiKit.fact("info", Loc.t("world.expeditionRoom", {"count": Fmt.amount(lang, ExpeditionModel.room(_hq))}), HudTheme.TEXT_SECOND))
		_body.add_child(_price(price))
		_road = UiKit.fact("clock", "")
		_body.add_child(_road)
	# An expedition is a march: it needs a place among them.
	var full := MarchModel.out_now(_state) >= MarchModel.places(_hq)
	if full and not small:
		_body.add_child(UiKit.warning(Loc.t("reason.too_many_marches")))
	_answers(Loc.t("world.expeditionSend"), not small and not full and most > 0 and LandModel.can_pay(price, _resources), func() -> void: tents_requested.emit(tile, ExpeditionModel.pick(home, _count)))
	if not small:
		_choose(_count)

## Another number of fighters: what depends on it is set in place, so nothing moves under the finger and the field keeps its keyboard.
func _choose(count: int) -> void:
	_count = count
	var picked := ExpeditionModel.pick(_state.get("troops", {}), count)
	for n: int in _shares:
		if is_instance_valid(_shares[n]):
			HudTheme.dress(_shares[n], "blue" if n == count else "wood")
	for child in _who.get_children():
		_who.remove_child(child)
		child.queue_free()
	for id: String in picked:
		if int(picked[id]) > 0:
			_who.add_child(UiKit.stat_chip("troop_" + id, Fmt.amount(Fmt.lang(), int(picked[id]))))
	for l: Label in _road.find_children("*", "Label", true, false):
		l.text = Loc.t("world.expeditionTrip", {"time": Fmt.duration(ExpeditionModel.trip_ms(_camp, tile, picked))})

func _price(price: Dictionary) -> Control:
	var chips: Array = [UiKit.label(Loc.t("world.price"), UiKit.SMALL + 1.0, HudTheme.RING, true)]
	for id: String in price:
		chips.append(UiKit.cost_chip(id, Fmt.amount(Fmt.lang(), price[id]), float(_resources.get(id, 0.0)) < float(price[id])))
	return UiKit.chips(chips)

func _answers(yes: String, can: bool, then: Callable) -> void:
	if _note != "":
		_body.add_child(UiKit.warning(Loc.t("reason." + _note)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_button(row, Loc.t("world.stay"), "wood", func() -> void: closed.emit())
	var go := _button(row, yes, "green", func() -> void:
		_busy = true
		_note = ""
		_render()
		then.call())
	go.disabled = _busy or not can
	_body.add_child(row)

func _button(row: Container, text: String, kind: String, then: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 1.0))
	b.add_theme_font_override("font", load(UiKit.BOLD))
	b.disabled = _busy
	HudTheme.dress(b, kind)
	b.pressed.connect(then)
	row.add_child(b)
	return b
