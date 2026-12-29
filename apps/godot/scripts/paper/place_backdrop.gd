class_name PlaceBackdrop
extends Control
## The place a page is in (art/places/): the notice board, the table under the lamp, the book, the camp at night. It fills the page, a little
## darkened so what lies on it is read first. The book lies under the title row and turns over in Arabic, its back at the reading start.

const DIR := "res://art/places/%s.webp"

var place := ""
var tint := Color(0.86, 0.84, 0.82)
## Where the picture starts, in viewport px from the page's top.
var from := 0.0
var _picture: Texture2D
var _wall: Texture2D = load(HudTheme.KIT + "fill_cloth.webp")

func _init(place_: String, from_ := 0.0) -> void:
	place = place_
	from = from_
	_picture = load(DIR % place)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)

func _draw() -> void:
	var all := Rect2(Vector2.ZERO, size)
	if from > 0.0:
		draw_texture_rect(_wall, all, true, PageBackdrop.TINT)
	var box := Rect2(0.0, from, size.x, size.y - from)
	var tex := _picture.get_size()
	if place == "book":
		# Its edges are the page's: the whole of it, stretched to the room there is.
		var turned := is_layout_rtl()
		draw_set_transform(Vector2(size.x if turned else 0.0, 0.0), 0.0, Vector2(-1.0 if turned else 1.0, 1.0))
		draw_texture_rect(_picture, box, false, Color.WHITE)
		draw_set_transform(Vector2.ZERO)
		return
	draw_texture_rect_region(_picture, box, Picture.crop(tex, box.size, Vector2(0.5, 0.0)), tint)
