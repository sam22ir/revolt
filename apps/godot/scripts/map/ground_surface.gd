class_name GroundSurface
extends Node2D
## The land itself: one quad over the map and the sea and desert past its edges, drawn by shaders/map_ground.gdshader from the two fields
## of GroundField and the painted grounds and rock (art/world, from tools/blender/world_land.py).

const SHADER: Shader = preload("res://shaders/map_ground.gdshader")
const DIR := "res://art/world/"
## Tiles past the map's edge that are drawn: as far as the camera can ever see.
const BEYOND := 160.0

var _size := 0
var _mat := ShaderMaterial.new()

func _ready() -> void:
	_mat.shader = SHADER
	_mat.set_shader_parameter("grounds", load(DIR + "grounds.webp"))
	_mat.set_shader_parameter("cliff_tex", load(DIR + "cliff.webp"))
	_mat.set_shader_parameter("noise_tex", load(DIR + "noise.png"))
	_mat.set_shader_parameter("hills_from", GroundField.HILLS)
	material = _mat

var _features: ImageTexture

## A newer picture of the features (the same size), while the roads and rivers are still being drawn in.
func update_features(features: Image) -> void:
	if _features != null:
		_features.update(features)

## `land` and `features` are GroundField's pictures.
func setup(size: int, land: Image, features: Image) -> void:
	_size = size
	_mat.set_shader_parameter("map_size", float(size))
	_mat.set_shader_parameter("land", ImageTexture.create_from_image(land))
	_features = ImageTexture.create_from_image(features)
	_mat.set_shader_parameter("feature", _features)
	queue_redraw()

## The regions (id per tile) and which are liberated.
func set_regions(size: int, regions: PackedInt32Array, liberated: Dictionary) -> void:
	var bytes := PackedByteArray()
	bytes.resize(size * size * 2)
	for i in size * size:
		bytes[i * 2] = regions[i] % 256
		bytes[i * 2 + 1] = 255 if liberated.has(regions[i]) else 0
	_mat.set_shader_parameter("regions", ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RG8, bytes)))

func _draw() -> void:
	if _size > 0:
		draw_colored_polygon(Shores.outline(_size, BEYOND), Color.WHITE)
