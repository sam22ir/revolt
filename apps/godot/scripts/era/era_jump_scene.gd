class_name EraJumpScene
extends Control
## The jump-day story (EraJumpModel): a picture, a title and a few lines per panel on a dimmed screen, Next to turn the page and
## the last button to close. Shown once per jump (EraSeen "welcomed"), in place of the old single welcome card.

signal closed
## Emitted instead of `closed` when the player taps "See the Hall of Heroes" on the last panel.
signal hall_requested

var _page := 0
var _state := {}
var _picture := TextureRect.new()
var _title := UiKit.label("", UiKit.TITLE, HudTheme.TEXT, true, true)
var _body := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _counter := UiKit.label("", UiKit.BODY, HudTheme.TEXT, true, true)
var _next := Button.new()
var _hall := Button.new()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = HudTheme.px(330)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", HudTheme.sheet(18.0, 18.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	_picture.custom_minimum_size = Vector2(0, HudTheme.px(190))
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_picture)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	box.add_child(_body)
	box.add_child(_counter)
	_next.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_next, "red")
	_next.pressed.connect(_turn)
	box.add_child(_next)
	_hall.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_hall, "blue")
	_hall.pressed.connect(_open_hall)
	box.add_child(_hall)
	card.add_child(box)
	centre.add_child(card)

## Opens at the first panel for the base `state` (the server's, with its `eraJump`).
func open(state: Dictionary) -> void:
	_state = state
	_page = 0
	_show()
	visible = true

func page() -> int:
	return _page

func _show() -> void:
	var p := EraJumpModel.panel(_page, _state)
	_picture.texture = load(p["image"])
	_title.text = p["title"]
	_body.text = p["body"]
	_counter.text = EraJumpModel.page_text(_page)
	_next.text = EraJumpModel.button_text(_page)
	_hall.text = Loc.t("era.jump.hall")
	_hall.visible = _page >= EraJumpModel.count() - 1

func _turn() -> void:
	if _page >= EraJumpModel.count() - 1:
		close()
		return
	_page += 1
	_show()

func _open_hall() -> void:
	close()
	hall_requested.emit()

func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
