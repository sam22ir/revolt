class_name TalkCard
extends Control
## Someone from the camp talks to the player: their portrait, their name and their words, a page at a time, over the camp they stand in. The words
## come in as they are spoken; a tap shows them all, the next tap turns the page. Used for the story (GDD section 4.8) and for anything a person
## has to say that a bubble is too small for.

signal finished
signal page_turned(index: int)
## One of the page's `choices` was taken. The card waits, its buttons off, until the caller opens the next page or closes it.
signal chosen(id: String)

const LETTERS_PER_S := 48.0
const PORTRAIT := 104.0

## [{who, text, voice (the line's name, or ""), button (the text of the button, or "" for Next), title (over the words' count),
## picture (a Picture's name, shown large over the card), choices ([{id, text, cost, blocked}] in place of the button),
## gains ([{id, amount}]) and fighters (what the player received)}]
var _pages: Array = []
var _index := -1
var _dim := ColorRect.new()
var _panel := PanelContainer.new()
var _face := Picture.new()
var _picture := Picture.new()
var _more := VBoxContainer.new()
var _name := UiKit.label("", UiKit.TITLE, HudTheme.RING, true)
var _count := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND)
var _text := UiKit.label("", UiKit.BODY + 1.0, HudTheme.TEXT, false, true)
var _next := UiKit.primary_button("")
var _shown := 0.0

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_dim.color = Color(0.05, 0.03, 0.02, 0.5)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_panel.add_theme_stylebox_override("panel", HudTheme.sheet())
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = 20.0
	_panel.offset_right = -20.0
	_panel.offset_bottom = -28.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.visible = false
	_picture.radius = 14.0
	add_child(_picture)
	add_child(_panel)
	_face.custom_minimum_size = Vector2.ONE * HudTheme.px(PORTRAIT)
	_face.focus = Vector2(0.5, 0.3)
	_face.radius = 14.0
	_face.rim = HudTheme.RING
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	_panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	head.add_child(_face)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(_name)
	names.add_child(_count)
	head.add_child(names)
	column.add_child(head)
	_text.custom_minimum_size.y = HudTheme.px(118)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	column.add_child(_text)
	_more.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	column.add_child(_more)
	_next.focus_mode = Control.FOCUS_NONE
	_next.pressed.connect(advance)
	column.add_child(_next)
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			advance())

func open(pages: Array) -> void:
	if pages.is_empty():
		return
	_pages = pages
	_index = -1
	visible = true
	modulate.a = 0.0
	if is_inside_tree():
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	else:
		modulate.a = 1.0
	_turn()

func is_open() -> bool:
	return visible

## The page showing, or -1.
func page() -> int:
	return _index

func text() -> String:
	return _text.text

## The rest of the words, or the next page, or the end.
func advance() -> void:
	if not visible:
		return
	if _text.visible_ratio < 1.0:
		_shown = INF
		_text.visible_ratio = 1.0
		return
	if not (_pages[_index].get("choices", []) as Array).is_empty():
		return
	_turn()

## Whether the page on show waits for a choice.
func asks() -> bool:
	return visible and _index >= 0 and not (_pages[_index].get("choices", []) as Array).is_empty()

func _turn() -> void:
	_index += 1
	if _index >= _pages.size():
		close()
		finished.emit()
		return
	var p: Dictionary = _pages[_index]
	_face.texture = Picture.texture_of("people/" + String(p["who"]))
	_face.queue_redraw()
	_show_picture(String(p.get("picture", "")))
	_show_more(p)
	_name.text = Loc.t("people.%s.name" % p["who"])
	var lang := Fmt.lang()
	_count.text = "%s / %s" % [Fmt.amount(lang, _index + 1), Fmt.amount(lang, _pages.size())] if _pages.size() > 1 else Loc.t("people.%s.role" % p["who"])
	if p.has("title"):
		_count.text = p["title"]
	_text.text = p["text"]
	_text.visible_ratio = 0.0
	_shown = 0.0
	var button := String(p.get("button", ""))
	_next.text = button if button != "" else Loc.t("story.next")
	if String(p.get("voice", "")) != "":
		GameSound.say(p["who"], p["voice"])
	elif _index > 0:
		GameSound.play("letter", -4.0)
	page_turned.emit(_index)

## The page's picture fills the screen over the card, and moves in slowly while it is read.
func _show_picture(picture: String) -> void:
	_picture.visible = Picture.has(picture)
	if not _picture.visible:
		return
	_picture.texture = Picture.texture_of(picture)
	_picture.zoom = 1.0
	_place_picture.call_deferred()
	if is_inside_tree():
		create_tween().tween_property(_picture, "zoom", 1.12, 16.0).set_trans(Tween.TRANS_SINE)

func _place_picture() -> void:
	var top := HudTheme.px(26)
	_picture.position = Vector2(20.0, top)
	_picture.size = Vector2(size.x - 40.0, clampf(_panel.position.y - top - HudTheme.px(8), 0.0, (size.x - 40.0) * 1.05))
	_picture.position.y = maxf(top, _panel.position.y - _picture.size.y - HudTheme.px(8))

func _show_more(p: Dictionary) -> void:
	for child in _more.get_children():
		_more.remove_child(child)
		child.queue_free()
	var lang := Fmt.lang()
	var gains: Array = (p.get("gains", []) as Array).map(func(g: Dictionary) -> Control: return UiKit.cost_chip(g["id"], "+" + Fmt.amount(lang, g["amount"]), false))
	if int(p.get("fighters", 0)) > 0:
		gains.append(UiKit.stat_chip("troop_infantry", Loc.t("taleUi.fighters", {"count": Fmt.amount(lang, p["fighters"])})))
	if not gains.is_empty():
		_more.add_child(UiKit.label(Loc.t("taleUi.gained"), UiKit.SMALL, HudTheme.TEXT_SECOND))
		_more.add_child(UiKit.chips(gains))
	var choices: Array = p.get("choices", [])
	_next.visible = choices.is_empty()
	for i in choices.size():
		_more.add_child(_choice(choices[i], "green" if i == 0 else "wood"))
	_more.visible = _more.get_child_count() > 0

## A choice as a wide button with its price beside it.
func _choice(c: Dictionary, kind: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var b := Button.new()
	b.text = c["text"]
	b.name = "Choice_" + String(c["id"])
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 1.0))
	b.add_theme_font_override("font", load(UiKit.BOLD))
	HudTheme.dress(b, kind)
	b.disabled = bool(c.get("blocked", false))
	b.pressed.connect(func() -> void:
		for other in _more.find_children("Choice_*", "Button", true, false):
			(other as Button).disabled = true
		chosen.emit(String(c["id"])))
	row.add_child(b)
	for item: Dictionary in c.get("cost", []):
		var chip := UiKit.cost_chip(item["id"], Fmt.amount(Fmt.lang(), item["amount"]), item["lacking"])
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
	return row

func close() -> void:
	visible = false
	_index = -1
	GameSound.hush()

func _process(delta: float) -> void:
	if not visible or _text.visible_ratio >= 1.0:
		return
	_shown += delta * LETTERS_PER_S
	_text.visible_ratio = minf(1.0, _shown / maxf(1.0, _text.text.length()))
