@tool
class_name BuildingVisual
extends Node2D
## One look of a building, as a scene that can be opened and changed in the editor (visuals/buildings/<id>/look_<n>.tscn). The scene's
## origin is the building's front corner; "Body" is its painted picture, and everything else in it is a moving part: put any part from
## visuals/parts in, or an AnimationPlayer. In the editor the parts move by themselves; in the game they show the time CampPicture gives.

## Cloth on the picture that moves in the wind: ovals inside these boxes (in the scene's units), at most MAX_SWAYS.
@export var sways: Array[Rect2] = []:
	set(v):
		sways = v
		_apply_sways()
## How far the cloth moves, in world units.
@export_range(0.0, 3.0, 0.05) var wind := 0.9:
	set(v):
		wind = v
		_apply_sways()

const MAX_SWAYS := 6
const SHADER := preload("res://visuals/parts/sway.gdshader")

var _material: ShaderMaterial

func _ready() -> void:
	_apply_sways()

func body() -> Sprite2D:
	return get_node_or_null("Body") as Sprite2D

func _apply_sways() -> void:
	var picture := body()
	if picture == null or picture.texture == null:
		return
	if sways.is_empty():
		picture.material = null
		_material = null
		return
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		picture.material = _material
	var size := picture.texture.get_size() * picture.scale
	var boxes: Array[Vector4] = []
	for i in MAX_SWAYS:
		if i < sways.size():
			var r := sways[i]
			var middle := (r.get_center() - picture.position) / size
			boxes.append(Vector4(middle.x, middle.y, r.size.x * 0.5 / size.x, r.size.y * 0.5 / size.y))
		else:
			boxes.append(Vector4(0, 0, 0, 0))
	_material.set_shader_parameter("boxes", boxes)
	_material.set_shader_parameter("push", Vector2(wind, wind) / size)

## Shows the building at `now_ms`. `lit` is off when no one cooks (food runs low): parts in the group "hearth" are then hidden.
func tick(now_ms: int, lit := true) -> void:
	if _material != null:
		_material.set_shader_parameter("seconds", fposmod(now_ms / 1000.0, 3600.0))
	for part in get_children():
		if part.has_method("show_time"):
			part.call("show_time", now_ms)
		if part.is_in_group("hearth"):
			(part as CanvasItem).visible = lit

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		tick(Time.get_ticks_msec())
	else:
		set_process(false)
