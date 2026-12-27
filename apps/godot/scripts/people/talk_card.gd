class_name TalkCard
extends Control
## Someone from the camp talks to the player: their portrait, their name and their words, a page at a time, over the camp they stand in. The words
## come in as they are spoken; a tap shows them all, the next tap turns the page. Used for the story (GDD section 4.8) and for anything a person
## has to say that a bubble is too small for.

signal finished
signal page_turned(index: int)

const LETTERS_PER_S := 48.0
const PORTRAIT := 92.0

## [{who, text, voice (the line's name, or ""), button (the text of the button, or "" for Next)}]
var _pages: Array = []
var _index := -1
var _dim := ColorRect.new()
var _panel := PanelContainer.new()
var _face := HudIcon.new("", PORTRAIT)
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
	add_child(_panel)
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
	_turn()

func _turn() -> void:
	_index += 1
	if _index >= _pages.size():
		close()
		finished.emit()
		return
	var p: Dictionary = _pages[_index]
	_face.set_icon("person_" + String(p["who"]))
	_name.text = Loc.t("people.%s.name" % p["who"])
	var lang := Fmt.lang()
	_count.text = "%s / %s" % [Fmt.amount(lang, _index + 1), Fmt.amount(lang, _pages.size())] if _pages.size() > 1 else Loc.t("people.%s.role" % p["who"])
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

func close() -> void:
	visible = false
	_index = -1
	GameSound.hush()

func _process(delta: float) -> void:
	if not visible or _text.visible_ratio >= 1.0:
		return
	_shown += delta * LETTERS_PER_S
	_text.visible_ratio = minf(1.0, _shown / maxf(1.0, _text.text.length()))
