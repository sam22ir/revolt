class_name AllianceBuildingSheet
extends Control
## The sheet over the alliance page for one building action: start a building on a spot (the leader), donate to a build, or send worker
## troops to it. It reads the session (the alliance view, the base's resources and troops) to bound each control, and asks the session
## for the action; a refusal's reason shows on the sheet and a success closes it (the session fetches the alliance again).

enum Kind { BUILD, DONATE, WORKERS }

## The leader asked to pick the build's spot on the map (the page steps aside; the shell brings the spot back with resume_spot).
signal pick_requested(building: String)

var _session: Session
var _kind := Kind.BUILD
var _building := ""
var _busy := false
## The controls of the open sheet: the spot's column and row, the donation per resource, and the workers to send.
var _steppers := {}
var _column: Stepper
var _row: Stepper
var _workers: Stepper
var _title := UiKit.label("", UiKit.BODY + 2.0, HudTheme.RING, true, true)
var _hint := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _body := VBoxContainer.new()
var _note := UiKit.warning("")
var _close := Button.new()
var _act := UiKit.primary_button("")

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = HudTheme.px(320)
	card.add_theme_stylebox_override("panel", HudTheme.sheet(18.0, 18.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	box.add_child(_title)
	box.add_child(_hint)
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	box.add_child(_body)
	box.add_child(_note)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_close.focus_mode = Control.FOCUS_NONE
	_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudTheme.dress(_close, "wood")
	_close.pressed.connect(close)
	_act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_act.pressed.connect(_on_act)
	answers.add_child(_close)
	answers.add_child(_act)
	box.add_child(answers)
	card.add_child(box)
	centre.add_child(card)

## Connects the sheet to the session it acts for.
func setup(session: Session) -> void:
	_session = session

## Shows the sheet for `kind` ("build", "donate" or "workers") on `building` (the id; a build starts on the HQ's tile).
## `spot` (a tile picked on the map) fills the build's spot steppers; (-1, -1) keeps the HQ's tile.
func open(kind: String, building: String, spot := Vector2i(-1, -1)) -> void:
	_building = building
	_kind = _kind_of(kind)
	_note.visible = false
	_busy = false
	_build_body()
	if spot.x >= 0 and _kind == Kind.BUILD and _column != null:
		_column.set_value(float(spot.x))
		_row.set_value(float(spot.y))
	visible = true
	_retranslate()

func close() -> void:
	visible = false
	_steppers.clear()

func _kind_of(kind: String) -> Kind:
	match kind:
		"donate":
			return Kind.DONATE
		"workers":
			return Kind.WORKERS
	return Kind.BUILD

## A new count control whose changes keep the action button right.
func _stepper() -> Stepper:
	var s := Stepper.new()
	s.changed.connect(func(_v: int) -> void: _refresh_act())
	return s

func _building_view() -> Dictionary:
	if _session == null or not _session.alliance is Dictionary:
		return {}
	var list: Variant = _session.alliance.get("buildings")
	if list is Array:
		for b: Variant in list:
			if b is Dictionary and String(b.get("building", "")) == _building:
				return b
	return {}

func _hq() -> Dictionary:
	var hq: Variant = _session.alliance.get("hq") if _session != null and _session.alliance is Dictionary else null
	return hq if hq is Dictionary else {"x": 0, "y": 0}

func _troops_home() -> int:
	if _session == null:
		return 0
	var troops: Variant = _session.state.get("troops", {})
	var worker := AllianceBuildingsModel.worker_troop(_era())
	return int(troops.get(worker, 0)) if troops is Dictionary else 0

func _era() -> String:
	return EraModel.era_of(_session.era) if _session != null else "liberation"

func _name() -> String:
	return Loc.t("alliance.buildingDef.%s.name" % _building)

func _build_body() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_steppers.clear()
	match _kind:
		Kind.BUILD:
			_build_spot()
		Kind.DONATE:
			_build_donation()
		Kind.WORKERS:
			_build_workers()

func _build_spot() -> void:
	var hq := _hq()
	var last := maxi(0, AllianceBuildingsModel.map_size() - 1)
	_column = _stepper()
	_row = _stepper()
	for pair: Array in [[_column, "spotX", int(hq["x"])], [_row, "spotY", int(hq["y"])]]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
		var label := UiKit.label(Loc.t("alliance.buildings." + pair[1]), UiKit.BODY, HudTheme.TEXT)
		# One width for both labels, so the two count controls line up (the widest label fits this).
		label.custom_minimum_size.x = HudTheme.px(76)
		line.add_child(label)
		var stepper: Stepper = pair[0]
		stepper.set_maximum(last)
		stepper.set_value(float(pair[2]))
		stepper.retranslate(Loc.t("alliance.buildings." + pair[1]))
		line.add_child(stepper)
		_body.add_child(line)
	var pick := Button.new()
	pick.focus_mode = Control.FOCUS_NONE
	pick.text = Loc.t("alliance.buildings.pickOnMap")
	HudTheme.dress(pick, "wood")
	pick.pressed.connect(func() -> void: pick_requested.emit(_building))
	_body.add_child(pick)

func _build_donation() -> void:
	var b := _building_view()
	var held: Dictionary = _session.resources if _session != null else {}
	var need := AllianceBuildingsModel.ints(b.get("donationNeed", {}))
	var donated := AllianceBuildingsModel.ints(b.get("donated", {}))
	var left := AllianceBuildingsModel.donation_left(b)
	var lang := Fmt.lang()
	for r: String in left:
		var available := mini(int(left[r]), int(held.get(r, 0)))
		var line := VBoxContainer.new()
		line.add_child(UiKit.label(Loc.t("alliance.buildings.donateLine", {
			"resource": Loc.t("resource." + r), "given": Fmt.amount(lang, int(donated.get(r, 0))), "need": Fmt.amount(lang, int(need.get(r, 0))),
			"held": Fmt.amount(lang, int(held.get(r, 0)))}), UiKit.SMALL, HudTheme.TEXT))
		var stepper := _stepper()
		stepper.set_maximum(maxi(0, available))
		stepper.set_value(0.0)
		stepper.retranslate(Loc.t("alliance.buildings.donate"))
		line.add_child(stepper)
		_steppers[r] = stepper
		_body.add_child(line)
	if left.is_empty():
		_body.add_child(UiKit.label(Loc.t("alliance.buildings.donationDone"), UiKit.BODY, HudTheme.TEXT, false, true))

func _build_workers() -> void:
	var b := _building_view()
	var most := AllianceBuildingsModel.workers_max(b, _troops_home())
	_workers = _stepper()
	_workers.set_maximum(most)
	_workers.set_value(float(most))
	_workers.retranslate(Loc.t("alliance.buildings.sendCount"))
	var worker := AllianceBuildingsModel.worker_troop(_era())
	_body.add_child(UiKit.label(Loc.t("alliance.buildings.workersNeeded", {"count": Fmt.amount(Fmt.lang(), AllianceBuildingsModel.workers_wanted(b))}), UiKit.BODY, HudTheme.TEXT, false, true))
	if most <= 0:
		_body.add_child(UiKit.label(Loc.t("alliance.buildings.noTroops", {"troop": Loc.t("troop.%s.name" % worker)}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	_body.add_child(_workers)

func _retranslate() -> void:
	match _kind:
		Kind.BUILD:
			_title.text = Loc.t("alliance.buildings.buildTitle")
			_hint.text = Loc.t("alliance.buildings.buildHint")
			_act.text = Loc.t("alliance.buildings.start")
		Kind.DONATE:
			_title.text = Loc.t("alliance.buildings.donateTitle", {"name": _name()})
			_hint.text = Loc.t("alliance.buildings.donateHint")
			_act.text = Loc.t("alliance.buildings.give")
		Kind.WORKERS:
			_title.text = Loc.t("alliance.buildings.sendTitle", {"name": _name()})
			_hint.text = Loc.t("alliance.buildings.sendHint", {"troop": Loc.t("troop.%s.name" % AllianceBuildingsModel.worker_troop(_era()))})
			_act.text = Loc.t("alliance.buildings.send")
	_close.text = Loc.t("alliance.buildings.close")
	_refresh_act()

## The action button is open only when the sheet has something to send.
func _refresh_act() -> void:
	match _kind:
		Kind.BUILD:
			_act.disabled = _busy
		Kind.DONATE:
			_act.disabled = _busy or _offer().is_empty()
		Kind.WORKERS:
			_act.disabled = _busy or _workers.value <= 0

## The donation offer from the steppers: resources with a positive amount only.
func _offer() -> Dictionary:
	var out := {}
	for r: String in _steppers:
		var n: int = _steppers[r].value
		if n > 0:
			out[r] = n
	return out

func _on_act() -> void:
	if _busy or _session == null:
		return
	_busy = true
	_act.disabled = true
	_note.visible = false
	var verdict: Dictionary
	match _kind:
		Kind.BUILD:
			verdict = await _session.start_build(_building, _column.value, _row.value)
		Kind.DONATE:
			verdict = await _session.donate_to_build(_building, _offer())
		_:
			verdict = await _session.send_workers(_building, _workers.value)
	_busy = false
	if verdict["ok"]:
		close()
		return
	_refresh_act()
	if verdict["reason"] != "":
		UiKit.set_warning(_note, Loc.t("reason." + String(verdict["reason"])))
		_note.visible = true
