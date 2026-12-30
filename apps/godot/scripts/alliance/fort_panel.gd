class_name FortPanel
extends VBoxContainer
## The Fort tab of the Alliance page: the great fort as a picture that burns as it is worn down, its three parts with what each pays, and who
## struck hardest this week.

signal claim_requested(title: String, items: Array, collect: Callable)

var _live: LiveService
var _key := ""
var _time: Label
## The race run on it (it keeps itself).
var race := ContestPanel.new()

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(HudTheme.px(8)))

func setup(live: LiveService) -> void:
	_live = live
	live.changed.connect(render)
	race.setup(live)
	race.claim_requested.connect(func(title: String, items: Array, collect: Callable) -> void: claim_requested.emit(title, items, collect))

func refresh() -> void:
	_key = ""
	render()
	race.refresh()

func tick(now: int) -> void:
	race.tick(now)
	if _time != null and is_instance_valid(_time) and FortModel.is_view(_live.fort):
		_time.text = Loc.t("fort.ends", {"time": Fmt.duration(maxi(0, int(_live.fort["endsAt"]) - now))})

func render() -> void:
	if _live == null or not is_visible_in_tree():
		return
	var key := JSON.stringify([Fmt.lang(), _live.fort, _live.failed, _live.fort_known])
	if key == _key:
		return
	_key = key
	_time = null
	for child in get_children():
		remove_child(child)
		if child != race:
			child.queue_free()
	if not FortModel.is_view(_live.fort):
		add_child(EmptyState.new("npc_fortified_line", Loc.t("fort.failed" if _live.failed else "alliance.loading")))
		return
	var lang := Fmt.lang()
	var view := _live.fort
	var worn := clampf(float(view["damage"]) / float(FortModel.strength(view)), 0.0, 1.0)
	var picture := Picture.banner("scenes/fort", 190.0, Loc.t("fort.down" if FortModel.fallen(view) else "fort.title"), "")
	picture.self_modulate = Color.WHITE.lerp(Color(1.0, 0.72, 0.55), worn)
	add_child(picture)
	var card := UiKit.card()
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("fort.intro"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	v.add_child(SegmentBar.new(float(FortModel.strength(view)), [[mini(int(view["damage"]), FortModel.strength(view)), Color("c4552f")]]))
	v.add_child(UiKit.label(Loc.t("fort.damage", {"have": Fmt.amount(lang, view["damage"]), "need": Fmt.amount(lang, FortModel.strength(view))}), UiKit.BODY, HudTheme.TEXT, true))
	v.add_child(UiKit.label(Loc.t("fort.mine", {"count": Fmt.amount(lang, view["mine"])}), UiKit.BODY, HudTheme.GOLD, true))
	_time = UiKit.label("", UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND)
	v.add_child(_time)
	add_child(card)
	for part: Dictionary in view["parts"]:
		add_child(_part(view, part))
	add_child(_top(view))
	add_child(race)
	race.refresh()

func _part(view: Dictionary, part: Dictionary) -> Control:
	var state := FortModel.part_state(view, part)
	var title := Loc.t("fort.part." + String(part["id"]))
	var row := ListRow.new("victory" if state != "standing" else "npc_fortified_line", false)
	row.title.text = title
	row.subtitle.text = Loc.t("fort.at", {"count": Fmt.amount(Fmt.lang(), part["at"])})
	var items := LiveModel.items(part["reward"])
	row.extra.add_child(RewardChips.build(items))
	if state == "ready":
		var button := Button.new()
		button.text = Loc.t("fort.claim")
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(84, UiKit.TAP) * HudTheme.SCALE
		HudTheme.make_primary(button)
		button.pressed.connect(func() -> void: claim_requested.emit(title, items, _live.claim_fort.bind(String(part["id"]))))
		row.trailing.add_child(button)
	elif state == "claimed":
		row.trailing.add_child(UiKit.badge(Loc.t("fort.claimed"), Color("305561")))
	return row

func _top(view: Dictionary) -> Control:
	var lang := Fmt.lang()
	var card := UiKit.section("trophy", Loc.t("fort.top"))
	var v := UiKit.card_body(card)
	if (view["top"] as Array).is_empty():
		v.add_child(UiKit.label(Loc.t("fort.nobody"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	var place := 0
	for r: Dictionary in view["top"]:
		place += 1
		var row := UiKit.stat_row(null, "%s. %s" % [Fmt.amount(lang, place), r["name"]], Fmt.amount(lang, r["damage"]))
		(row.get_child(0) as Label).add_theme_color_override("font_color", HudTheme.GOLD if bool(r["mine"]) else HudTheme.TEXT)
		v.add_child(row)
	return card
