class_name GiftsScreen
extends PageFrame
## The Gifts page (GDD §4.13): the gift of the day on its strip of seven, the crate the villages fill every few hours, the parcels from
## those the player helped, and what is in the bag. Every "Open" goes through the reward popup (`open_requested`), which sends it.

signal closed
## A gift is to be opened: the popup's title, its items, and what to await on Collect.
signal open_requested(title: String, items: Array, collect: Callable)
## A speed-up in the bag was tapped.
signal item_requested(id: String)

var _session: Session
var _key := ""
var _daily_time: Label
var _crate_time: Label
var _crate_bar: ProgressBar

func _init() -> void:
	super("gift")

func _ready() -> void:
	back_pressed.connect(func() -> void: closed.emit())
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			_key = ""
			scroll.scroll_vertical = 0)

func setup(session: Session) -> void:
	_session = session

func refresh() -> void:
	_key = ""

## Call every frame while the page shows.
func tick(now: float) -> void:
	var g := _session.gifts
	set_title(Loc.t("gifts.title"), Loc.t("settings.back"))
	if g.is_empty():
		return
	var bag := ItemModel.bag(_session.state)
	var key := "|".join([TranslationServer.get_locale(), JSON.stringify(g), JSON.stringify(bag), str(GiftModel.daily_ready(g, now)), str(GiftModel.crate_left(g, now) <= 0.0)])
	if key != _key:
		_key = key
		_build(g, bag, now)
	if _daily_time != null:
		_daily_time.text = Loc.t("gifts.tomorrow", {"time": Fmt.duration(maxf(0.0, float(g.get("nextDayAt", now)) - now))})
	if _crate_time != null:
		_crate_time.text = Loc.t("gifts.crateIn", {"time": Fmt.duration(GiftModel.crate_left(g, now))})
		_crate_bar.value = 100.0 * (1.0 - GiftModel.crate_left(g, now) / float(Balance.data()["gifts"]["crateEveryMs"]))

func _build(g: Dictionary, bag: Dictionary, now: float) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_daily_time = null
	_crate_time = null
	_crate_bar = null
	var ready := GiftModel.openable(g, now)
	if ready.size() > 1:
		var all := UiKit.primary_button(Loc.t("gifts.openAll", {"count": Fmt.amount(Fmt.lang(), ready.size())}))
		all.pressed.connect(func() -> void: _open(Loc.t("gifts.opened"), ready))
		body.add_child(all)
	# What somebody sent comes first; with nothing sent, the word about it waits at the foot.
	var sent := not (g["parcels"] as Array).is_empty()
	if sent:
		_build_parcels(g)
	_build_daily(g, now)
	_build_crate(g, now)
	if not sent:
		_build_parcels(g)
	var held := UiKit.section("bag", Loc.t("bag.title"))
	if bag.is_empty():
		UiKit.card_body(held).add_child(UiKit.label(Loc.t("bag.empty"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	else:
		var grid := ItemGrid.new(bag)
		grid.tapped.connect(func(id: String) -> void: item_requested.emit(id))
		UiKit.card_body(held).add_child(_room(grid))
	body.add_child(held)

func _build_daily(g: Dictionary, now: float) -> void:
	var card := UiKit.section("gift", Loc.t("gifts.daily"))
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("gifts.dailyAbout"), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	var strip := GridContainer.new()
	strip.columns = 4
	strip.add_theme_constant_override("h_separation", roundi(HudTheme.px(6)))
	strip.add_theme_constant_override("v_separation", roundi(HudTheme.px(6)))
	var today := {}
	for d: Dictionary in GiftModel.week(g, now):
		strip.add_child(_day(d))
		if d["state"] == "today":
			today = d
	v.add_child(strip)
	if today.is_empty():
		_daily_time = UiKit.label("", UiKit.BODY, HudTheme.TEXT, true)
		_daily_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_daily_time)
	else:
		v.add_child(RewardChips.build(MissionsModel.reward_items(today["reward"])))
		v.add_child(_open_button([{"pick": {"gift": "daily"}, "reward": today["reward"]}], Loc.t("gifts.daily")))
	body.add_child(card)

## One day of the strip: its number over the best thing in it; taken ones are ticked, today's has a gold rim.
func _day(d: Dictionary) -> Control:
	var state := String(d["state"])
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var face := HudTheme.flat(Color("5a4319") if state == "today" else Color("2a2118"), 9.0, HudTheme.GOLD if state == "today" else Color("4a4032"), 2.0 if state == "today" else 1.2)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		face.set_content_margin(side, HudTheme.px(5))
	box.add_theme_stylebox_override("panel", face)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	var name_ := UiKit.label(Loc.t("gifts.today") if state == "today" else Loc.t("gifts.day", {"n": Fmt.amount(Fmt.lang(), int(d["day"]))}), UiKit.SMALL, HudTheme.GOLD if state == "today" else HudTheme.TEXT_SECOND, true)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_)
	var best := best_of(MissionsModel.reward_items(d["reward"]))
	var thing: Control = ItemTile.new(String(best["id"]), int(best["amount"]), 46.0) if best["kind"] == "item" else HudIcon.new(RewardPopup.item_icon(best), 46.0)
	thing.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(thing)
	if state == "taken":
		thing.modulate = Color(0.5, 0.5, 0.5)
		var tick_ := UiKit.label("✓", UiKit.BIG, Color("9cc25a"), true)
		tick_.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		tick_.grow_horizontal = Control.GROW_DIRECTION_BOTH
		tick_.grow_vertical = Control.GROW_DIRECTION_BOTH
		thing.add_child(tick_)
	box.add_child(v)
	return box

## What stands for a whole reward: its longest speed-up, then shards, then the goods.
static func best_of(items: Array) -> Dictionary:
	var best: Dictionary = items[0]
	for item: Dictionary in items:
		if item["kind"] == "item" and (best["kind"] != "item" or ItemModel.ms(item["id"]) > ItemModel.ms(best["id"])):
			best = item
		elif item["kind"] == "shards" and best["kind"] == "resource":
			best = item
	return best

func _build_crate(g: Dictionary, now: float) -> void:
	var card := UiKit.section("materiel", Loc.t("gifts.crate"))
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("gifts.crateAbout"), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	v.add_child(RewardChips.build(MissionsModel.reward_items(g["crate"]["reward"])))
	if GiftModel.crate_left(g, now) <= 0.0:
		v.add_child(_open_button([{"pick": {"gift": "crate"}, "reward": g["crate"]["reward"]}], Loc.t("gifts.crate")))
	else:
		_crate_bar = UiKit.progress_bar()
		v.add_child(_crate_bar)
		_crate_time = UiKit.label("", UiKit.BODY, HudTheme.TEXT, true)
		_crate_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_crate_time)
	body.add_child(card)

func _build_parcels(g: Dictionary) -> void:
	var card := UiKit.section("support", Loc.t("gifts.parcels"))
	var v := UiKit.card_body(card)
	var parcels: Array = g["parcels"]
	if parcels.is_empty():
		v.add_child(UiKit.label(Loc.t("gifts.none"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	for i in parcels.size():
		var p: Dictionary = parcels[i]
		if i > 0:
			v.add_child(UiKit.divider())
		var from := GiftModel.from_text(p)
		v.add_child(UiKit.label(from, UiKit.BODY + 1.0, HudTheme.TEXT, true, true))
		v.add_child(RewardChips.build(MissionsModel.reward_items(p["reward"])))
		v.add_child(_open_button([{"pick": {"gift": "parcel", "id": String(p["id"])}, "reward": p["reward"]}], from))
	body.add_child(card)

func _open_button(gifts: Array, title: String) -> Button:
	var b := UiKit.primary_button(Loc.t("gifts.open"))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func() -> void: _open(title, gifts))
	return b

func _open(title: String, gifts: Array) -> void:
	open_requested.emit(title, LiveModel.added(gifts.map(func(one: Dictionary) -> Variant: return one["reward"])), _session.open_gifts.bind(gifts.map(func(one: Dictionary) -> Dictionary: return one["pick"])))

static func _room(thing: Control) -> MarginContainer:
	var m := MarginContainer.new()
	for edge in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		m.add_theme_constant_override(edge, roundi(HudTheme.px(5)))
	m.add_child(thing)
	return m
