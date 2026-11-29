class_name SpotPickBar
extends PanelContainer
## The panel over the map while the leader places an alliance building's ghost: the building's name, whether the ghost's spot is valid (or
## why not), "Build here" (off when the spot is refused) and "Cancel". Its taps stay on the bar (the map under it does not see them).
## It shows what the map's ghost holds and never decides; the server checks the start.

## "Build here" was pressed for `tile`.
signal build_requested(tile: Vector2i)
## Cancel was pressed: the placement ends without a build.
signal cancelled

var _tile := AllianceGhostModel.NO_TILE
var _ok := false
var _name := UiKit.label("", UiKit.BODY + 2.0, HudTheme.RING, true, true)
var _reason := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var _build := UiKit.primary_button("")
var _cancel := Button.new()

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", HudTheme.sheet(14.0, 12.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	box.add_child(_name)
	box.add_child(_reason)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_cancel.focus_mode = Control.FOCUS_NONE
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudTheme.dress(_cancel, "wood")
	_cancel.pressed.connect(func() -> void: cancelled.emit())
	_build.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build.pressed.connect(func() -> void: build_requested.emit(_tile))
	answers.add_child(_cancel)
	answers.add_child(_build)
	box.add_child(answers)
	add_child(box)

## Shows the bar for a building (its name is the title). The spot is set with set_spot.
func show_for(building_name: String) -> void:
	_name.text = building_name
	_cancel.text = Loc.t("alliance.buildings.cancelGhost")
	_build.text = Loc.t("alliance.buildings.buildHere")
	_reason.text = Loc.t("alliance.buildings.ghostHint")
	_tile = AllianceGhostModel.NO_TILE
	_ok = false
	_refresh()
	visible = true

## The ghost's spot: its tile and the refusal reason ("" when it is valid). The reason shows as a locale line; Build is off when refused.
func set_spot(tile: Vector2i, reason_id: String) -> void:
	_tile = tile
	_ok = reason_id == AllianceSpotModel.REASON_OK and tile != AllianceGhostModel.NO_TILE
	var key := AllianceGhostModel.reason_key(reason_id)
	_reason.text = Loc.t(key) if key != "" else Loc.t("alliance.buildings.spotOk")
	_refresh()

## Shows a line from a locale key (a refused start's reason), without changing the spot.
func show_note(key: String) -> void:
	_reason.text = Loc.t(key)

func hide_bar() -> void:
	visible = false

func _refresh() -> void:
	_build.disabled = not _ok
