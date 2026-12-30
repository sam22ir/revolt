class_name FriendSheet
extends Control
## The sheet for sending a friend something: a parcel of supplies, or fighters to guard their camp. It bounds each control by what is at
## home and what the day still allows; the server decides, and a refusal's reason shows on the sheet.

var _session: Session
var _friend := ""
var _guard := false
var _busy := false
var _steppers := {}
var _title := UiKit.label("", UiKit.BODY + 2.0, HudTheme.RING, true, true)
## The friend's name, player text: on its own line, never in a template.
var _name := UiKit.label("", UiKit.TITLE, HudTheme.BUTTON_TEXT, true)
var _hint := UiKit.label("", UiKit.SMALL + 0.5, HudTheme.TEXT_SECOND, false, true)
var _left := UiKit.label("", UiKit.SMALL + 0.5, HudTheme.TEXT, false, true)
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
	card.custom_minimum_size.x = HudTheme.px(326)
	card.add_theme_stylebox_override("panel", HudTheme.sheet(18.0, 18.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	for part: Control in [_title, _name, _hint, _body, _left, _note]:
		box.add_child(part)
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_close.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_close, "wood")
	_close.pressed.connect(close)
	_act.pressed.connect(_on_act)
	for b: Button in [_close, _act]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		answers.add_child(b)
	box.add_child(answers)
	card.add_child(box)
	centre.add_child(card)

func setup(session: Session) -> void:
	_session = session

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		close()

func close() -> void:
	visible = false

func open(friend: String, guard: bool) -> void:
	_friend = friend
	_guard = guard
	_busy = false
	_note.visible = false
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_steppers.clear()
	if guard:
		var home := int((_session.state.get("troops", {}) as Dictionary).get("infantry", 0))
		_line("infantry", Loc.t("troop.infantry.name"), home, mini(home, maxi(1, home / 2)))
	else:
		for r: String in Balance.data()["allianceAid"]["sendable"]:
			_line(r, Loc.t("resource." + r), mini(int(_session.resources.get(r, 0)), _allowed()), 0)
	_title.text = Loc.t("together.guardTitle" if guard else "together.sendTitle")
	_name.text = friend
	_hint.text = Loc.t("together.guardHint", {"hours": Fmt.amount(Fmt.lang(), roundi(float(Balance.data()["allianceAid"]["guardStayMs"]) / 3_600_000.0))}) if guard else Loc.t("together.sendHint")
	_close.text = Loc.t("alliance.buildings.close")
	_act.text = Loc.t("alliance.buildings.send")
	_refresh()
	visible = true

func _allowed() -> int:
	return AllianceHomeModel.send_left(_session.alliance if _session.alliance is Dictionary else {}, int(_session.levels.get("hq", 1)))

func _line(id: String, text: String, most: int, start: int) -> void:
	var line := VBoxContainer.new()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	head.add_child(UiKit.troop_medallion("infantry", 24.0) if _guard else HudIcon.new(id, 22.0))
	head.add_child(UiKit.label("%s · %s" % [text, Fmt.amount(Fmt.lang(), most)], UiKit.SMALL + 0.5, HudTheme.TEXT, true))
	line.add_child(head)
	var stepper := Stepper.new()
	stepper.set_floor(0)
	stepper.set_maximum(maxi(0, most))
	stepper.set_value(float(start))
	stepper.retranslate(text)
	stepper.changed.connect(func(_v: int) -> void: _refresh())
	line.add_child(stepper)
	_steppers[id] = stepper
	_body.add_child(line)

func _total() -> int:
	return _steppers.values().reduce(func(n: int, s: Stepper) -> int: return n + s.value, 0)

func _refresh() -> void:
	var over := not _guard and _total() > _allowed()
	_left.visible = not _guard
	if not _guard:
		_left.text = Loc.t("together.sendLeft", {"count": Fmt.amount(Fmt.lang(), maxi(0, _allowed() - _total()))})
		_left.add_theme_color_override("font_color", HudTheme.LACKING if over else HudTheme.TEXT)
	_act.disabled = _busy or _total() <= 0 or over

func _on_act() -> void:
	if _busy or _session == null:
		return
	_busy = true
	_refresh()
	_note.visible = false
	var verdict: Dictionary
	if _guard:
		verdict = await _session.send_guard(_friend, (_steppers["infantry"] as Stepper).value)
	else:
		var offer := {}
		for r: String in _steppers:
			if (_steppers[r] as Stepper).value > 0:
				offer[r] = (_steppers[r] as Stepper).value
		verdict = await _session.send_supplies(_friend, offer)
	_busy = false
	if verdict["ok"]:
		close()
		return
	_refresh()
	if verdict["reason"] != "":
		UiKit.set_warning(_note, Loc.t("reason." + String(verdict["reason"])))
		_note.visible = true
