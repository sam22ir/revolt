class_name SpotPickBar
extends PanelContainer
## The strip over the map while the leader picks an alliance building's tile: what to tap, a note when a tap misses, and Back, which
## returns to the build sheet. Its taps stay on the bar (the map under it does not see them).

## Back was pressed: the pick ends without a tile.
signal cancelled

var _text := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _note := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _back := Button.new()

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", HudTheme.sheet(14.0, 12.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	box.add_child(_text)
	box.add_child(_note)
	_back.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_back, "wood")
	_back.pressed.connect(func() -> void: cancelled.emit())
	box.add_child(_back)
	add_child(box)

## Shows the bar for a building (its name is shown in the hint).
func show_for(building_name: String) -> void:
	_text.text = Loc.t("alliance.buildings.pickHint", {"name": building_name})
	_back.text = Loc.t("alliance.buildings.pickCancel")
	_note.text = ""
	visible = true

## Shows a note under the hint, from a locale key.
func show_note(key: String) -> void:
	_note.text = Loc.t(key)

func hide_bar() -> void:
	visible = false
