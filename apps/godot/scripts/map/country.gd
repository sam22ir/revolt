class_name Country
extends RefCounted
## The map's regions as places with names: the 36 cells of the map are the regions of three invented countries (LandLook). Names are
## locale keys of the land a region belongs to, `region.r<id>`.

## A region's name, or "".
static func name_of(id: int) -> String:
	if id < 0:
		return ""
	var key := "region.r%d" % id
	var text := Loc.t(key, {}, LandLook.of_region(id))
	return "" if text == key else text

## A region with the land it belongs to: "Crab Bay, Cimarela".
static func place_of(id: int) -> String:
	var name := name_of(id)
	return name if name == "" else Loc.t("world.place", {"region": name, "land": LandLook.title(LandLook.of_region(id))})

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
