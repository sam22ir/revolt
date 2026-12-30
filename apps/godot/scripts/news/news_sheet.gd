class_name NewsSheet
extends Control
## The messenger's news over the screen: what waits now, each piece with its way there, and what he brought earlier.

signal answered(news: Dictionary)

var _dim := ColorRect.new()
var _sheet := PanelContainer.new()
var _body := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _key := ""

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_dim.color = Color(0, 0, 0, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sheet.offset_left = 16
	_sheet.offset_right = -16
	_sheet.offset_bottom = -HudTheme.px(14)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.add_theme_stylebox_override("panel", HudTheme.sheet(19.0, 17.0))
	add_child(_sheet)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(_scroll)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_scroll.add_child(_body)

func open() -> void:
	_key = ""
	visible = true
	GameSound.play("open")

func close() -> void:
	if visible:
		visible = false
		GameSound.play("close")

func is_open() -> bool:
	return visible

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		close()

## Call while it is open: draws again when what is on the air changes, and once a minute for the times.
func update_log(log_: NewsLog, now: int) -> void:
	var ids := log_.live.map(func(n: Dictionary) -> String: return n["id"])
	var key := "%s|%s|%d|%d" % [TranslationServer.get_locale(), ids, log_.past.size(), now / 60000]
	if key == _key:
		return
	_key = key
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_body.add_child(_head())
	var live := log_.live.filter(func(n: Dictionary) -> bool: return not n.has("note"))
	var over := log_.over()
	if live.is_empty() and over.is_empty():
		var quiet := UiKit.label(Loc.t("news.quiet"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true)
		quiet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quiet.custom_minimum_size.y = HudTheme.px(90)
		quiet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_body.add_child(quiet)
	if not live.is_empty():
		_body.add_child(UiKit.label(Loc.t("news.now"), UiKit.SMALL + 1.0, HudTheme.RING, true))
		for n: Dictionary in live:
			_body.add_child(_row(n, "", true))
	if not over.is_empty():
		_body.add_child(UiKit.label(Loc.t("news.past"), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, true))
		for p: Dictionary in over:
			_body.add_child(_row(p["news"], Loc.t("news.ago", {"time": SignModel.short_time(maxf(60000.0, now - int(p["at"])))}), String(p["news"]["go"]) == "report"))
	_fit.call_deferred()

func _fit() -> void:
	_scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y, size.y * 0.66)
	_sheet.offset_top = _sheet.offset_bottom - _sheet.get_combined_minimum_size().y

func _head() -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	var face := Picture.new("people/rabah")
	face.custom_minimum_size = Vector2.ONE * HudTheme.px(62.0)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.focus = Vector2(0.5, 0.22)
	face.radius = 31.0
	face.rim = HudTheme.RING
	head.add_child(face)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(UiKit.label(Loc.t("news.title"), UiKit.TITLE + 2.0, HudTheme.TEXT, true))
	words.add_child(UiKit.label(Loc.t("news.from", {"name": Loc.t("people.rabah.name")}), UiKit.SMALL + 1.0, HudTheme.TEXT_SECOND, false, true))
	head.add_child(words)
	head.add_child(UiKit.close_button(close))
	return head

func _row(n: Dictionary, when: String, can_go: bool) -> Control:
	var card := UiKit.card()
	card.add_theme_stylebox_override("panel", HudTheme.card(10.0, 7.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	if when == "":
		# A strip at the reading start says what kind of news it is.
		var strip := ColorRect.new()
		strip.color = NewsModel.TONES[n["tone"]]
		strip.custom_minimum_size.x = HudTheme.px(4)
		row.add_child(strip)
	var icon: Control = HudIcon.new(n["icon"], 38.0)
	if String(n["face"]) != "":
		icon.free()
		var face := Picture.new("people/" + String(n["face"]))
		face.custom_minimum_size = Vector2.ONE * HudTheme.px(38.0)
		face.focus = Vector2(0.5, 0.22)
		face.radius = 19.0
		icon = face
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(UiKit.label(n["line"], UiKit.BODY, HudTheme.TEXT if when == "" else HudTheme.TEXT_SECOND, when == "", true))
	var under := when if when != "" else String(n["detail"])
	if under != "":
		words.add_child(UiKit.label(under, UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	row.add_child(words)
	if can_go and String(n["go"]) != "":
		var go := Button.new()
		go.text = Loc.t("goto.look") if String(n["go"]) == "report" else Loc.t("goto.go")
		go.focus_mode = Control.FOCUS_NONE
		go.custom_minimum_size = Vector2(76.0, UiKit.TAP) * HudTheme.SCALE
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		HudTheme.dress(go, "green" if when == "" else "wood")
		go.pressed.connect(func() -> void:
			close()
			answered.emit(n))
		row.add_child(go)
	UiKit.card_body(card).add_child(row)
	return card
