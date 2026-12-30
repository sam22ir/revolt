class_name SweepSheet
extends PageFrame
## "The army is coming": the picture of the column with the time left, who comes against who is home, and the three orders as cards with what
## each one costs. The chosen order is marked; it can be changed until the army arrives, except a move, which happens at once.

signal closed
## The camp has gone to another place: the map and the base are other than they were.
signal moved

const ICONS := {"defend": "power", "hide": "map", "move": "marches"}
const TINTS := {"defend": Color(1.4, 0.95, 0.75), "hide": Color(0.95, 1.2, 0.8), "move": Color(0.85, 1.05, 1.35)}

var _session: Session
var _amounts := {}
var _key := ""
var _now := 0
var _note := ""
var _sending := false
var _gone := false
var _clock_label: Label

func _init() -> void:
	super("npc_patrol")

func _ready() -> void:
	visible = false
	back_pressed.connect(close)

func setup(session: Session) -> void:
	_session = session

func is_open() -> bool:
	return visible

func open(now: int, amounts: Dictionary) -> void:
	_now = now
	_amounts = amounts
	_note = ""
	_gone = false
	_key = ""
	scroll.scroll_vertical = 0
	visible = true
	_render()

func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func refresh() -> void:
	_key = ""
	_render()

## Every frame while open: the countdown moves, and the page closes when the army has come.
func tick(now: int, amounts: Dictionary) -> void:
	if not visible:
		return
	_now = now
	_amounts = amounts
	if _gone:
		return
	if not SweepModel.showing(_session.sweep, now):
		close()
		return
	if _clock_label != null and is_instance_valid(_clock_label):
		_clock_label.text = _intro()
	_render()

func _intro() -> String:
	return Loc.t("sweep.intro", {"time": Fmt.duration(SweepModel.ms_left(_session.sweep, _now))})

func _signature() -> String:
	var pay := SweepModel.can_pay(_session.sweep.get("moveCost", {}), _amounts)
	return JSON.stringify([Fmt.lang(), _session.sweep, _session.state.get("troops", {}), _session.state.get("guards", []), pay, _note, _sending, _gone])

func _render() -> void:
	if not visible or _session == null:
		return
	var key := _signature()
	if key == _key:
		return
	_key = key
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	set_title(Loc.t("sweep.title"), Loc.t("settings.back"))
	if _gone:
		_render_moved()
		return
	var sweep := _session.sweep
	var top := Picture.banner("scenes/sweep", 176.0, "", _intro())
	_clock_label = top.get_child(0).get_child(0) as Label
	body.add_child(top)
	body.add_child(_forces(sweep))
	if _note != "":
		body.add_child(UiKit.warning(Loc.t("reason." + _note)))
	for choice: String in SweepModel.CHOICES:
		body.add_child(_order(choice, sweep))
	if SweepModel.order(sweep) == "":
		var hint := UiKit.label(Loc.t("sweep.noOrder"), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(hint)

## The two sides, face to face, and how a fight would look.
func _forces(sweep: Dictionary) -> Control:
	var lang := Fmt.lang()
	var guards := SweepModel.guards(_session.state, float(sweep.get("arriveAt", 0)))
	# Friends on guard fight beside the camp's own.
	var home := {"infantry": SweepModel.total(_session.state.get("troops", {})) + guards}
	var card := UiKit.card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	row.add_child(_side("troop_infantry", Loc.t("sweep.home"), Fmt.amount(lang, SweepModel.total(home)), HudTheme.TEXT))
	row.add_child(_side("npc_patrol", Loc.t("sweep.force"), Fmt.amount(lang, SweepModel.total(sweep["force"])), HudTheme.LACKING))
	UiKit.card_body(card).add_child(row)
	var odds := SweepModel.odds(sweep, home)
	var parts := [[maxi(1, SweepModel.total(home)), Color("7d9a3a")], [maxi(1, SweepModel.total(sweep["force"])), Color("a8432f")]]
	UiKit.card_body(card).add_child(SegmentBar.new(float(parts[0][0]) + float(parts[1][0]), parts))
	var line := UiKit.label(Loc.t("sweep.odds." + odds), UiKit.BODY, {"good": Color("9cc25a"), "even": HudTheme.GOLD, "bad": HudTheme.LACKING}[odds], true, true)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.card_body(card).add_child(line)
	if guards > 0:
		UiKit.card_body(card).add_child(UiKit.fact("lend_hand", Loc.t("together.guardsHere", {"count": Fmt.amount(lang, guards)})))
	return card

func _side(icon_name: String, word: String, count: String, colour: Color) -> Control:
	var side := HBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	side.add_child(HudIcon.new(icon_name, 46.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -roundi(HudTheme.px(4)))
	words.add_child(UiKit.label(count, UiKit.BIG + 4.0, colour, true))
	words.add_child(UiKit.label(word, UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	side.add_child(words)
	return side

func _order(choice: String, sweep: Dictionary) -> Control:
	var lang := Fmt.lang()
	var mine := SweepModel.order(sweep) == choice
	var card := UiKit.card()
	(card.get_theme_stylebox("panel") as FrameBox).frame_tint = TINTS[choice] if not mine else Color(1.6, 1.35, 0.7)
	var v := UiKit.card_body(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(11)))
	row.add_child(HudIcon.new(ICONS[choice], 48.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", roundi(HudTheme.px(2)))
	words.add_child(UiKit.label(Loc.t("sweep.%s.name" % choice), UiKit.BODY + 3.0, HudTheme.TEXT, true, true))
	words.add_child(UiKit.label(Loc.t("sweep.%s.desc" % choice, {"days": Fmt.amount(lang, SweepModel.moved_days())}), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	row.add_child(words)
	v.add_child(row)
	var table: Dictionary = sweep[{"defend": "defeatLoss", "hide": "hideLoss", "move": "moveCost"}[choice]]
	var chips: Array = [UiKit.label(Loc.t({"defend": "sweep.ifLost", "hide": "sweep.loses", "move": "sweep.costs"}[choice]), UiKit.SMALL, HudTheme.TEXT_SECOND)]
	var items := SweepModel.amounts(table)
	for item: Dictionary in items:
		chips.append(UiKit.cost_chip(item["id"], Fmt.amount(lang, item["amount"]), choice == "move" and float(_amounts.get(item["id"], 0.0)) < float(item["amount"])))
	if items.is_empty():
		chips.append(UiKit.label(Loc.t("sweep.nothing"), UiKit.BODY, HudTheme.TEXT, true))
	v.add_child(UiKit.chips(chips))
	if mine:
		var mark := UiKit.badge("✓ " + Loc.t("sweep.chosen"), Color("4f6c24"))
		mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(mark)
		return card
	var button := UiKit.primary_button(Loc.t("sweep.choose"))
	button.name = "Choose_" + choice
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	button.disabled = _sending or (choice == "move" and not SweepModel.can_pay(table, _amounts))
	button.pressed.connect(choose.bind(choice))
	v.add_child(button)
	return card

func choose(choice: String) -> void:
	if _sending:
		return
	_sending = true
	_note = ""
	_render()
	var verdict: Dictionary = await _session.order_sweep(choice)
	_sending = false
	if verdict["ok"]:
		GameSound.play("march")
		if choice == "move":
			_gone = true
			moved.emit()
		else:
			# The answer carries the base alone: the order shows at once, and the next state brings the server's.
			_session.sweep["choice"] = choice
		_session.refresh()
	elif verdict["reason"] != "":
		_note = "unreachable" if verdict["reason"] == "error" else String(verdict["reason"])
	_key = ""
	_render()

func _render_moved() -> void:
	body.add_child(Picture.banner("scenes/night", 300.0, Loc.t("sweep.movedTitle"), Loc.t("sweep.movedBody")))
	var button := UiKit.primary_button(Loc.t("taleUi.close"))
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(close)
	body.add_child(button)
