class_name AllianceBuildingSheet
extends Control
## The sheet over the alliance page for one building action: donate to a build, or send soldiers to it. (Starting a building is
## the map's ghost, see SpotPickBar.) It reads the session (the alliance view, the base's resources and troops) to bound each control,
## and asks the session for the action; a refusal's reason shows on the sheet and a success closes it (the session fetches the alliance).

enum Kind { DONATE, WORKERS }

var _session: Session
var _kind := Kind.DONATE
var _building := ""
var _busy := false
## The controls of the open sheet: the donation per resource, and the soldiers to send.
var _steppers := {}
var _workers: Stepper
var _sooner := UiKit.label("", UiKit.BODY, HudTheme.GOLD, true, true)
## Why Give is off on a donation (no stock, or nothing picked yet); empty when Give is on.
var _why := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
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
	box.add_child(_why)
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

## Shows the sheet for `kind` ("donate" or "workers") on `building` (the id).
func open(kind: String, building: String) -> void:
	_building = building
	_kind = Kind.WORKERS if kind == "workers" else Kind.DONATE
	_note.visible = false
	_busy = false
	_build_body()
	visible = true
	_retranslate()

func close() -> void:
	visible = false
	_steppers.clear()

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

func _troops_home() -> int:
	if _session == null:
		return 0
	var troops: Variant = _session.state.get("troops", {})
	var worker := AllianceBuildingsModel.worker_troop(_era())
	return int(troops.get(worker, 0)) if troops is Dictionary else 0

func _era() -> String:
	return EraModel.era_of(_session.era) if _session != null else "liberation"

func _name() -> String:
	return AllianceBuildingsModel.name_of(_building)

func _build_body() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		if child != _sooner:
			child.queue_free()
	_steppers.clear()
	match _kind:
		Kind.DONATE:
			_build_donation()
		Kind.WORKERS:
			_build_workers()

func _build_donation() -> void:
	var b := _building_view()
	var held: Dictionary = _session.resources if _session != null else {}
	var need := AllianceBuildingsModel.ints(b.get("donationNeed", {}))
	var donated := AllianceBuildingsModel.ints(b.get("donated", {}))
	var left := AllianceBuildingsModel.donation_left(b)
	var lang := Fmt.lang()
	for r: String in left:
		# Only what this build needs is offered: a resource it does not ask for has no row.
		if int(need.get(r, 0)) <= 0:
			continue
		var available := mini(int(left[r]), int(held.get(r, 0)))
		var line := VBoxContainer.new()
		line.add_child(UiKit.label(Loc.t("alliance.buildings.donateLine", {
			"resource": Loc.t("resource." + r), "given": Fmt.amount(lang, int(donated.get(r, 0))), "need": Fmt.amount(lang, int(need.get(r, 0))),
			"held": Fmt.amount(lang, int(held.get(r, 0)))}), UiKit.SMALL, HudTheme.TEXT))
		var stepper := _stepper()
		stepper.set_floor(0)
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
	var p := AllianceBuildingsModel.progress(b)
	var lang := Fmt.lang()
	_workers = _stepper()
	_workers.set_maximum(most)
	# As many as it asks for at least; whoever wants it sooner sends more.
	var asked := int(p["workers_need"]) - int(p["workers"]) - int(p["workers_on_way"])
	_workers.set_value(float(mini(most, asked) if asked > 0 else most))
	_workers.retranslate(Loc.t("alliance.buildings.sendCount"))
	var worker := AllianceBuildingsModel.worker_troop(_era())
	_body.add_child(UiKit.fact("troop_infantry", Loc.t("alliance.buildings.workersNeeded", {"count": Fmt.amount(lang, AllianceBuildingsModel.workers_wanted(b))})))
	var lock := AllianceBuildingsModel.send_lock(b)
	if lock != AllianceBuildingsModel.LOCK_NONE:
		_body.add_child(UiKit.label(Loc.t("alliance.buildings.sendLock." + lock), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	elif most <= 0:
		_body.add_child(UiKit.label(Loc.t("alliance.buildings.noTroops", {"troop": Loc.t("troop.%s.name" % worker)}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	elif _no_place():
		_body.add_child(UiKit.warning(Loc.t("reason.too_many_marches")))
	_body.add_child(_workers)
	_body.add_child(_sooner)
	_body.add_child(UiKit.label(Loc.t("raising.faster", {"count": Fmt.amount(lang, int(b.get("workersMax", p["workers_need"])))}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))

## Soldiers who leave are a march: every place for one may be taken.
func _no_place() -> bool:
	return _session != null and not _session.state.is_empty() and MarchModel.out_now(_session.state) >= MarchModel.places(int((_session.state.get("levels", {}) as Dictionary).get("hq", 1)))

## How long the work takes with those who are there, those on their way and the ones picked.
func _tell_time() -> void:
	var b := _building_view()
	if b.is_empty() or _workers == null or _session == null:
		return
	var p := AllianceBuildingsModel.progress(b)
	var all: int = int(p["workers"]) + int(p["workers_on_way"]) + _workers.value
	_sooner.visible = all > 0
	_sooner.text = Loc.t("raising.enough", {"count": Fmt.amount(Fmt.lang(), all), "time": Fmt.duration(AllianceBuildingsModel.time_with(b, all, _session.clock.now_ms(_session.ticks.call())))}) if all > 0 else ""

func _retranslate() -> void:
	match _kind:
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
		Kind.DONATE:
			_act.disabled = _busy or _offer().is_empty()
			_why.text = _donate_reason()
			_why.visible = _why.text != ""
		Kind.WORKERS:
			_why.visible = false
			var locked := AllianceBuildingsModel.send_lock(_building_view()) != AllianceBuildingsModel.LOCK_NONE
			_act.disabled = _busy or locked or _workers == null or _workers.value <= 0 or _no_place()
			_tell_time()

## Why a donation cannot be given yet: nothing held of what it needs, or nothing picked. "" when Give may be pressed or the donation is done.
func _donate_reason() -> String:
	if _building_view().is_empty() or AllianceBuildingsModel.donation_left(_building_view()).is_empty():
		return ""
	var any := false
	var held: Dictionary = _session.resources if _session != null else {}
	for r: String in AllianceBuildingsModel.donation_left(_building_view()):
		if mini(int(AllianceBuildingsModel.donation_left(_building_view())[r]), int(held.get(r, 0))) > 0:
			any = true
	if not any:
		return Loc.t("alliance.buildings.donateNoStock")
	return Loc.t("alliance.buildings.donatePick") if _offer().is_empty() else ""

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
	var word := _act.text
	_act.text = Loc.t("orders.sending")
	_note.visible = false
	var verdict: Dictionary
	match _kind:
		Kind.DONATE:
			verdict = await _session.donate_to_build(_building, _offer())
		_:
			verdict = await _session.send_workers(_building, _workers.value)
	_busy = false
	_act.text = word
	if verdict["ok"]:
		close()
		return
	_refresh_act()
	if verdict["reason"] != "":
		UiKit.set_warning(_note, Loc.t("reason." + String(verdict["reason"])))
		_note.visible = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_sooner) and _sooner.get_parent() == null:
		_sooner.free()
