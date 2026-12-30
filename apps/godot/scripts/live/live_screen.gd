class_name LiveScreen
extends PageFrame
## The Events page: what runs now as pictures with the time left, the player's points and the way to the next reward, and under a second tab the
## season's pass, a road of thirty stops with a free and a premium reward at each. Claim announces `claim_requested`; the reward popup shows it.

signal closed
## Rewards to collect: the popup's title, its items and what to await on Collect.
signal claim_requested(title: String, items: Array, collect: Callable)
signal store_requested

## Whether anything can be bought. While it cannot, the pass shows its free side only: nobody is shown a door that does not open.
var selling := func() -> bool: return true

const TABS: Array[String] = ["season", "events", "pass"]

var _live: LiveService
var _tab := "season"
## The season's own tab; it keeps itself while the others are drawn again.
var war := SeasonView.new()
var _key := ""
var _now := 0
var _tabs := {}
var _times: Array = []
var _road: Control

func _init() -> void:
	super("banner")

func _ready() -> void:
	back_pressed.connect(func() -> void: closed.emit())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	var group := ButtonGroup.new()
	for id in TABS:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = id == _tab
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
		b.add_theme_font_override("font", load(UiKit.BOLD))
		HudTheme.dress(b, "wood", "amber")
		b.pressed.connect(show_tab.bind(id))
		_tabs[id] = b
		row.add_child(b)
	column.add_child(row)
	column.move_child(row, 1)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree() and _live != null:
			_key = ""
			_live.load_events()
			_live.load_pass()
			_live.load_war()
			_render())

func setup(live: LiveService, session: Session) -> void:
	_live = live
	war.setup(live, session)
	war.claim_requested.connect(func(title: String, items: Array, collect: Callable) -> void: claim_requested.emit(title, items, collect))
	live.changed.connect(_render)

func refresh() -> void:
	_key = ""
	_render()

func show_tab(id: String) -> void:
	_tab = id
	for other: String in _tabs:
		(_tabs[other] as Button).set_pressed_no_signal(other == id)
	scroll.scroll_vertical = 0
	_key = ""
	_render()

func tick(now: int) -> void:
	_now = now
	if _tab == "season":
		war.tick(now)
		war.render()
	for t: Array in _times:
		(t[0] as Label).text = Loc.t(t[1], {"time": Fmt.duration(maxi(0, int(t[2]) - now))})

func _render() -> void:
	if _live == null or not is_visible_in_tree():
		return
	set_title(Loc.t("livePage.title"), Loc.t("settings.back"))
	for id in TABS:
		(_tabs[id] as Button).text = Loc.t("season.tab") if id == "season" else Loc.t("live.tab." + id)
	var key := JSON.stringify([Fmt.lang(), _tab, _live.events.get("events", []) if _tab == "events" else [], _live.season if _tab == "pass" else {}, _live.failed])
	if key == _key:
		if _tab == "season":
			war.render()
		return
	_key = key
	_times = []
	for child in body.get_children():
		body.remove_child(child)
		if child != war:
			child.queue_free()
	if _tab == "season":
		body.add_child(war)
		war.tick(_now)
		war.refresh()
	elif _tab == "events":
		_render_events()
	else:
		_render_pass()
	tick(_now)

func _wait_for(known: bool) -> bool:
	if not known:
		body.add_child(EmptyState.new("trophy", Loc.t("live.offlineEmpty" if _live.failed else "live.loading")))
	return not known

func _render_events() -> void:
	if _wait_for(LiveModel.is_events(_live.events)):
		return
	var list := LiveModel.events(_live.events)
	if list.is_empty():
		body.add_child(EmptyState.new("trophy", Loc.t("live.events.none"), "", "scenes/convoy_hunt"))
		return
	for e: Dictionary in list:
		body.add_child(_event_card(e))
	var how := UiKit.label(Loc.t("live.events.howTo"), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(how)

func _event_card(e: Dictionary) -> Control:
	var lang := Fmt.lang()
	var id := String(e["id"])
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	v.add_child(Picture.banner(String(LiveModel.PICTURES.get(id, "scenes/supply_route")), 150.0, Loc.t("event.%s.name" % id), Loc.t("event.%s.desc" % id)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var points := UiKit.label(Loc.t("livePage.points", {"count": Fmt.amount(lang, e["score"])}), UiKit.TITLE, HudTheme.GOLD, true)
	points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(points)
	row.add_child(UiKit.stat_chip("trophy", Loc.t("live.events.unranked") if e.get("rank") == null else Loc.t("live.events.rank", {"rank": Fmt.amount(lang, e["rank"])})))
	v.add_child(row)
	if bool(e["claimable"]):
		var tier := int(e["tier"])
		var reward := LiveModel.items(LiveModel.tiers_of(id)[tier]["reward"])
		v.add_child(UiKit.label(Loc.t("livePage.ended"), UiKit.BODY, HudTheme.GOLD, true, true))
		v.add_child(RewardChips.build(reward))
		var button := UiKit.primary_button(Loc.t("live.events.claim"))
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.pressed.connect(func() -> void: claim_requested.emit(Loc.t("event.%s.name" % id), reward, _live.claim_event.bind(String(e["key"]))))
		v.add_child(button)
		return card
	v.add_child(_tier_track(e))
	var next := LiveModel.next_tier(e)
	if int(next["tier"]) >= 0:
		v.add_child(UiKit.label(Loc.t("live.events.next", {"have": Fmt.amount(lang, next["have"]), "need": Fmt.amount(lang, next["need"])}), UiKit.BODY, HudTheme.TEXT, false, true))
		v.add_child(RewardChips.build(LiveModel.items(LiveModel.tiers_of(id)[next["tier"]]["reward"])))
	else:
		v.add_child(UiKit.label(Loc.t("live.events.top"), UiKit.BODY, HudTheme.GOLD, true, true))
	v.add_child(_time_line("live.events.ends", int(e["endsAt"])))
	return card

## The rewards as marks on one bar, reached ones lit.
func _tier_track(e: Dictionary) -> Control:
	var tiers := LiveModel.tiers_of(String(e["id"]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	var before := 0
	for i in tiers.size():
		var to := int(tiers[i]["score"])
		var bar := UiKit.progress_bar()
		bar.max_value = 1.0
		bar.step = 0.0
		bar.value = clampf(float(int(e["score"]) - before) / float(to - before), 0.0, 1.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var mark := HudIcon.new("trophy", 26.0)
		mark.set_dimmed(int(e["score"]) < to)
		row.add_child(mark)
		before = to
	return row

func _time_line(key: String, at: int) -> Label:
	var l := UiKit.label("", UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND)
	_times.append([l, key, at])
	return l

func _render_pass() -> void:
	if _wait_for(LiveModel.is_pass(_live.season)):
		return
	var lang := Fmt.lang()
	var view := _live.season
	var top := UiKit.section("xp", Loc.t("live.pass.tier", {"tier": Fmt.amount(lang, view["tier"]), "total": Fmt.amount(lang, LiveModel.pass_tiers().size())}))
	var v := UiKit.card_body(top)
	var progress := LiveModel.pass_progress(view)
	if progress.is_empty():
		v.add_child(UiKit.label(Loc.t("live.pass.max"), UiKit.BODY, HudTheme.GOLD, true, true))
	else:
		var bar := UiKit.progress_bar()
		bar.max_value = 1.0
		bar.step = 0.0
		bar.value = progress["fraction"]
		v.add_child(bar)
		v.add_child(UiKit.label(Loc.t("live.pass.xp", {"have": Fmt.amount(lang, progress["have"]), "need": Fmt.amount(lang, progress["need"])}), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND))
	v.add_child(_time_line("live.pass.season", int(view["endsAt"])))
	var ready := LiveModel.pass_ready(view)
	if not ready.is_empty():
		var all := UiKit.primary_button(Loc.t("livePage.claimAll", {"count": Fmt.amount(lang, ready.size())}))
		all.focus_mode = Control.FOCUS_NONE
		all.pressed.connect(_claim_pass.bind(ready))
		v.add_child(all)
	body.add_child(top)
	if not bool(view.get("premium", false)) and selling.call():
		body.add_child(_premium_card())
	var road := UiKit.card()
	var rows := UiKit.card_body(road)
	rows.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	rows.add_child(_road_head())
	for row: Dictionary in LiveModel.pass_tiers():
		rows.add_child(_stop(row, view))
	body.add_child(road)
	if not selling.call():
		return
	var fair := UiKit.label(Loc.t("live.pass.fairNote"), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
	fair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(fair)

func _premium_card() -> Control:
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("live.pass.premiumHint"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	var button := Button.new()
	button.text = Loc.t("live.pass.unlock")
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	HudTheme.dress(button, "amber")
	button.pressed.connect(func() -> void: store_requested.emit())
	v.add_child(button)
	return card

## The sides of the road there are to show: the premium one for who has it or could.
func _tracks() -> Array:
	return LiveModel.TRACKS if selling.call() or bool(_live.season.get("premium", false)) else ["free"]

func _road_head() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var gap := Control.new()
	gap.custom_minimum_size.x = HudTheme.px(38)
	row.add_child(gap)
	for track in _tracks():
		var l := UiKit.label(Loc.t("live.pass." + track), UiKit.BODY, HudTheme.RING if track == "free" else HudTheme.GOLD, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(l)
	return row

## One stop of the road: its number, and what waits on either side.
func _stop(row: Dictionary, view: Dictionary) -> Control:
	var tier := int(row["tier"])
	var reached := int(view["tier"]) >= tier
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var mark := PanelContainer.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.custom_minimum_size = Vector2.ONE * HudTheme.px(38)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.add_theme_stylebox_override("panel", HudTheme.round_style(Color("7a4a1c") if reached else Color("2e281f"), HudTheme.GOLD if reached else Color("5c5242"), 38.0, 2.0))
	var number := UiKit.label(Fmt.amount(Fmt.lang(), tier), UiKit.BODY, HudTheme.BUTTON_TEXT if reached else HudTheme.TEXT_SECOND, true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_child(number)
	line.add_child(mark)
	for track in _tracks():
		line.add_child(_gift(row[track], track, tier, LiveModel.pass_state(view, track, tier)))
	return line

func _gift(reward: Dictionary, track: String, tier: int, state: String) -> Control:
	var tap := Button.new()
	tap.focus_mode = Control.FOCUS_NONE
	tap.mouse_filter = Control.MOUSE_FILTER_PASS
	tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tap.custom_minimum_size.y = HudTheme.px(58)
	var face := HudTheme.flat(Color("4a3a1a") if state == "ready" else Color("241d15"), 9.0, HudTheme.GOLD if state == "ready" else Color("4a4032"), 1.6)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		tap.add_theme_stylebox_override(s, face)
	tap.disabled = state != "ready"
	tap.pressed.connect(_claim_pass.bind([{"tier": tier, "track": track}]))
	var inside := HBoxContainer.new()
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.set_anchors_preset(Control.PRESET_FULL_RECT)
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	inside.add_theme_constant_override("separation", roundi(HudTheme.px(5)))
	# The one thing worth looking at: a look, then shards, then tokens, else the goods themselves.
	var items := LiveModel.items(reward)
	var best: Dictionary = items[0]
	for kind: String in ["tokens", "item", "shards", "cosmetic"]:
		for item: Dictionary in items:
			if item["kind"] == kind:
				best = item
	if best["kind"] == "resource":
		for item: Dictionary in items:
			inside.add_child(HudIcon.new(String(item["id"]), 22.0))
	else:
		inside.add_child(ItemTile.new(String(best["id"]), -1, 40.0) if best["kind"] == "item" else HudIcon.new({"cosmetic": "trophy", "shards": "shards", "tokens": "clock"}[best["kind"]], 32.0) as Control)
	if best["kind"] != "cosmetic":
		inside.add_child(UiKit.label(Fmt.amount(Fmt.lang(), best["amount"]), UiKit.BODY, HudTheme.TEXT, true))
	if state == "claimed":
		inside.modulate.a = 0.4
	tap.add_child(inside)
	if state != "ready":
		var corner := UiKit.label("✓", UiKit.TITLE, Color("9cc25a"), true) if state == "claimed" else HudIcon.new("lock", 16.0) as Control
		corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		corner.offset_right = -HudTheme.px(4)
		corner.offset_top = HudTheme.px(3)
		tap.add_child(corner)
	return tap

func _claim_pass(list: Array) -> void:
	var rewards: Array = list.map(func(one: Dictionary) -> Variant: return LiveModel.pass_tiers()[int(one["tier"]) - 1][one["track"]])
	claim_requested.emit(Loc.t("live.tab.pass"), LiveModel.added(rewards), _live.claim_pass.bind(list))
