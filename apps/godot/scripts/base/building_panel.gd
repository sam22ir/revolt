class_name BuildingPanel
extends PanelContainer
## The building sheet of the base screen (ui/building-panel.ts), drawn from a BuildingPanelModel: title and level, what it
## produces, then the running upgrade (bar and countdown), the next level (cost with the lacking resources in red, time,
## production, the upgrade button and why it is blocked) or the maximum-level note. The structure is rebuilt only when the
## model's key, the language, the background, the pending request or the notice change; the countdown and the bar are updated
## in place every frame. The server decides: the button only sends the intent (`upgrade_pressed`).

signal upgrade_pressed(id: String)
signal train_pressed(troop: String, count: int)
signal closed
## "Get it on the map", under an upgrade the stores cannot pay for yet.
signal map_requested
signal goto_requested(building: String)
signal village_requested


const INK := HudTheme.TEXT
const LACKING := HudTheme.LACKING
const MUTED := HudTheme.TEXT_SECOND
## The close button is a round bronze face, a comfortable target (UiKit.TAP).
const CLOSE_SIZE := UiKit.TAP

var _model: Dictionary = {}
## Which part of the building the card shows: "upgrade", "info", "train" (the barracks' training form) or "heal" (the infirmary's).
var mode := "upgrade"
var _key := ""
var _pending := false
var _notice := ""
var _notice_key := ""
var _background := ""
var _body := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _max_height := 0.0
## The training form of the barracks sheet. One instance for the panel's life (see TrainingView); it is in the body only on the barracks.
var training := TrainingView.new()
## The infirmary's form, kept across rebuilds like the training form; in the body only on the infirmary's "heal" card.
var healing := HealView.new()
## The academy's lessons, kept across rebuilds like the other forms; in the body only on the academy's "study" card.
var studies := StudyView.new()
## "Speed up" was pressed under something that runs: the job (ItemModel.FIELDS).
signal speed_requested(job: String)
var _countdown: Label
var _bar: ProgressBar
## "You will have enough in …", counted down in place.
var _enough: Label

func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", HudTheme.sheet())
	_body.add_theme_constant_override("separation", 14)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.add_child(_body)
	training.speed_requested.connect(func() -> void: speed_requested.emit("training"))
	healing.speed_requested.connect(func() -> void: speed_requested.emit("healing"))
	studies.village_requested.connect(func() -> void: village_requested.emit())
	studies.speed_requested.connect(func() -> void: speed_requested.emit("study"))
	training.train_pressed.connect(func(troop: String, count: int) -> void: train_pressed.emit(troop, count))
	visible = false

## The most the sheet may take (the space between the HUD and the nav bar); a longer sheet scrolls.
## The forms are kept across rebuilds and are children of the body only while shown; one that is not in a tree
## when the panel itself is deleted is freed with it (not on leaving the tree: the base screen still holds them then).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n: Node in [training, healing, studies]:
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()

func set_max_height(px: float) -> void:
	_max_height = px
	_fit()

func _fit() -> void:
	var want := _body.get_combined_minimum_size().y
	# The cap is on the whole sheet, so the frame's margins come off what the scroll area may take.
	var room := _max_height - get_theme_stylebox("panel").get_minimum_size().y
	_scroll.custom_minimum_size.y = minf(want, room) if _max_height > 0.0 else want
	# Anchored to the bottom, it grows upward; a Control never shrinks by itself, so a shorter sheet would keep the last one's height.
	if anchor_top == 1.0:
		offset_top = offset_bottom - get_combined_minimum_size().y
	# Centred (the building card): as tall as its content, about the middle of its parent.
	elif anchor_top == 0.5:
		var h := get_combined_minimum_size().y
		offset_top = -h * 0.5
		offset_bottom = h * 0.5

## Feeds the training form (only on the barracks sheet). `ctx` is TrainingView.update_context's.
func update_training(ctx: Dictionary) -> void:
	if visible and training.get_parent() == _body:
		training.update_context(ctx)
		_fit()

## Feeds the infirmary's form (only on its "heal" card). `ctx` is HealView.update_context's.
func update_healing(ctx: Dictionary) -> void:
	if visible and healing.get_parent() == _body:
		healing.update_context(ctx)
		_fit()

## Feeds the academy's lessons (only on its "study" card). `ctx` is StudyView.update_context's.
func update_study(ctx: Dictionary) -> void:
	if visible and studies.get_parent() == _body:
		studies.update_context(ctx)
		_fit()

func is_open() -> bool:
	return visible

func shown_id() -> String:
	return String(_model.get("id", "")) if visible else ""

func open_for(id: String, show := "upgrade") -> void:
	_model = {"id": id}
	mode = show
	_key = ""
	_notice = ""
	visible = true

func close() -> void:
	visible = false
	_key = ""
	_notice = ""

## The request is in flight: the button is off until the answer is applied.
func set_pending(pending: bool) -> void:
	_pending = pending

func is_pending() -> bool:
	return _pending

## Why the server turned the upgrade down (a `reason.*` code); shown under the button until the model changes.
func set_notice(code: String) -> void:
	if code != "":
		GameSound.play("no")
	_notice = code
	_notice_key = String(_model.get("key", ""))
	_key = ""

## Takes the model of the shown building; call every frame while the panel is open.
func update_model(model: Dictionary, background: String) -> void:
	if not visible:
		return
	_model = model
	_background = background
	if _notice != "" and _notice_key != String(model["key"]):
		_notice = ""
	var key := "%s|%s|%s|%s|%s|%s" % [model["key"], mode, TranslationServer.get_locale(), background, _pending, _notice]
	if key != _key:
		_key = key
		_rebuild()
	# Every frame: the body's height is known one frame after a rebuild, and other buildings never feed the training form.
	_fit()
	if model["mode"] == "upgrading" and _countdown != null:
		_countdown.text = Fmt.duration(float(model["job"]["remainingMs"]))
		_bar.value = float(model["job"]["fraction"]) * 100.0
	if _enough != null and model["next"] != null:
		_enough.text = Loc.t("panel.enoughIn", {"time": Fmt.duration(float(model["next"]["enough_ms"]))})

func _rebuild() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		if child != training and child != healing and child != studies:
			child.queue_free()
	_countdown = null
	_bar = null
	_enough = null
	var m := _model
	var lang := Fmt.lang()
	var id: String = m["id"]
	_body.add_child(_header(id, lang, int(m["level"])))
	if mode == "info":
		_build_info(m, lang, id)
		return
	if mode == "train":
		if id == "barracks":
			_body.add_child(training)
		return
	if mode == "heal":
		if id == "infirmary":
			_body.add_child(healing)
		return
	if mode == "study":
		if id == "academy":
			_body.add_child(studies)
		return

	match m["mode"]:
		"upgrading":
			var c := UiKit.card(Loc.t("panel.upgrading", {"level": Fmt.amount(lang, m["job"]["toLevel"])}))
			var body := UiKit.card_body(c)
			_bar = UiKit.progress_bar()
			body.add_child(_bar)
			_countdown = UiKit.label("", UiKit.BIG, INK, true)
			_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			body.add_child(_countdown)
			var faster := SpeedButton.new()
			faster.pressed.connect(func() -> void: speed_requested.emit(String(_model["job"].get("kind", "upgrade"))))
			body.add_child(faster)
			_body.add_child(c)
			_add_stats_card(m, lang)
		"max":
			_add_stats_card(m, lang)
			var c := UiKit.card()
			UiKit.card_body(c).add_child(UiKit.label(Loc.t("panel.maxLevel"), UiKit.BODY, MUTED, false, true))
			_body.add_child(c)
		_:
			_build_next(m, lang, id)

## What the building is and does now; the hero hall adds its note (the ring's Heroes button opens the roster).
func _build_info(m: Dictionary, lang: String, id: String) -> void:
	var c := UiKit.card()
	var body := UiKit.card_body(c)
	body.add_child(UiKit.label(Loc.t("building.%s.desc" % id, {}, _background), UiKit.BODY, INK, false, true))
	if id == "hero_hall":
		body.add_child(UiKit.label(Loc.t("heroes.hallNote"), UiKit.BODY, MUTED, false, true))
	_body.add_child(c)
	_add_stats_card(m, lang)

## Portrait, name and level, and the close button.
func _header(id: String, lang: String, level: int) -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	head.add_child(UiKit.portrait(id, 60.0, level))
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 0)
	var title := UiKit.label(Loc.t("building.%s.name" % id, {}, _background), UiKit.TITLE, INK, true)
	title.name = "Title"
	names.add_child(title)
	names.add_child(UiKit.label(Loc.t("panel.level", {"level": Fmt.amount(lang, level)}) if level > 0 else Loc.t("panel.notBuilt"), UiKit.SMALL, HudTheme.RING))
	head.add_child(names)
	head.add_child(UiKit.close_button(func() -> void:
		close()
		closed.emit()))
	return head

## A card with what the building does now (while upgrading or at the maximum level), if it produces or stores anything.
func _add_stats_card(m: Dictionary, lang: String) -> void:
	if m["production"] == null and m["storage"] == null and m.get("effect") == null:
		return
	var c := UiKit.card()
	_add_stats(UiKit.card_body(c), m, lang, null)
	_body.add_child(c)

## A figure now and after: what does not change is not shown as if it did, and what is not built yet has no "now".
static func _add_stat(body: VBoxContainer, icon: HudIcon, text: String, now: String, later: String, built: bool) -> void:
	if later == "" or built:
		body.add_child(UiKit.stat_row(icon, text, now, later if later != now else ""))
	elif later != now:
		body.add_child(UiKit.stat_row(icon, text, later, ""))
	else:
		icon.free()

## Production and storage rows; with `next`, each shows now → next.
func _add_stats(body: VBoxContainer, m: Dictionary, lang: String, next: Variant) -> void:
	var built := int(m["level"]) > 0
	if m["production"] != null:
		var res: String = m["production"]["resource"]
		var now := Loc.t("panel.perHour", {"amount": "+" + Fmt.amount(lang, m["production"]["perHour"])})
		var later := "" if next == null or next["production"] == null else Loc.t("panel.perHour", {"amount": "+" + Fmt.amount(lang, next["production"])})
		_add_stat(body, HudIcon.new(res, 24.0), Loc.t("panel.production"), now, later, built)
	if m["storage"] != null:
		var later := "" if next == null or next["storage"] == null else Fmt.amount(lang, next["storage"])
		_add_stat(body, HudIcon.new("storage", 26.0), Loc.t("panel.storage"), Fmt.amount(lang, m["storage"]), later, built)

	var gives: Variant = m.get("effect")
	if gives != null:
		var shown := func(v: Variant) -> String: return Fmt.duration(float(v)) if gives["kind"] == "time" else Fmt.amount(lang, v)
		var later: String = "" if next == null else shown.call(gives["next"])
		_add_stat(body, HudIcon.new(gives["icon"], 26.0), Loc.t(gives["key"]), shown.call(gives["now"]), later, built)

## What to do about what is missing: how long it takes to come in by itself, or that it never will, and the way to the map where it is won.
func _build_missing(body: VBoxContainer, n: Dictionary) -> void:
	var line := UiKit.label("", UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if int(n["enough_ms"]) == BuildingPanelModel.NEVER:
		line.text = Loc.t("panel.tooSmall", {"building": Loc.t("building.hq.name", {}, _background)})
	else:
		_enough = line
		line.text = Loc.t("panel.enoughIn", {"time": Fmt.duration(float(n["enough_ms"]))})
	body.add_child(line)
	var out := Button.new()
	out.text = Loc.t("panel.getMore")
	out.focus_mode = Control.FOCUS_NONE
	out.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	out.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	HudTheme.dress(out, "wood")
	out.pressed.connect(func() -> void: map_requested.emit())
	body.add_child(out)

func _build_next(m: Dictionary, lang: String, id: String) -> void:
	var n: Dictionary = m["next"]
	# How long it takes belongs to the title: the chips under it are what is paid.
	var first := int(n["toLevel"]) == 1
	var c := UiKit.section("hammer" if first else "upgrade", Loc.t("panel.buildIt") if first else Loc.t("panel.nextLevel", {"level": Fmt.amount(lang, n["toLevel"])}))
	UiKit.section_end(c, UiKit.time_chip(Fmt.duration(float(n["durationMs"]))))
	var body := UiKit.card_body(c)
	_add_stats(body, m, lang, n)
	if n["team"]:
		body.add_child(UiKit.fact("builders", Loc.t("panel.secondBuilder"), HudTheme.GOLD))
	if int(n["march"]) > 0:
		body.add_child(UiKit.fact("marches", Loc.t("orders.nextPlace", {"count": Fmt.amount(lang, int(n["march"]))}), HudTheme.GOLD))
	var items: Array = []
	for cost: Dictionary in n["cost"]:
		items.append(UiKit.cost_chip(cost["id"], Fmt.amount(lang, cost["amount"]), cost["lacking"]))
	body.add_child(UiKit.chips(items))
	# The check's own reason, or the one the server just gave (it can know better: a stale view, a queue started elsewhere).
	var reason := _notice if _notice != "" else (String(n["reason"]) if not n["ok"] else "")
	if reason != "":
		var key := "reason." + reason
		var text := Loc.t(key, {"level": Fmt.amount(lang, n["toLevel"])})
		body.add_child(UiKit.warning(text if text != key else Loc.t("reason.unreachable")))
	var held := AdviceModel.held_by(reason)
	if held != "" and held != id:
		# The way out instead of a grey button.
		var out := UiKit.primary_button(Loc.t("goto.building", {"building": Loc.t("building.%s.name" % held, {}, _background)}))
		out.name = "GoTo"
		out.pressed.connect(func() -> void: goto_requested.emit(held))
		body.add_child(out)
		_body.add_child(c)
		return
	var button := UiKit.primary_button(Loc.t("panel.build" if first else "panel.upgrade"))
	button.disabled = not n["ok"] or _pending
	button.pressed.connect(func() -> void: upgrade_pressed.emit(id))
	body.add_child(button)
	if reason == "insufficient":
		_build_missing(body, n)
	_body.add_child(c)
