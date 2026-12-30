class_name LandField
extends RefCounted
## Where the lands of the map meet (LandLook) and where Cimarela's lagoon lies, as the small picture the ground shader reads: r how much of a
## place is Lanrei, g how much Cimarela (the rest is Tamoura), softened over a few tiles so the shader can fray the border; b how far inside
## the lagoon it is, 0.5 on its shore.

## The tiles that b covers on either side of the shore.
const SHORE := 8.0

## {"image", "lanrei", "cimarela" (shares per tile)}.
static func build(size: int, lands: PackedByteArray, lagoon: Array) -> Dictionary:
	var bytes := PackedByteArray()
	bytes.resize(size * size * 2)
	for i in lands.size():
		bytes[i * 2] = 255 if lands[i] == 1 else 0
		bytes[i * 2 + 1] = 255 if lands[i] == 2 else 0
	var soft := Image.create_from_data(size, size, false, Image.FORMAT_RG8, bytes)
	if size >= LandLook.WHOLE:
		soft.shrink_x2()
		soft.shrink_x2()
		soft.resize(size, size, Image.INTERPOLATE_CUBIC)
	var shares := soft.get_data()
	var dry := islets(size, lagoon)
	var inside := shore(size, lagoon.filter(func(t: Vector2i) -> bool: return not dry.has(t.y * size + t.x)))
	var lanrei := PackedFloat32Array()
	var cimarela := PackedFloat32Array()
	lanrei.resize(size * size)
	cimarela.resize(size * size)
	var out := PackedByteArray()
	out.resize(size * size * 3)
	for i in size * size:
		out[i * 3] = shares[i * 2]
		out[i * 3 + 1] = shares[i * 2 + 1]
		out[i * 3 + 2] = roundi(clampf(0.5 + inside[i] / (2.0 * SHORE), 0.0, 1.0) * 255.0)
		lanrei[i] = shares[i * 2] / 255.0
		cimarela[i] = shares[i * 2 + 1] / 255.0
	return {"image": Image.create_from_data(size, size, false, Image.FORMAT_RGB8, out), "lanrei": lanrei, "cimarela": cimarela}

## The islets of the lagoon: a few low mounds of sand with palms, well away from the shore. Only the picture knows them; for the game they are water.
## {tile index: true}.
static func islets(size: int, lagoon: Array) -> Dictionary:
	var wet := {}
	for t: Vector2i in lagoon:
		wet[t] = true
	var out := {}
	var middles: Array[Vector2i] = []
	for t: Vector2i in lagoon:
		if GroundMath.hash01(t.x, t.y, 611) > 0.05 or middles.any(func(m: Vector2i) -> bool: return Vector2(m).distance_to(t) < 7.0):
			continue
		var clear := true
		for step: Vector2i in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5), Vector2i(3, 3), Vector2i(-3, 3), Vector2i(3, -3), Vector2i(-3, -3)]:
			clear = clear and wet.has(t + step)
		if not clear:
			continue
		middles.append(t)
		var wide := 1 + int(GroundMath.hash01(t.x, t.y, 612) * 2.0)
		for y in 2:
			for x in wide + 1:
				out[(t.y + y) * size + t.x + x] = true
	return out

## How many tiles inside the lagoon each tile's middle is; below zero outside it, and no more than SHORE either way.
static func shore(size: int, lagoon: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(size * size)
	out.fill(-SHORE)
	var wet := PackedByteArray()
	wet.resize(size * size)
	for t: Vector2i in lagoon:
		wet[t.y * size + t.x] = 1
	# Every tile beside one of the other kind tells the tiles round it how near the shore is.
	var reach := ceili(SHORE)
	for t: Vector2i in lagoon:
		out[t.y * size + t.x] = SHORE
	for t: Vector2i in lagoon:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := t + step
			if n.x < 0 or n.y < 0 or n.x >= size or n.y >= size or wet[n.y * size + n.x] == 1:
				continue
			# The shore runs between them.
			var edge := (Vector2(t) + Vector2(n)) * 0.5
			for y in range(maxi(t.y - reach, 0), mini(t.y + reach + 1, size)):
				for x in range(maxi(t.x - reach, 0), mini(t.x + reach + 1, size)):
					var i := y * size + x
					var d := edge.distance_to(Vector2(x, y))
					if wet[i] == 1:
						out[i] = minf(out[i], d)
					else:
						out[i] = maxf(out[i], -d)
	return out
