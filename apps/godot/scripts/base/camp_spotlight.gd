class_name CampSpotlight
extends Node2D
## The chosen building of the camp: evening falls on everything else, a warm light comes up under the building and a gold edge runs round its
## own shape. The building itself stands over the dark (CampPicture.lift) and gives a small jump as it is chosen.

const Z := 210
## How dark the rest of the camp goes.
const DARK := 0.52
const NIGHT := Color(0.07, 0.05, 0.09)
const EDGE := Color("ffe08a")
const EDGE_PX := 5.0
const IN_S := 0.22
const JUMP := 0.055
const SIDES := 20

var _picture: CampPicture
var _id := ""
var _look := 1
var _built := true
var _on := 0.0
var _jump := 0.0
var _zoom := 1.0
var _rim := Node2D.new()
var _glow: GradientTexture2D
var _tween: Tween
var _beat := 0.0

func _init(picture: CampPicture) -> void:
	_picture = picture
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.45, Color(1, 1, 1, 0.5))
	_glow = GradientTexture2D.new()
	_glow.gradient = fade
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 64
	_glow.height = 64
	var flat := ShaderMaterial.new()
	flat.shader = preload("res://scripts/base/flat_tint.gdshader")
	_rim.material = flat
	_rim.draw.connect(_draw_rim)
	add_child(_rim)
	visible = false

func chosen() -> String:
	return _id

## Turns the light on building `id` ("" turns it off).
func choose(id: String, look: int, built: bool) -> void:
	if id == _id:
		return
	if _id != "":
		_picture.lift(_id, false)
	if _tween != null:
		_tween.kill()
	_id = id
	_look = look
	_built = built
	if id == "":
		_on = 0.0
		visible = false
		return
	visible = true
	_picture.lift(id, true)
	if not is_inside_tree():
		_show(1.0)
		return
	_tween = create_tween()
	_tween.tween_method(_show, 0.0, 1.0, IN_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _show(on: float) -> void:
	_on = on
	_jump = sin(on * PI) * JUMP
	_picture.jump(_id, 1.0 + _jump, foot())
	queue_redraw()
	_rim.queue_redraw()

## The layer's zoom, so the edge is as thick on the screen however near the camp is.
func set_zoom(zoom: float) -> void:
	_zoom = maxf(zoom, 0.01)

func _process(delta: float) -> void:
	if _id != "":
		_beat += delta
		_rim.queue_redraw()

## The middle of the building's foot, which it jumps from.
func foot() -> Vector2:
	var r := rect()
	return Vector2(r.get_center().x, r.end.y - r.size.y * 0.12)

## The building's picture on the camp.
func rect() -> Rect2:
	return CampArt.body_rect(_id, _look) if _built else CampLayout.plot_rect(_id)

func _draw() -> void:
	if _id == "":
		return
	var world := Rect2(Vector2(0.0, -CampLayout.world().y * 0.5), CampLayout.world() * Vector2(1.0, 2.0)).grow(400.0)
	draw_rect(world, Color(NIGHT, DARK * _on))
	var r := rect()
	var wide := maxf(r.size.x, r.size.y)
	var at := foot() - Vector2(0.0, r.size.y * 0.16)
	draw_texture_rect(_glow, Rect2(at - Vector2(wide, wide * 0.62) * 0.95, Vector2(wide, wide * 0.62) * 1.9), false, Color(1.0, 0.76, 0.36, 0.62 * _on))

func _draw_rim() -> void:
	if _id == "":
		return
	var tex := CampArt.body(_id, _look) if _built else CampArt.place(_id)
	var r := rect()
	var pivot := foot()
	var s := 1.0 + _jump
	var box := Rect2(pivot + (r.position - pivot) * s, r.size * s)
	var edge := EDGE_PX / _zoom * (1.0 + 0.16 * sin(_beat * 3.4))
	for pass_: Array in [[edge * 1.9, Color(1.0, 0.62, 0.2, 0.16)], [edge, EDGE]]:
		for i in SIDES:
			var way := Vector2.from_angle(TAU * i / SIDES) * float(pass_[0])
			_rim.draw_texture_rect(tex, Rect2(box.position + way, box.size), false, Color(pass_[1], (pass_[1] as Color).a * _on))
