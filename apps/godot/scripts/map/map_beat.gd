class_name MapBeat
extends RefCounted
## When a layer of small moving things on the map is drawn anew: thirty times a second, however fast the screen is, and at once when the
## camera has gone further than the edge the layer draws round the view, or zoomed. Moving the camera alone needs no new drawing: what is
## drawn stays where it is on the land. The layers take turns (`late`, a share of a beat), so two never fall on one frame of a fast phone.

const BEAT_MS := 1000.0 / 30.0
## How far the camera goes before a layer is drawn again, in world px. Every layer draws at least this far past the view.
const EDGE := 60.0

var _late := 0.0
var _beat := -1.0
var _view := Rect2()
var _zoom := 0.0

func _init(late: float) -> void:
	_late = late

func due(now_ms: float, view: Rect2, zoom: float) -> bool:
	var beat := floorf(now_ms / BEAT_MS + _late)
	if beat == _beat and zoom == _zoom and _view.grow(EDGE).encloses(view):
		return false
	_beat = beat
	_view = view
	_zoom = zoom
	return true
