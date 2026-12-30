class_name BuildingDock
extends PanelContainer
## The board that slides up over the tab bar when a building is tapped: its picture, name and level, what it does now, the work under way with
## its bar and "Speed up", what the next level costs, and its buttons, big enough for a thumb: Upgrade (at once when everything is there, else
## the card says what is missing), its own work (Train, Heal, Lessons, Heroes) and what it is for. It decides nothing itself.

## One of: "upgrade_now", "upgrade" (open the card), "info", "train", "heal", "study", "heroes".
signal action(kind: String)
## Speed up was tapped on a job ("upgrade", "upgrade2", "training", "healing" or "study").
signal faster(job: String)
signal closed

const OWN := {"barracks": "train", "infirmary": "heal", "academy": "study", "hero_hall": "heroes"}
const ICONS := {"upgrade": "upgrade", "info": "info", "train": "train", "heal": "wounded", "study": "book", "heroes": "heroes"}
const BUTTON_HIGH := 54.0
const SLIDE_S := 0.2

var shown_id := ""
var _body := VBoxContainer.new()
var _buttons := {}
var _bars := {}
var _key := ""
var _pending := false
var _slide: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_theme_stylebox_override("panel", HudTheme.sheet(17.0, 14.0))
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	add_child(_body)

## What building `id` offers, in reading order.
static func actions_for(id: String) -> Array:
	return ["upgrade"] + ([OWN[id]] if OWN.has(id) else []) + ["info"]

static func label_for(kind: String) -> String:
	match kind:
		"upgrade":
			return Loc.t("panel.upgrade")
		"info":
			return Loc.t("panel.info")
		"train":
			return Loc.t("train.start")
		"heal":
			return Loc.t("heal.button")
		"study":
			return Loc.t("study.title")
		_:
			return Loc.t("nav.heroes")

func show_for(id: String) -> void:
	var fresh := not visible
	shown_id = id
	_key = ""
	_pending = false
	visible = true
	if fresh and is_inside_tree():
		if _slide != null:
			_slide.kill()
		modulate.a = 0.0
		_slide = create_tween()
		_slide.tween_property(self, "modulate:a", 1.0, SLIDE_S)

func hide_dock() -> void:
	shown_id = ""
	visible = false
	_key = ""

## The upgrade's request is out: its button waits for the answer.
func set_pending(pending: bool) -> void:
	_pending = pending
	_key = ""

## Call every frame while it shows: the building's BuildingPanelModel, its other work (CampJobs entries) and the background for its name.
func update_model(m: Dictionary, jobs: Array, background: String) -> void:
	if not visible:
		return
	var work := jobs_of(m, jobs)
	var key := "%s|%s|%s|%s|%s" % [m["key"], TranslationServer.get_locale(), background, _pending, work.map(func(j: Dictionary) -> String: return j["kind"])]
	if key != _key:
		_key = key
		_rebuild(m, work, background)
	for j: Dictionary in work:
		var bar: Dictionary = _bars[j["kind"]]
		(bar["bar"] as SegmentBar).parts = [[j["share"], j["colour"]]]
		(bar["bar"] as SegmentBar).queue_redraw()
		(bar["time"] as Label).text = Fmt.duration(maxf(0.0, float(j["left"])))

## Everything under way in the building: its upgrade first.
static func jobs_of(m: Dictionary, jobs: Array) -> Array:
	var out: Array = []
	if m["job"] != null:
		out.append({"kind": String(m["job"].get("kind", "upgrade")), "icon": "hammer", "colour": Color("e2a63c"), "share": float(m["job"]["fraction"]), "left": float(m["job"]["remainingMs"])})
	return out + jobs.filter(func(j: Dictionary) -> bool: return j["building"] == m["id"])

func _rebuild(m: Dictionary, work: Array, background: String) -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_buttons = {}
	_bars = {}
	var lang := Fmt.lang()
	_body.add_child(_head(m, lang, background))
	for j: Dictionary in work:
		_body.add_child(_job_row(j))
	var next: Variant = m["next"]
	if next != null:
		var chips: Array = []
		for c: Dictionary in next["cost"]:
			chips.append(UiKit.cost_chip(c["id"], Fmt.amount(lang, c["amount"]), c["lacking"]))
		chips.append(UiKit.time_chip(Fmt.duration(float(next["durationMs"]))))
		_body.add_child(UiKit.chips(chips))
		var why := String(next["reason"])
		# What is missing is red in the costs already; anything else is said.
		if not next["ok"] and why != "" and why != "insufficient":
			var text := Loc.t("reason." + why, {"level": Fmt.amount(lang, next["toLevel"])})
			if text != "reason." + why:
				_body.add_child(UiKit.warning(text))
	elif m["mode"] == "max":
		_body.add_child(UiKit.label(Loc.t("panel.maxLevel"), UiKit.SMALL + 1.0, HudTheme.GOLD, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(7)))
	for kind: String in actions_for(m["id"]):
		if kind == "upgrade" and next == null:
			continue
		row.add_child(_button(kind, m))
	_body.add_child(row)
	_shrink.call_deferred()

## As high as what is on it, standing on its foot: a board that had more on it does not stay tall.
func _shrink() -> void:
	offset_top = offset_bottom

func _head(m: Dictionary, lang: String, background: String) -> Control:
	var level := int(m["level"])
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	head.add_child(UiKit.portrait(m["id"], 54.0, level))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	var title := UiKit.label(Loc.t("building.%s.name" % m["id"], {}, background), UiKit.BIG, HudTheme.TEXT, true)
	title.name = "Title"
	words.add_child(title)
	words.add_child(UiKit.label(Loc.t("panel.level", {"level": Fmt.amount(lang, level)}) if level > 0 else Loc.t("panel.notBuilt"), UiKit.SMALL + 1.0, HudTheme.RING, true))
	var does := gives(m, lang)
	if does != "":
		words.add_child(UiKit.label(does, UiKit.SMALL + 0.5, HudTheme.TEXT_SECOND, false, true))
	head.add_child(words)
	var cross := UiKit.close_button(func() -> void: closed.emit())
	cross.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(cross)
	return head

## What the building gives at its level, on one line; "" for one that stands empty.
static func gives(m: Dictionary, lang: String) -> String:
	if int(m["level"]) < 1:
		return ""
	if m["production"] != null:
		return "%s: %s" % [Loc.t("resource." + String(m["production"]["resource"])), Loc.t("panel.perHour", {"amount": "+" + Fmt.amount(lang, m["production"]["perHour"])})]
	if m["storage"] != null:
		return "%s: %s" % [Loc.t("panel.storage"), Fmt.amount(lang, m["storage"])]
	var e: Variant = m.get("effect")
	if e == null:
		return ""
	return "%s: %s" % [Loc.t(e["key"]), Fmt.duration(float(e["now"])) if e["kind"] == "time" else Fmt.amount(lang, e["now"])]

func _job_row(j: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(7)))
	var icon := HudIcon.new(j["icon"], 28.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var bar := SegmentBar.new(1.0, [])
	bar.custom_minimum_size.y = HudTheme.px(24.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var time := UiKit.label("", UiKit.SMALL + 2.0, HudTheme.BUTTON_TEXT, true)
	time.set_anchors_preset(Control.PRESET_FULL_RECT)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	time.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
	time.add_theme_constant_override("outline_size", roundi(HudTheme.px(2.6)))
	bar.add_child(time)
	row.add_child(bar)
	var quick := SpeedButton.new()
	quick.size_flags_horizontal = Control.SIZE_SHRINK_END
	quick.pressed.connect(func() -> void: faster.emit(String(j["kind"])))
	row.add_child(quick)
	_bars[j["kind"]] = {"bar": bar, "time": time}
	return row

func _button(kind: String, m: Dictionary) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = HudTheme.px(BUTTON_HIGH)
	b.icon = HudIcon.load_texture(ICONS[kind])
	b.add_theme_constant_override("icon_max_width", roundi(HudTheme.px(32)))
	b.add_theme_constant_override("h_separation", roundi(HudTheme.px(6)))
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 1.5))
	var send := kind
	var look := "wood"
	if kind == "upgrade":
		var ready: bool = m["next"]["ok"]
		look = "green" if ready else "wood"
		send = "upgrade_now" if ready else "upgrade"
		b.disabled = _pending
	elif kind != "info":
		look = "blue"
	HudTheme.dress(b, look)
	if kind == "info":
		# What it is for is the least needed: its sign alone.
		b.tooltip_text = label_for(kind)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.x = HudTheme.px(BUTTON_HIGH + 4.0)
	else:
		b.text = label_for(kind) if kind != "upgrade" or int(m["level"]) > 0 else Loc.t("panel.build")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		# Its own work has the longer words.
		b.size_flags_stretch_ratio = 1.0 if kind == "upgrade" else 1.35
	b.pressed.connect(func() -> void: action.emit(send))
	_buttons[kind] = b
	return b

## The buttons shown (for tests).
func kinds() -> Array:
	return _buttons.keys()

func button(kind: String) -> Button:
	return _buttons.get(kind)
