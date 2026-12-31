shader_type canvas_item;
render_mode blend_disabled;
// What stands still of the world map's land, painted once into a tile (GroundSurface).
#define BAKE
#include "res://shaders/map_ground.gdshaderinc"
#include "res://shaders/map_ground_all.gdshaderinc"
