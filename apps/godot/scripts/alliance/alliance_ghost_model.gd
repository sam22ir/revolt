class_name AllianceGhostModel
extends RefCounted
## The ghost that places an alliance building on the map: the tile it stands on, its validity (AllianceSpotModel, the client's copy of the
## rules' checkBuildingSpot), the default tile (the valid tile nearest the HQ) and the tint and reason it shows. Plain functions; the
## server decides and checks the start again.

const NO_TILE := Vector2i(-1, -1)
const TINT_OK := Color(0.35, 0.85, 0.45, 0.55)
const TINT_BAD := Color(0.9, 0.25, 0.2, 0.55)

## The reason a building centre at `tile` is refused ("" when it may stand there), from AllianceSpotModel.check.
static func reason(tile: Vector2i, size: int, territory: Dictionary, blocked: Dictionary, span := 1) -> String:
	return AllianceSpotModel.check(tile.x, tile.y, size, territory, blocked, span)

## The first corner of a building `span` squares across whose middle is nearest to the world point `at`: it stands under the finger.
static func corner_at(at: Vector2, span: int) -> Vector2i:
	var t := Iso.world_to_tile(at) - Vector2.ONE * (span - 1) * 0.5
	return Vector2i(floori(t.x), floori(t.y))

## True when the ghost may be built on `tile`.
static func valid(tile: Vector2i, size: int, territory: Dictionary, blocked: Dictionary) -> bool:
	return tile != NO_TILE and reason(tile, size, territory, blocked) == AllianceSpotModel.REASON_OK

## The valid tile nearest `from` (squared distance; ties go to the earlier tile in `valid`). NO_TILE when there is none.
static func nearest(from: Vector2i, valid_tiles: Array[Vector2i]) -> Vector2i:
	var best := NO_TILE
	var best_d := -1
	for t: Vector2i in valid_tiles:
		var d := (t.x - from.x) * (t.x - from.x) + (t.y - from.y) * (t.y - from.y)
		if best_d < 0 or d < best_d:
			best = t
			best_d = d
	return best

## Where the ghost starts: the valid tile nearest the HQ. NO_TILE when no tile is valid.
static func default_tile(hq: Vector2i, valid_tiles: Array[Vector2i]) -> Vector2i:
	return nearest(hq, valid_tiles)

## Where a release at `tile` puts the ghost: the tile itself when it is valid, else the nearest valid tile (NO_TILE when none).
static func snap(tile: Vector2i, valid_tiles: Array[Vector2i]) -> Vector2i:
	for t: Vector2i in valid_tiles:
		if t == tile:
			return tile
	return nearest(tile, valid_tiles)

## The locale key of a refusal, or "" when the spot is fine.
static func reason_key(reason_id: String) -> String:
	return "" if reason_id == AllianceSpotModel.REASON_OK else "alliance.buildings.spotReason." + reason_id

## The ghost's tint: green on a valid spot, red when refused.
static func tint(ok: bool) -> Color:
	return TINT_OK if ok else TINT_BAD
