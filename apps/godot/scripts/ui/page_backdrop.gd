class_name PageBackdrop
extends Control
## What a full page stands on: a plain dark wall with a soft warm light from above. No frame round it: the cards on it are the shapes to
## read, and every px of a phone's width is theirs. The page's content stays `MARGIN` mockup px from the edges.

const MARGIN := 12.0
## The cloth, darkened, so the cards on it stand out.
const TINT := Color(0.80, 0.77, 0.76)

var _wall: Texture2D = load(HudTheme.KIT + "fill_cloth.webp")
var _light := _make_light()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)

func _draw() -> void:
	var all := Rect2(Vector2.ZERO, size)
	draw_texture_rect(_wall, all, true, TINT)
	draw_texture_rect(_light, all, false)

## Warm in the upper middle, dark toward the corners.
static func _make_light() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color(1.0, 0.8, 0.45, 0.07), Color(0.2, 0.1, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.3)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.3)
	texture.fill_to = Vector2(0.5, 1.15)
	texture.width = 128
	texture.height = 256
	return texture
