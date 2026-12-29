class_name PlacePicture
extends PanelContainer
## A place of the world map as it stands there (MapArt), on a patch of its ground in a rounded frame: what a sheet shows of the thing that
## was tapped, so the eye goes from the map to the sheet without reading.

const GRASS := Color("8f9f55")
const SAND := Color("c9a873")
const ASH := Color("a58f74")

var piece := ""

func _init(name_id: String, size := 76.0, ground := GRASS) -> void:
	piece = name_id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(size * 1.18, size) * HudTheme.SCALE
	var box := HudTheme.flat(ground, 9.0, HudTheme.BUTTON_INK, 1.4)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, HudTheme.px(3))
	add_theme_stylebox_override("panel", box)
	var picture := TextureRect.new()
	picture.texture = MapArt.texture(name_id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)

## The picture of what stands on a tile (TileModel.info), or null for empty land.
static func of_tile(info: Dictionary, size := 76.0) -> PlacePicture:
	match info["kind"]:
		"own", "camp":
			return PlacePicture.new(MapArt.npc_piece("base"), size)
		"hq":
			return PlacePicture.new(MapArt.era_piece("alliance_hq"), size)
		"npc":
			return of_npc(String(info["npc"]["kind"]), size)
		"site":
			return of_site(info["site"], size)
		"village":
			return PlacePicture.new(MapArt.era_piece("village_" + String(info["village"]["kind"])), size)
	return null

static func of_npc(kind: String, size := 76.0) -> PlacePicture:
	return PlacePicture.new(MapArt.npc_piece(kind), size, ASH)

static func of_site(site: Dictionary, size := 76.0) -> PlacePicture:
	return PlacePicture.new(MapArt.site(String(site["kind"]), int(site["level"])), size, SAND)
