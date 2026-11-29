class_name EraSky
extends CanvasLayer
## The veil itself: a full-screen navy rectangle over the base and the map, under the HUD, that takes no taps.

var _veil := ColorRect.new()

func _init() -> void:
	layer = 0
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false
	add_child(_veil)

## Sets the veil for `timeline` at `now_ms`.
func show_for(timeline: Dictionary, now_ms: int) -> void:
	var d := EraSkyModel.darkness(timeline, now_ms)
	_veil.visible = d > 0.0
	_veil.color = Color(EraSkyModel.TINT, d)

func darkness_shown() -> float:
	return _veil.color.a if _veil.visible else 0.0
