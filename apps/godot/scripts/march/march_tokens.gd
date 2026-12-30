class_name MarchTokens
extends Control
## The player's own marches over the map: a short column of round tokens (MarchToken) at the reading start, so the map stays free. A tap on
## one opens a small card beside it: what it goes for, who leads, where it is now, "Look" to find it on the map, and Recall for a harvest at
## its site. The card closes on a second tap, or by itself after a while. Laid out by hand from the reading start, so it mirrors in Arabic.

## Recall was tapped on a harvest at its site.
signal recall_requested(march_id: String)
## Look was tapped: the map goes to where the march is.
signal look_requested(march_id: String)

## Mockup px.
const SIDE := 5.0
const GAP := 5.0
const CARD := 236.0
const CARD_OPEN_MS := 9000

var _tokens := {}
var _open := ""
var _opened_ms := 0
var _card := PanelContainer.new()
var _card_key := ""
var _status: Label
var _recall: Button
## Why the last Recall was refused (a reason code), shown on the card until the next press.
var _notice := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	_card.visible = false
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", HudTheme.card(11.0, 8.0))
	add_child(_card)
	resized.connect(_layout)

func _notification(what: int) -> void:
	if what == NOTIFICATION_LAYOUT_DIRECTION_CHANGED:
		_layout.call_deferred()

## Call every frame while the map shows: `marches` is the base's own list, `now` the synced clock in ms. `covered` hides them while a sheet
## stands over the map.
func update_view(marches: Array, now: float, covered := false) -> void:
	var rows := MarchesModel.rows(marches, now)
	visible = not rows.is_empty() and not covered
	if not visible:
		_close()
	var seen := {}
	for r: Dictionary in rows:
		var id := String(r["id"])
		seen[id] = true
		if not _tokens.has(id):
			var one := MarchToken.new()
			one.pressed.connect(_toggle)
			_tokens[id] = one
			add_child(one)
			_card.move_to_front()
	var changed := false
	for id: String in _tokens.keys():
		if not seen.has(id):
			(_tokens[id] as MarchToken).queue_free()
			_tokens.erase(id)
			changed = true
			if _open == id:
				_close()
	for m: Dictionary in marches:
		var id := String(m["id"])
		if seen.has(id):
			var r: Dictionary = rows.filter(func(x: Dictionary) -> bool: return x["id"] == id)[0]
			(_tokens[id] as MarchToken).show_march(r, MarchesModel.share(m, now))
			if id == _open:
				_fill(r)
	# An open card is as high as its lines, which they know only once they have wrapped.
	if changed or _laid != _tokens.size() or _open != "":
		_layout()
	if _open != "" and Time.get_ticks_msec() - _opened_ms > CARD_OPEN_MS:
		_close()

var _laid := -1

func _at(x: float, width: float) -> float:
	return size.x - x - width if is_layout_rtl() else x

func _layout() -> void:
	_laid = _tokens.size()
	var y := 0.0
	for id: String in _tokens:
		var one: MarchToken = _tokens[id]
		one.position = Vector2(_at(HudTheme.px(SIDE), one.size.x), y)
		y += one.size.y + HudTheme.px(GAP)
	if _open != "" and _tokens.has(_open):
		_card.size = Vector2(HudTheme.px(CARD), 0.0)
		_card.position = Vector2(_at(HudTheme.px(SIDE + MarchToken.WIDTH + 3.0), _card.size.x), (_tokens[_open] as MarchToken).position.y)

func refresh() -> void:
	_card_key = ""
	for id: String in _tokens:
		(_tokens[id] as MarchToken)._key = ""

## Shows why a Recall was refused ("" to clear it).
func show_notice(reason: String) -> void:
	_notice = reason
	_card_key = ""
	_opened_ms = Time.get_ticks_msec()

func open_card() -> String:
	return _open

func _toggle(id: String) -> void:
	if _open == id:
		_close()
		return
	_close()
	_open = id
	_opened_ms = Time.get_ticks_msec()
	(_tokens[id] as MarchToken).chosen = true

func _close() -> void:
	if _open != "" and _tokens.has(_open):
		(_tokens[_open] as MarchToken).chosen = false
	_open = ""
	_card_key = ""
	_notice = ""
	_card.visible = false

func _fill(r: Dictionary) -> void:
	var key := "%s|%s|%s|%s|%s" % [r["id"], TranslationServer.get_locale(), r["heroes"], _notice, r["recallable"]]
	if key != _card_key:
		_card_key = key
		_build(r)
	_status.text = status_of(r)

func _build(r: Dictionary) -> void:
	for child in _card.get_children():
		_card.remove_child(child)
		child.queue_free()
	var id := String(r["id"])
	var lang := Fmt.lang()
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", roundi(HudTheme.px(2)))
	words.add_child(UiKit.label(title_of(r), UiKit.BODY + 1.0, HudTheme.TEXT, true, true))
	if r["harvest"]:
		words.add_child(UiKit.label(Loc.t("march.harvesting", {"resource": Loc.t("resource." + String(r["resource"]))}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	elif not (r["heroes"] as Array).is_empty():
		var names: Array = (r["heroes"] as Array).map(func(hero: String) -> String: return Loc.t("hero.%s.name" % hero))
		words.add_child(UiKit.label(Loc.t("march.ledBy", {"names": ("، " if lang == "ar" else ", ").join(PackedStringArray(names))}), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	_status = UiKit.label("", UiKit.SMALL + 0.5, HudTheme.RING, true, true)
	words.add_child(_status)
	if _notice != "":
		words.add_child(UiKit.warning(Loc.t("reason." + _notice)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	row.add_child(_button(Loc.t("goto.look"), "wood", func() -> void:
		look_requested.emit(id)
		_close()))
	if r["harvest"]:
		_recall = _button(Loc.t("harvest.recall"), "blue", func() -> void: recall_requested.emit(id))
		_recall.visible = r["recallable"]
		row.add_child(_recall)
	words.add_child(row)
	_card.add_child(words)
	_card.visible = true
	_layout()

func _button(text: String, kind: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudTheme.dress(b, kind)
	b.pressed.connect(act)
	return b

## A site's kind for a harvest (no level, it is not in the march), else the target and level.
static func title_of(r: Dictionary) -> String:
	if r["harvest"]:
		return Loc.t("site.%s.name" % r["kind"])
	if r.has("work"):
		return Loc.t("together.workersFor", {"building": AllianceBuildingsModel.name_of(String(r["work"]))})
	if r.has("friend"):
		return "%s %s" % [Loc.t("together.guardAt"), r["friend"]]
	if r.has("capital"):
		return Loc.t("season.stop2")
	var name := Loc.t("npc.%s.name" % r["kind"]) if r["kind"] != "" else Loc.t("march.listTitle")
	return LadderModel.titled(name, String(r["kind"]), int(r["level"]))

## After the battle the result is the news; before it, the leg of the journey.
static func status_of(r: Dictionary) -> String:
	var phase := "together.atWork" if r.has("work") and r["stage"] == "at_site" else "together.onGuard" if r.has("friend") and r["stage"] == "at_site" else "march.phase." + String(r["stage"])
	var text := Loc.t(phase) if r["result"] == "" else "%s · %s" % [Loc.t("march.result." + String(r["result"])), Loc.t("march.phase.returning")]
	if r.has("work") and r["time_key"] == "":
		text = Loc.t("together.waitMore")
	if r["time_key"] != "":
		text += " · " + Loc.t(String(r["time_key"]), {"time": Fmt.duration(float(r["ms"]))})
	return text
