class_name GroundSurface
extends Node2D
## The land itself: one quad over the map and the sea and desert past its edges, drawn by shaders/map_ground.gdshader from the two fields
## of GroundField and the painted grounds and rock (art/world, from tools/blender/world_land.py).

const SHADER: Shader = preload("res://shaders/map_ground.gdshader")
## Tiles past the map's edge that are drawn: as far as the camera can ever see.
const BEYOND := 340.0

var _size := 0
var _mat := ShaderMaterial.new()

func _ready() -> void:
	_mat.shader = SHADER
	set_land(LandLook.current)
	_mat.set_shader_parameter("hills_from", GroundField.HILLS)
	material = _mat

var _features: ImageTexture
var _land := ""

## Paints it in the grounds and rock of `land`, with the sea where that land has it.
func set_land(land: String) -> void:
	if land == _land:
		return
	_land = land
	_mat.set_shader_parameter("grounds", load(LandLook.dir(land) + "grounds.webp"))
	_mat.set_shader_parameter("cliff_tex", load(LandLook.dir(land) + "cliff.webp"))
	_mat.set_shader_parameter("noise_tex", load(LandLook.dir(LandLook.FIRST) + "noise.png"))
	_mat.set_shader_parameter("sea_all", 1.0 if LandLook.is_island(land) else 0.0)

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

## What the coast and the far view need: the map's seed and the points its regions grew from (Country.sites).
func set_country(seed: int, sites: PackedVector2Array, cell: int) -> void:
	var p := Coast.phases(seed)
	_mat.set_shader_parameter("coast_x", Vector3(p[0], p[1], p[2]))
	_mat.set_shader_parameter("coast_y", Vector3(p[3], p[4], p[5]))
	var n := roundi(sqrt(sites.size()))
	var px := PackedFloat32Array()
	for s: Vector2 in sites:
		px.append_array([s.x, s.y])
	_mat.set_shader_parameter("region_sites", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGF, px.to_byte_array())))
	_mat.set_shader_parameter("region_n", float(n))
	_mat.set_shader_parameter("region_cell", float(cell))

## How much the map is the chart of the whole country (0 to 1), and how much mist lies.
func set_far(share: float) -> void:
	_mat.set_shader_parameter("far", share)

func set_mist(amount: float) -> void:
	_mat.set_shader_parameter("mist", amount)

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
