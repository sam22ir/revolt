class_name GroundLayer
extends Node2D
## The ground (GroundSurface). Props, region seams and objects are separate layers above (see WorldMap).

var _surface := GroundSurface.new()

func _ready() -> void:
	add_child(_surface)

## `land` and `features` are GroundField's pictures of the map.
## The land whose grounds and seas it wears (LandLook).
func set_land(land: String) -> void:
	_surface.set_land(land)

func build(size: int, land: Image, features: Image) -> void:
	_surface.setup(size, land, features)

func update_features(features: Image) -> void:
	_surface.update_features(features)

## The regions and which are liberated, drawn in the ground.
func set_regions(size: int, regions: PackedInt32Array, liberated: Dictionary) -> void:
	_surface.set_regions(size, regions, liberated)

func set_country(seed: int, sites: PackedVector2Array, cell: int) -> void:
	_surface.set_country(seed, sites, cell)

func set_mist(amount: float) -> void:
	_surface.set_mist(amount)

func set_view_zoom(view_zoom: float) -> void:
	_surface.set_far(WarMap.share(view_zoom))

func set_part_visible(_part: String, _visible_now: bool) -> void:
	pass
