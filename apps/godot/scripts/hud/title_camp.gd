class_name TitleCamp
extends Node
## The painted camp alive behind the first screen: the game's own camp pictures (BaseView, with the name plates off) standing at a
## quiet built-up state, soldiers walking and the farm's smoke rising, the view drifting slowly over it (TitleCampModel).
## It draws on a canvas layer of its own, under the screen's content.

var _layer := CanvasLayer.new()
var _base := BaseView.new()
var _levels := TitleCampModel.levels()
var _summary: Dictionary = {}
var _fit: Dictionary = {}
var _seconds := 0.0
var _view := Vector2.ZERO

## Builds the camp on a canvas layer at `layer_index` (under the screen's own layer) and starts the drift.
func start(layer_index: int) -> void:
	_layer.layer = layer_index
	add_child(_layer)
	_base.layer = _layer
	_layer.add_child(_base)
	var caps := Balance.storage_cap(int(_levels["hq"]))
	var amounts := {}
	for id: String in ["food", "materiel", "funds", "support"]:
		amounts[id] = float(caps.get(id, 0)) * 0.5
	_summary = CampSummary.build(_levels, null, {}, amounts)
	_base.build()
	_base.set_labels_shown(false)
	set_alpha(1.0)
	_base.start_zoom_by(TitleCampModel.ZOOM_BY)
	refit()
	_apply()
	set_process(true)

## Fits the camp to the viewport again (a rotation or a window resize).
func refit() -> void:
	_view = get_viewport().get_visible_rect().size
	_base.apply_fit(_view, 0.0, 0.0)
	_fit = CampLayout.fit(_view, 0.0, 0.0, TitleCampModel.ZOOM_BY)

func _process(delta: float) -> void:
	_seconds += delta
	_apply()

func _apply() -> void:
	if _fit.is_empty():
		return
	_base.set_state(_levels, null, TitleCampModel.clock_ms(_seconds), _summary)
	_layer.scale = Vector2.ONE * float(_fit["zoom"])
	_layer.offset = TitleCampModel.offset(_fit, _seconds)

func is_started() -> bool:
	return not _fit.is_empty()

## Fades the camp (its pictures' alpha): the layer has no alpha of its own.
func set_alpha(a: float) -> void:
	_base.modulate = Color(TitleCampModel.DUSK.r, TitleCampModel.DUSK.g, TitleCampModel.DUSK.b, a)

func is_shown() -> bool:
	return _layer.visible

func set_shown(on: bool) -> void:
	_layer.visible = on
	set_process(on)
