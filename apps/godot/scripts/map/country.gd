class_name Country
extends RefCounted
## The map's regions as places with names: the 36 cells of the map stand for Algeria's own regions, laid out as the country lies (the sea
## along the upper edges, the desert along the lower ones). Names are locale keys of the background, `region.r<id>`; a background without
## them has nameless regions.

## A region's name, or "".
static func name_of(id: int) -> String:
	if id < 0:
		return ""
	var key := "region.r%d" % id
	var text := Loc.t(key)
	return "" if text == key else text

## The point each region grew from (MapMath.region_site), in tiles, by id: near its middle, and what the far view draws the borders from.
static func sites(seed: int, size: int, cell: int) -> PackedVector2Array:
	var n := ceili(float(size) / cell)
	var out := PackedVector2Array()
	for id in n * n:
		var s := MapMath.region_site(seed, id, size, cell)
		out.append(Vector2(s[0], s[1]))
	return out

## The middle of every region, in tiles, by id.
static func centres(regions: PackedInt32Array, size: int, count: int) -> PackedVector2Array:
	var sums := PackedVector2Array()
	var tiles := PackedInt32Array()
	sums.resize(count)
	tiles.resize(count)
	for i in regions.size():
		var id := regions[i]
		if id >= 0 and id < count:
			sums[id] += Vector2(i % size, i / size)
			tiles[id] += 1
	for id in count:
		sums[id] = sums[id] / maxi(tiles[id], 1) + Vector2(0.5, 0.5)
	return sums
