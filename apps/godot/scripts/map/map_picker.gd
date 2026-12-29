class_name MapPicker
extends RefCounted
## Which tile a tap on the map means: the tile that names the place under the finger, wherever on that place's picture it falls (MapPlaces),
## the nearest place first, since it is drawn over those behind it; else the tile under the finger. Villages and sites lie lower than what
## stands on the land, so a camp or a post in front of one wins.

const BADGE_RADIUS := 15.0
const LOW: Array[String] = ["village", "site", "sight"]

## The target's tile (x, y) for the world point `world`, or (-1, -1) off the map.
static func pick(snapshot: Dictionary, size: int, world: Vector2, sights: Array = []) -> Vector2i:
	var places := MapPlaces.all(snapshot, sights.filter(func(s: Dictionary) -> bool: return not s["edge"]))
	for low: bool in [false, true]:
		for i in range(places.size() - 1, -1, -1):
			var p: Dictionary = places[i]
			if LOW.has(p["kind"]) == low and MapPlaces.hit(p, world):
				return p["tile"]
	return tile_under(size, world)

## The tile under a point, or (-1, -1) off the map.
static func tile_under(size: int, world: Vector2) -> Vector2i:
	var frac := Iso.world_to_tile(world)
	var tile := Vector2i(int(floor(frac.x)), int(floor(frac.y)))
	return Vector2i(-1, -1) if tile.x < 0 or tile.y < 0 or tile.x >= size or tile.y >= size else tile
