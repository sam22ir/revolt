class_name ContestPanel
extends VBoxContainer
## The race of the alliances, under the great fort it is run on: who did it the most harm this week, the prizes, and last week's to collect.

signal claim_requested(title: String, items: Array, collect: Callable)

const MEDALS := [Color("e0b04a"), Color("b9bcc2"), Color("b9793f")]

var _live: LiveService
var _key := ""
var _time: Label

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(HudTheme.px(8)))

func setup(live: LiveService) -> void:
	_live = live
	live.changed.connect(render)

static func is_view(v: Variant) -> bool:
	return v is Dictionary and v.get("rows") is Array and v.get("prizes") is Array and WireCheck.is_num(v.get("endsAt"))

## Whether last week's prize waits for the player.
static func waits(v: Dictionary) -> bool:
	return is_view(v) and v.get("last") is Dictionary and bool(v["last"].get("waits", false))

func refresh() -> void:
	_key = ""
	render()

func tick(now: int) -> void:
	if _time != null and is_instance_valid(_time) and is_view(_live.contest):
		_time.text = Loc.t("contest.ends", {"time": Fmt.duration(maxi(0, int(_live.contest["endsAt"]) - now))})

func render() -> void:
	if _live == null or not is_visible_in_tree():
		return
	var key := JSON.stringify([Fmt.lang(), _live.contest])
	if key == _key:
		return
	_key = key
	_time = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not is_view(_live.contest):
		return
	var lang := Fmt.lang()
	var view := _live.contest
	if view.get("last") is Dictionary:
		var last := UiKit.section("gift", Loc.t("contest.lastWeek", {"rank": Fmt.amount(lang, view["last"]["rank"])}))
		var items := LiveModel.items(view["last"]["prize"])
		UiKit.card_body(last).add_child(RewardChips.build(items))
		if waits(view):
			var b := UiKit.primary_button(Loc.t("contest.claim"))
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func() -> void: claim_requested.emit(Loc.t("contest.title"), items, _live.claim_contest))
			UiKit.card_body(last).add_child(b)
		add_child(last)
	var card := UiKit.section("contest", Loc.t("contest.title"))
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("contest.text"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	if (view["rows"] as Array).is_empty():
		v.add_child(UiKit.label(Loc.t("contest.none"), UiKit.BODY, HudTheme.TEXT, true, true))
	var top := 1.0
	for r: Dictionary in view["rows"]:
		top = maxf(top, float(r["points"]))
	for r: Dictionary in view["rows"]:
		var place := int(r["rank"])
		var colour: Color = MEDALS[place - 1] if place <= 3 else HudTheme.TEXT_SECOND
		var row := UiKit.stat_row(null, "%s. [%s] %s" % [Fmt.amount(lang, place), r["tag"], r["name"]], Fmt.amount(lang, r["points"]))
		(row.get_child(0) as Label).add_theme_color_override("font_color", HudTheme.GOLD if bool(r["mine"]) else HudTheme.TEXT)
		v.add_child(row)
		v.add_child(SegmentBar.new(top, [[float(r["points"]), colour]]))
	_time = UiKit.label("", UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND)
	v.add_child(_time)
	add_child(card)
	var prizes := UiKit.section("trophy", Loc.t("contest.prizes"))
	var p := UiKit.card_body(prizes)
	for i in (view["prizes"] as Array).size():
		p.add_child(UiKit.label(Loc.t("contest.place%d" % (i + 1)), UiKit.BODY, MEDALS[i] if i < 3 else HudTheme.TEXT, true))
		p.add_child(RewardChips.build(LiveModel.items(view["prizes"][i])))
	p.add_child(UiKit.label(Loc.t("contest.least", {"count": Fmt.amount(lang, view["least"])}), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true))
	add_child(prizes)
