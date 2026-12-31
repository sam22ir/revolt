@tool
class_name FlagPart
extends Sprite2D
## A cloth on a pole, waving: the frames of its sheet, one after the other (visuals/parts/flag, tools/blender/part_render.py). Its origin
## is the top of the pole.

@export var fps := 10.0
## Where in its wave it starts, so two flags side by side do not move as one.
@export_range(0.0, 1.0) var phase := 0.0

## Flies the flag of `land` (visuals/parts/flag/flag_<land>.webp); the first land's is the one in the scene.
func fly(land: String) -> void:
	var path := "res://visuals/parts/flag/flag_%s.webp" % land
	if ResourceLoader.exists(path):
		texture = load(path)

func show_time(now_ms: int) -> void:
	frame = posmod(floori(now_ms / 1000.0 * fps + phase * hframes * vframes), hframes * vframes)
