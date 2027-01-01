class_name MapGround
extends RefCounted
## The squares everything on the map stands on (rules: map-footprint.ts, alliance-footprint.ts): how many across, and which ones. What is drawn,
## tapped, selected, walked round and built beside all ask here, so a thing is as large as it looks. Pure.

## A place's kind as MapPlaces names it. The sights of the coast stand in the sea past the map and hold no square of it.
static func span_of(kind: String, it: Dictionary) -> int:
	var m: Dictionary = Balance.data()["map"]
	match kind:
		"base":
			return int(m["spans"]["tents"]) if it.has("tents") else int(m["baseSpan"])
		"neighbour":
			return int(m["baseSpan"])
		"npc":
			return npc_span(int(it.get("level", 1)))
		"freed":
			return int(m["strongholdSpan"])
		"hq":
			return int(m["hqSpan"])
		"ally":
			return AllianceBuildingsModel.span_of(String(it["building"]))
		"village", "site":
			return int(m["spans"][kind])
		"sight":
			return 0 if it.get("edge", false) else int(m["spans"]["sight"])
	return 1

static func npc_span(level: int) -> int:
	var spans: Array = Balance.data()["map"]["npcSpans"]
	return int(spans[level - 1]) if level >= 1 and level <= spans.size() else 1

## The squares `span` across that the tile `at` names: it is their middle, or the first of the middle ones (rules squaresOf).
static func squares(at: Vector2i, span: int) -> Rect2i:
	return Rect2i(at - Vector2i.ONE * ((span - 1) >> 1), Vector2i.ONE * span)

static func of(kind: String, it: Dictionary) -> Rect2i:
	return squares(Vector2i(int(it["x"]), int(it["y"])), span_of(kind, it))

## The middle of some squares, in world px.
static func middle(ground: Rect2i) -> Vector2:
	return Iso.tile_to_world(ground.position.x + ground.size.x * 0.5, ground.position.y + ground.size.y * 0.5)

static func centre(kind: String, it: Dictionary) -> Vector2:
	return middle(of(kind, it))

## The free squares between two grounds: 0 when they touch, below 0 when they share one (rules footprintGap).
static func gap(a: Rect2i, b: Rect2i) -> int:
	return maxi(maxi(a.position.x - b.end.x, b.position.x - a.end.x), maxi(a.position.y - b.end.y, b.position.y - a.end.y))

## Whether `ground` keeps `free` squares from everything in `places` (MapPlaces), the player's own alliance left out with `own_alliance`.
static func fits(ground: Rect2i, places: Array, free: int, own_alliance := false) -> bool:
	for p: Dictionary in places:
		if own_alliance and ((p["kind"] == "hq" and p["it"].get("mine", false)) or (p["kind"] == "ally" and not p["it"].has("tag"))):
			continue
		if p["kind"] == "sight" and p["it"]["edge"]:
			continue
		if gap(ground, MapPlaces.ground(p)) < free:
			return false
	return true

## The rim of `span` squares about their middle, in world px: `steps` points to a side, from the top corner round to the right.
static func rim(span: int, steps := 8) -> PackedVector2Array:
	var half := Vector2(Iso.TILE_W, Iso.TILE_H) * 0.5 * span
	var corners := [Vector2(0.0, -half.y), Vector2(half.x, 0.0), Vector2(0.0, half.y), Vector2(-half.x, 0.0)]
	var out := PackedVector2Array()
	for side in 4:
		for i in steps:
			out.append((corners[side] as Vector2).lerp(corners[(side + 1) % 4], float(i) / steps))
	return out

## The lines between `span` squares, as pairs of points about their middle.
static func lines(span: int) -> PackedVector2Array:
	var c := rim(span, 1)
	var out := PackedVector2Array()
	for i in range(1, span):
		var t := float(i) / span
		out.append_array([c[0].lerp(c[1], t), c[3].lerp(c[2], t), c[0].lerp(c[3], t), c[1].lerp(c[2], t)])
	return out
