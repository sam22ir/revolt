@tool
class_name SmokePart
extends Node2D
## Smoke from a chimney or a fire: puffs that rise, drift, swell and fade. Its origin is where the smoke comes out. Give it the group
## "hearth" and it stops when no one cooks.

const PUFFS := 5
const COLOR := Color(0.96, 0.95, 0.92, 0.8)
@export var life_s := 6.0
@export var rise := 62.0
@export var size := 1.0

static var _puff: GradientTexture2D
var _now_ms := 0

func show_time(now_ms: int) -> void:
	_now_ms = now_ms
	queue_redraw()

## One puff at `now_ms`: {at, radius, alpha}, `at` from where the smoke comes out. Each puff starts again when it is gone.
static func puff(index: int, now_ms: int, life := 6.0, rise_ := 62.0) -> Dictionary:
	var t := fposmod(now_ms / 1000.0 / life + float(index) / PUFFS, 1.0)
	var drift := sin(t * 3.0 + index) * 5.0 + t * 10.0
	return {
		"at": Vector2(drift, -t * rise_),
		"radius": 7.0 + t * 20.0,
		"alpha": COLOR.a * smoothstep(0.0, 0.12, t) * (1.0 - t),
	}

func _draw() -> void:
	if _puff == null:
		_puff = CampLife.puff_texture()
	for i in PUFFS:
		var p := puff(i, _now_ms, life_s, rise)
		var r := float(p["radius"]) * size
		draw_texture_rect(_puff, Rect2(p["at"] * size - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(COLOR, p["alpha"]))
