class_name SeasonView
extends VBoxContainer
## The Season tab of the Events page: where the season stands on its way (regions, capital, freedom), the capital and the attack on it, the
## player's points and what they will bring, who is at the front, and the names kept from the seasons before.

signal claim_requested(title: String, items: Array, collect: Callable)
signal parade_requested(name: String)

const LAND := Color("c4552f")

var _live: LiveService
var _session: Session
var _key := ""
var _now := 0
var _asking := false
var _share := 1.0
var _tactic := ""
var _busy := false
var _note := ""
var _good := ""
## [label, words, epoch ms]: counted down in place.
var _times: Array = []
var _way: Control

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(HudTheme.px(8)))

func setup(live: LiveService, session: Session) -> void:
	_live = live
	_session = session

func refresh() -> void:
	_key = ""
	render()

func tick(now: int) -> void:
	_now = now
	for t: Array in _times:
		(t[0] as Label).text = Loc.t(t[1], {"time": Fmt.duration(maxf(0.0, float(t[2]) - now))})

func render() -> void:
	if _live == null or not is_visible_in_tree():
		return
	var view := _live.war
	var ready_now: bool = SeasonModel.is_view(view) and float(view.get("readyAt", 0)) <= _now
	var key := JSON.stringify([Fmt.lang(), view, _live.failed, _asking, _share, _tactic, _busy, _note, _good, ready_now, _session.state.get("troops")])
	if key == _key:
		return
	_key = key
	_times = []
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if not SeasonModel.is_view(view):
		add_child(EmptyState.new("season", Loc.t("live.offlineEmpty" if _live.failed else "live.loading")))
		return
	var phase := String(view["phase"])
	if view.get("claim") is Dictionary:
		add_child(_claim_card(view["claim"]))
	add_child(_picture(view, phase))
	if phase != "before":
		add_child(_walls_card(view, phase))
		if phase == "capital":
			add_child(_attack_card(view, ready_now))
		add_child(_points_card(view))
		add_child(_front_card(view["leaders"], Loc.t("season.leaders")))
	if not (view["past"] as Array).is_empty():
		add_child(_past_card(view["past"]))
	tick(_now)

func _countdown(at: Dictionary, size_px: float, colour: Color) -> Label:
	var l := UiKit.label("", size_px, colour, true, true)
	_times.append([l, at["key"], at["at"]])
	return l

func _picture(view: Dictionary, phase: String) -> Control:
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	var name := Loc.t("season.name", {"n": Fmt.amount(Fmt.lang(), int(view["index"]) + 1)})
	v.add_child(Picture.banner("scenes/parade" if phase == "free" else "scenes/capital", 210.0, name if phase == "before" else Loc.t("season." + phase), "" if phase == "before" else name))
	if phase != "before":
		_way = WayView.new(view, func() -> int: return _now)
		v.add_child(_way)
	v.add_child(_countdown(SeasonModel.next(view), UiKit.BODY + 1.0, HudTheme.GOLD))
	v.add_child(UiKit.label(Loc.t("season.%sText" % phase), UiKit.BODY, HudTheme.TEXT, false, true))
	if view.get("fall") is Dictionary:
		v.add_child(UiKit.fact("victory", Loc.t("season.brokenBy", {"name": _who(view["fall"])}), HudTheme.GOLD))
		var again := _button(Loc.t("season.watch"), "blue")
		again.pressed.connect(func() -> void: parade_requested.emit(_who(view["fall"])))
		v.add_child(again)
	return card

static func _who(fall: Dictionary) -> String:
	return String(fall["name"]) if fall.get("alliance") == null else "[%s] %s" % [fall["alliance"], fall["name"]]

func _walls_card(view: Dictionary, phase: String) -> Control:
	var lang := Fmt.lang()
	var card := UiKit.section("npc_fortified_line", Loc.t("season.stop2"))
	var v := UiKit.card_body(card)
	var left := SeasonModel.walls_left(view)
	if phase in ["capital", "free", "truce"]:
		v.add_child(SegmentBar.new(float(view["walls"]), [[left, LAND]]))
		v.add_child(UiKit.label(Loc.t("season.walls", {"left": Fmt.amount(lang, left), "all": Fmt.amount(lang, view["walls"])}), UiKit.BODY + 1.0, HudTheme.TEXT, true))
	var chips: Array = [UiKit.stat_chip("victory", Loc.t("season.held", {"count": Fmt.amount(lang, view["held"])})), UiKit.stat_chip("hammer", Loc.t("season.weaker", {"pct": Fmt.amount(lang, SeasonModel.weaker(view))}))]
	if phase != "regions":
		chips.append(UiKit.stat_chip("power", Loc.t("season.mine", {"count": Fmt.amount(lang, view["mine"])})))
	v.add_child(UiKit.chips(chips))
	return card

func _attack_card(view: Dictionary, ready_now: bool) -> Control:
	var lang := Fmt.lang()
	var stands := String(view["posture"])
	if _tactic == "":
		_tactic = TacticModel.best(stands)
	var card := UiKit.section("marches", Loc.t("season.attackTitle") if _asking else Loc.t("season.today"))
	var v := UiKit.card_body(card)
	v.add_child(UiKit.chips([UiKit.stat_chip("search", Loc.t("posture." + stands)), UiKit.stat_chip("power", Loc.t("tactic.%s.name" % TacticModel.best(stands))), UiKit.stat_chip("troop_" + KindModel.best(stands), Loc.t("troop.%s.name" % KindModel.best(stands)))]))
	if _good != "":
		v.add_child(UiKit.fact("victory", _good, HudTheme.GOLD))
	if _note != "":
		v.add_child(UiKit.warning(Loc.t("reason." + _note)))
	if not ready_now:
		_asking = false
		v.add_child(_countdown({"key": "season.readyIn", "at": view["readyAt"]}, UiKit.BODY, HudTheme.TEXT_SECOND))
		return card
	if not _asking:
		var open := _button(Loc.t("season.attack"), "green")
		open.pressed.connect(func() -> void:
			_asking = true
			_good = ""
			_note = ""
			refresh())
		v.add_child(open)
		return card
	var home: Dictionary = _session.state.get("troops", {})
	v.add_child(UiKit.label(Loc.t("season.attackText"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	v.add_child(UiKit.label(Loc.t("season.share"), UiKit.SMALL + 1.0, HudTheme.RING, true))
	var shares := _row()
	for s in SeasonModel.SHARES:
		var b := _button(Fmt.amount(lang, KindModel.count(SeasonModel.force(home, s))), "blue" if is_equal_approx(s, _share) else "wood")
		b.pressed.connect(func() -> void:
			_share = s
			refresh())
		shares.add_child(b)
	v.add_child(shares)
	var plans := _row()
	for id: String in TacticModel.ids():
		var b := _button(Loc.t("tactic.%s.name" % id), "blue" if id == _tactic else "wood")
		b.pressed.connect(func() -> void:
			_tactic = id
			refresh())
		plans.add_child(b)
	v.add_child(plans)
	var troops := SeasonModel.force(home, _share)
	var worth: Dictionary = DangerModel.strength(_session.state, _session.background)
	var guess := SeasonModel.expect(troops, _tactic, stands, float(worth.get(_tactic, 1.0)))
	v.add_child(UiKit.fact("power", Loc.t("season.expect", {"count": Fmt.amount(lang, guess["damage"])}), HudTheme.GOLD))
	v.add_child(UiKit.fact("wounded", Loc.t("season.loses", {"count": Fmt.amount(lang, guess["hurt"])}), HudTheme.TEXT_SECOND))
	var go := _button(Loc.t("season.attack"), "green")
	go.disabled = _busy or KindModel.count(troops) == 0
	go.pressed.connect(_send.bind(troops))
	v.add_child(go)
	return card

func _send(troops: Dictionary) -> void:
	_busy = true
	refresh()
	var picks: Variant = DangerModel.best_heroes(_session.state, _session.background, _tactic)
	var reply := await _live.assault(troops, picks, _tactic)
	_busy = false
	_note = ""
	if reply["ok"]:
		_asking = false
		GameSound.play("march")
		_good = Loc.t("season.hit", {"count": Fmt.amount(Fmt.lang(), reply["damage"])})
		if reply["fell"]:
			parade_requested.emit(PlayerNameModel.display(_session.account))
	elif reply["reason"] != "":
		_note = String(reply["reason"]) if reply["reason"] != "error" else "unreachable"
	refresh()

## The player's points against the steps of the reward, the reached ones lit.
func _points_card(view: Dictionary) -> Control:
	var lang := Fmt.lang()
	var card := UiKit.section("trophy", Loc.t("season.points"))
	UiKit.section_value(card, Fmt.amount(lang, view["points"]))
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("season.how"), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true))
	v.add_child(UiKit.label(Loc.t("season.steps"), UiKit.SMALL + 1.0, HudTheme.RING, true))
	var steps: Array = view["steps"]
	for i in steps.size():
		var reached: bool = i <= int(view["step"])
		v.add_child(UiKit.label(("✓ " if reached else "") + Loc.t("season.stepAt", {"count": Fmt.amount(lang, steps[i]["points"])}), UiKit.BODY, HudTheme.GOLD if reached else HudTheme.TEXT, true))
		v.add_child(RewardChips.build(LiveModel.items(steps[i]["reward"])))
	v.add_child(UiKit.divider())
	v.add_child(UiKit.label(Loc.t("season.fallBonus"), UiKit.BODY, HudTheme.TEXT, true, true))
	v.add_child(RewardChips.build(LiveModel.items(view["fallReward"])))
	return card

func _front_card(names: Array, title: String) -> Control:
	var card := UiKit.section("heroes", title)
	var v := UiKit.card_body(card)
	for board in ["players", "alliances"]:
		v.add_child(UiKit.label(Loc.t("season." + board), UiKit.SMALL + 1.0, HudTheme.RING, true))
		var rows := SeasonModel.board(names, board)
		if rows.is_empty():
			v.add_child(UiKit.label(Loc.t("season.nobody"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
		for r: Dictionary in rows:
			v.add_child(_name_row(r))
	return card

func _name_row(r: Dictionary) -> Control:
	var lang := Fmt.lang()
	var who := String(r["name"]) if r.get("tag") == null else "[%s] %s" % [r["tag"], r["name"]]
	var mine: bool = r["board"] == "players" and String(r["name"]) == String(_session.account.get("handle", ""))
	var row := UiKit.stat_row(null, "%s. %s" % [Fmt.amount(lang, r["rank"]), who], Fmt.amount(lang, r["score"]))
	(row.get_child(0) as Label).add_theme_color_override("font_color", HudTheme.GOLD if mine or int(r["rank"]) == 1 else HudTheme.TEXT)
	return row

func _past_card(past: Array) -> Control:
	var card := UiKit.section("book", Loc.t("season.past"))
	var v := UiKit.card_body(card)
	for p: Dictionary in past:
		if v.get_child_count() > 0:
			v.add_child(UiKit.divider())
		v.add_child(UiKit.label("%s · %s" % [Loc.t("season.name", {"n": Fmt.amount(Fmt.lang(), int(p["season"]) + 1)}), Loc.t("season.pastFell" if p.get("fall") is Dictionary else "season.pastHeld")], UiKit.BODY + 1.0, HudTheme.GOLD, true, true))
		if p.get("fall") is Dictionary:
			v.add_child(UiKit.fact("victory", Loc.t("season.brokenBy", {"name": _who(p["fall"])}), HudTheme.TEXT))
		for board in ["alliances", "players"]:
			for r: Dictionary in SeasonModel.board(p["names"], board):
				v.add_child(_name_row(r))
	return card

func _claim_card(claim: Dictionary) -> Control:
	var card := UiKit.section("gift", Loc.t("season.claimTitle", {"n": Fmt.amount(Fmt.lang(), int(claim["season"]) + 1)}))
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("season.claimText"), UiKit.BODY, HudTheme.TEXT, false, true))
	var items := LiveModel.items(claim["reward"])
	v.add_child(RewardChips.build(items))
	var b := _button(Loc.t("season.claim"), "green")
	b.pressed.connect(func() -> void: claim_requested.emit(Loc.t("season.claimTitle", {"n": Fmt.amount(Fmt.lang(), int(claim["season"]) + 1)}), items, _live.claim_season))
	v.add_child(b)
	return card

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	return row

func _button(text: String, kind: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 1.0))
	b.add_theme_font_override("font", load(UiKit.BOLD))
	HudTheme.dress(b, kind)
	return b

## The season as a road with three stops: a marker walks it from the regions to the capital and on to freedom.
class WayView extends Control:
	const STOPS := ["victory", "npc_fortified_line", "banner"]
	var _view: Dictionary
	var _clock: Callable

	func _init(view: Dictionary, clock: Callable) -> void:
		_view = view
		_clock = clock
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = HudTheme.px(62.0)

	func _draw() -> void:
		var way := SeasonModel.way(_view, float(_clock.call()))
		var rtl := is_layout_rtl()
		var r := HudTheme.px(17.0)
		var y := r + HudTheme.px(3.0)
		var a := Vector2(size.x * 0.12, y)
		var b := Vector2(size.x * 0.88, y)
		if rtl:
			var c := a
			a = b
			b = c
		draw_line(a, b, Color("2a1c11"), HudTheme.px(9.0), true)
		draw_line(a, a.lerp(b, way), HudTheme.GOLD, HudTheme.px(5.0), true)
		var font: Font = load(UiKit.BOLD)
		var px := HudTheme.font(UiKit.SMALL)
		for i in 3:
			var at := a.lerp(b, i * 0.5)
			var on := way >= i * 0.5 - 0.001
			draw_circle(at, r + HudTheme.px(2.0), Color("2a1c11"))
			draw_circle(at, r, Color("7a5a2c") if on else Color("463527"))
			var s := r * 1.5
			draw_texture_rect(HudIcon.load_texture(STOPS[i]), Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color.WHITE if on else Color(0.55, 0.52, 0.5))
			var text := Loc.t("season.stop%d" % (i + 1))
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, Vector2(clampf(at.x - w * 0.5, 0.0, size.x - w), y + r + HudTheme.px(17.0)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, HudTheme.GOLD if on else HudTheme.TEXT_SECOND)
