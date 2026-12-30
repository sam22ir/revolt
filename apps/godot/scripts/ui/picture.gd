class_name Picture
extends Control
## A painted picture (art/<name>.webp: heroes, people, story, scenes) that fills its rectangle, cropped round `focus`, with rounded corners, the
## kit's thin rim and, for a title over it, a shade that rises from the bottom. Pictures are big, so nothing keeps them once they are off screen.

const DIR := "res://art/"

var texture: Texture2D
## Where the crop looks, as a share of the picture: portraits a little above the middle.
var focus := Vector2(0.5, 0.42)
## How dark the bottom is, 0 to 1.
var shade := 0.0
var radius := 10.0
var rim := Color("6b5236")
## 1 shows as much of the picture as fits; more moves in.
var zoom := 1.0:
	set(value):
		zoom = value
		queue_redraw()

func _init(picture := "", height := 0.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size.y = HudTheme.px(height)
	texture = texture_of(picture)
	resized.connect(queue_redraw)

static func path_of(picture: String) -> String:
	return DIR + of_land(picture) + ".webp"

## The people of the camp and the pictures of the story are each land's own: "people/kaddour" is the old guide of the player's land, and
## "story/ch3" the third chapter of theirs.
static func of_land(picture: String) -> String:
	var land := Loc.background_id if Loc.background_id != "" else LandLook.FIRST
	if picture.begins_with("people/") and land != LandLook.FIRST:
		return "people/%s/%s" % [land, picture.trim_prefix("people/")]
	if picture.begins_with("story/ch"):
		return "story/%s/%s" % [land, picture.trim_prefix("story/")]
	return picture

static func has(picture: String) -> bool:
	return picture != "" and ResourceLoader.exists(path_of(picture))

static func texture_of(picture: String) -> Texture2D:
	return load(path_of(picture)) as Texture2D if has(picture) else null

## A picture across the page with a title and a quieter line over its foot.
static func banner(picture: String, height: float, title: String, line := "") -> Picture:
	var p := Picture.new(picture, height)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.shade = 0.82
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(HudTheme.px(12)))
	words.alignment = BoxContainer.ALIGNMENT_END
	words.add_theme_constant_override("separation", 0)
	if title != "":
		words.add_child(outlined(title, UiKit.BIG, true))
	if line != "":
		words.add_child(outlined(line, UiKit.BODY, false))
	p.add_child(words)
	return p

static func outlined(text: String, size_px: float, bold: bool) -> Label:
	var l := UiKit.label(text, size_px, HudTheme.BUTTON_TEXT, bold, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_outline_color", HudTheme.BUTTON_INK)
	l.add_theme_constant_override("outline_size", roundi(HudTheme.px(2.6)))
	return l

## The part of a `tex`-sized picture that covers `box`, in the picture's own pixels.
static func crop(tex: Vector2, box: Vector2, at: Vector2, closer := 1.0) -> Rect2:
	if tex.x <= 0.0 or tex.y <= 0.0 or box.x <= 0.0 or box.y <= 0.0:
		return Rect2()
	var fit := maxf(box.x / tex.x, box.y / tex.y) * maxf(1.0, closer)
	var part := box / fit
	return Rect2((tex - part) * at.clamp(Vector2.ZERO, Vector2.ONE), part)

## The outline of a rounded rectangle, clockwise.
static func outline(box: Rect2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corner := minf(r, minf(box.size.x, box.size.y) * 0.5)
	var centres := [box.position + Vector2(corner, corner), Vector2(box.end.x - corner, box.position.y + corner), box.end - Vector2(corner, corner), Vector2(box.position.x + corner, box.end.y - corner)]
	for i in 4:
		for step in 7:
			points.append((centres[i] as Vector2) + Vector2.from_angle(PI + (i + step / 6.0) * PI * 0.5) * corner)
	return points

func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var box := Rect2(Vector2.ZERO, size)
	var points := outline(box.grow(-1.5), HudTheme.px(radius))
	if texture == null:
		draw_colored_polygon(points, Color("2c241b"))
	else:
		var tex := texture.get_size()
		var part := crop(tex, size, focus, zoom)
		var uvs := PackedVector2Array()
		for p in points:
			uvs.append((part.position + p / size * part.size) / tex)
		draw_colored_polygon(points, Color.WHITE, uvs, texture)
	if shade > 0.0:
		var colours := PackedColorArray()
		var low := PackedVector2Array()
		var from := size.y * 0.35
		for p in points:
			var q := Vector2(p.x, maxf(p.y, from))
			low.append(q)
			colours.append(Color(0.07, 0.045, 0.02, shade * (q.y - from) / (size.y - from)))
		# The upper corners fall on one line, which a polygon cannot hold twice: a band below the line and the rounded foot.
		_draw_foot(low, colours, from)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, HudTheme.BUTTON_INK, HudTheme.px(2.6), true)
	draw_polyline(closed, rim, HudTheme.px(1.4), true)

func _draw_foot(points: PackedVector2Array, colours: PackedColorArray, from: float) -> void:
	var foot := PackedVector2Array([Vector2(1.5, from), Vector2(size.x - 1.5, from)])
	var tint := PackedColorArray([Color(0.07, 0.045, 0.02, 0.0), Color(0.07, 0.045, 0.02, 0.0)])
	for i in range(14, points.size()):
		if points[i].y > from + 0.5:
			foot.append(points[i])
			tint.append(colours[i])
	draw_polygon(foot, tint)
