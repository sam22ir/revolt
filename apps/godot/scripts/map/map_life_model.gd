class_name MapLifeModel
extends RefCounted
## Who is about on the world map besides the players' columns: people and mules on the roads, soldiers walking round their posts, and the flags of the
## freed regions. Pure: everything follows from the map and the time, so nothing is kept and nothing ticks. On a road through a freed region the
## army is not seen; on the others its patrols walk among the villagers.

## Tiles a walker covers in a second, and how many road tiles there are to one group.
const SPEED := 0.42
const TILES_PER_GROUP := 13.0
## The groups on the road: who walks, front to back, and how far behind the first (tiles).
const PEOPLE: Array = [[["mule", 0.0], ["pack", 0.75]], [["water", 0.0], ["water", 0.6]], [["pack", 0.0], ["mule", 0.7], ["child", 1.4]], [["child", 0.0], ["water", 0.55]]]
const ARMY: Array = [["legion", 0.0], ["legion", 0.55], ["legion", 1.1]]
## One group in this many is a patrol, where the army still holds the land.
const ARMY_EVERY := 4
## The sentry's round about a post, in world px, and how long it takes.
const ROUND := Vector2(54.0, 25.0)
const ROUND_MS := 26000.0

## Every group on every road at `now_ms`: [{road, f (0..1 along it), back (walking to its start), kind (index into PEOPLE, or -1 for the army)}].
static func groups(road_lengths: PackedFloat32Array, now_ms: float) -> Array:
	var out: Array = []
	for r in road_lengths.size():
		var length := road_lengths[r]
		if length < 4.0:
			continue
		var count := maxi(1, floori(length / TILES_PER_GROUP))
		for i in count:
			var h := GroundMath.hash01(r, i, 311)
			var walked := fposmod(now_ms / 1000.0 * SPEED * (0.85 + 0.3 * GroundMath.hash01(r, i, 312)) + h * length * 2.0, length * 2.0)
			var back := walked > length
			var along := (length * 2.0 - walked if back else walked) / length
			var army := (r + i) % ARMY_EVERY == ARMY_EVERY - 1
			out.append({"road": r, "f": along, "back": back, "kind": -1 if army else floori(GroundMath.hash01(r, i, 313) * PEOPLE.size()) % PEOPLE.size()})
	return out

## Where the sentry of the post called `seed` is on their round: {offset, heading}.
static func sentry(seed: float, now_ms: float) -> Dictionary:
	var a := TAU * fposmod(now_ms / ROUND_MS + seed, 1.0)
	return {"offset": Vector2(cos(a) * ROUND.x, sin(a) * ROUND.y), "heading": Vector2(-sin(a) * ROUND.x, cos(a) * ROUND.y).normalized()}

## The middle of each liberated region, in tiles: region id -> Vector2.
static func centres(regions: PackedInt32Array, size: int, liberated: Dictionary) -> Dictionary:
	var sums := {}
	for i in regions.size():
		var id := regions[i]
		if liberated.has(id):
			var s: Vector3 = sums.get(id, Vector3.ZERO)
			sums[id] = s + Vector3(i % size, i / size, 1)
	var out := {}
	for id: int in sums:
		var s: Vector3 = sums[id]
		out[id] = Vector2(s.x / s.z + 0.5, s.y / s.z + 0.5)
	return out

## When the army takes `region` back unless there is fighting there, or -1 when it is not free or the server does not say.
static func held_until(liberations: Array, region: int, now_ms: float) -> float:
	for l: Variant in liberations:
		if l is Dictionary and int(l.get("region", -1)) == region and WireCheck.is_num(l.get("heldUntil")) and float(l["heldUntil"]) > now_ms and l.get("until") == null:
			return float(l["heldUntil"])
	return -1.0

## Within this of being lost, a free region is in danger.
const DANGER_MS := 12 * 3600 * 1000

## {text, danger} about the free region a tile is in, or {}.
static func region_line(liberations: Array, region: int, now_ms: float) -> Dictionary:
	var at := held_until(liberations, region, now_ms)
	if at < 0.0:
		return {}
	var danger := at - now_ms < DANGER_MS
	return {"text": Loc.t("region.danger" if danger else "region.heldFor", {"time": Fmt.duration(at - now_ms)}), "danger": danger}
