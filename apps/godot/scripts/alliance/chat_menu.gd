class_name ChatMenu
extends Control
## What a player can do about a message that is not theirs: report it, or stop seeing the one who wrote it. A tap outside closes it.

signal report_requested(id: int)
signal block_requested(handle: String)

var _id := 0
var _handle := ""
## The writer's name and words are player text: plain labels of their own.
var _name := UiKit.label("", UiKit.TITLE, HudTheme.BUTTON_TEXT, true)
var _text := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _report := UiKit.primary_button("")
var _block := UiKit.primary_button("")
var _close := UiKit.primary_button("")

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
	card.custom_minimum_size.x = HudTheme.px(310)
	card.add_theme_stylebox_override("panel", HudTheme.sheet(18.0, 18.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	for part: Control in [_name, _text, _report, _block, _close]:
		box.add_child(part)
	HudTheme.dress(_report, "red")
	HudTheme.dress(_block, "wood")
	HudTheme.dress(_close, "wood")
	card.add_child(box)
	centre.add_child(card)
	_report.pressed.connect(func() -> void:
		visible = false
		report_requested.emit(_id))
	_block.pressed.connect(func() -> void:
		visible = false
		block_requested.emit(_handle))
	_close.pressed.connect(func() -> void: visible = false)

func open(line: Dictionary) -> void:
	_id = int(line["id"])
	_handle = String(line["handle"])
	_name.text = _handle
	_text.text = String(line["text"]).left(160)
	_report.text = Loc.t("chat.report")
	_block.text = Loc.t("chat.block")
	_close.text = Loc.t("chat.menuClose")
	visible = true

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		visible = false
