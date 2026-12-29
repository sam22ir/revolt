class_name LandRelief
extends RefCounted
## The height of the land, as pure functions of the terrain: hills are one low step, and a mountain climbs from it in terraces, higher
## the deeper you go in. The ground shader draws the rock faces from the same numbers (shaders/map_ground.gdshader), and LandPlan asks here
## where a tree on a terrace shows, or whether a mountain hides it. Nothing here is gameplay.
##
## A place at height h shows LIFT[h] px up the screen from its spot on the grid. Hills are the exception: their tops stay on the grid and
## their low face hangs below, so a base on a hill stands where its tile is. Everything above is measured from there.

## World px each terrace stands above low ground: plain, hill, then a mountain's three.
const LIFT: Array[float] = [0.0, 20.0, 62.0, 104.0, 148.0]
const HILL := 20.0
const TOP := 4
## A tile's height on the screen, in px.
const TILE_H := 48.0

## Per tile, how many terraces the land has there: 1 on low land and at a mountain's foot, up to TOP deep inside. Whole numbers, a little
## less where the mountain's own noise is low, so the terraces' edges wander.
##
## A terrace's rock face shows above the place it stands on, so a mountain may only climb as far as it is deep: its faces then always
## stand on its own tiles, and never hide the open land (or a base, a road, a river) behind it.
static func rise(height: PackedFloat32Array, terrain: PackedInt32Array, size: int, flags: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(size * size)
	out.fill(1.0)
	var front := _depths(terrain, size, flags, 1)
	var back := _depths(terrain, size, flags, -1)
	for i in size * size:
		if front[i] == 0:
			continue
		if _company(terrain, size, i) < 2:
			continue
		var most := mini(front[i], back[i])
		var level := mini(1 + most, TOP)
		# A low part of the mountain stays a step down.
		if level > 2 and height[i] < MapGrid.MOUNTAIN_FROM + 0.018 * (level - 1):
			level -= 1
		out[i] = level
	return out

## How many of a tile's four sides are mountain too: a lone tile would rise like a tree stump, so it stays a rocky place.
static func _company(terrain: PackedInt32Array, size: int, i: int) -> int:
	var n := 0
	var x := i % size
	var y := i / size
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx := x + step.x
		var ny := y + step.y
		if nx < 0 or ny < 0 or nx >= size or ny >= size or terrain[ny * size + nx] == LandPlan.MOUNTAIN:
			n += 1
	return n

## How many mountain tiles deep each tile is, looking down the screen (dir 1) or up it (-1): 0 on low land, 1 on the mountain's edge.
## The desert's edge counts as mountain, the sea as a road. Roads, riverbeds and pools cut through a mountain like low land.
static func _depths(terrain: PackedInt32Array, size: int, flags: PackedByteArray, dir: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size * size)
	for n in size * size:
		var i := size * size - 1 - n if dir > 0 else n
		if terrain[i] != LandPlan.MOUNTAIN or (flags[i] & LandPlan.CLEAR) != 0:
			continue
		var x := i % size
		var y := i / size
		var least := TOP
		var over_road := false
		for step: Vector2i in [Vector2i(dir, 0), Vector2i(0, dir), Vector2i(dir, dir)]:
			var nx := x + step.x
			var ny := y + step.y
			if nx >= size or ny >= size:
				continue
			if nx < 0 or ny < 0:
				# A mountain comes down before it meets the sea.
				over_road = true
				continue
			var j := ny * size + nx
			if dir < 0 and (flags[j] & LandPlan.CLEAR) != 0:
				over_road = true
			least = mini(least, out[j])
		# A terrace right in front of a road or a river would cover it: that row stays at the foot.
		out[i] = 0 if over_road else least + 1
	return out

## Reads the land picture (GroundField.land) the way the shader does, a little coarser.
class Sampler extends RefCounted:
	var _rise := PackedFloat32Array()
	var _side := 0
	var _k := 1.0

	func _init(land: Image, size: int) -> void:
		_side = land.get_width()
		_k = float(_side) / size
		var small: Image = land.duplicate()
		small.convert(Image.FORMAT_RGBAF)
		var data := small.get_data().to_float32_array()
		_rise.resize(_side * _side)
		for i in _side * _side:
			_rise[i] = data[i * 4 + 1]

	## The terrace at a tile point: 1 (low land and hills) to TOP.
	func level(t: Vector2) -> int:
		var x := clampi(int(t.x * _k), 0, _side - 1)
		var y := clampi(int(t.y * _k), 0, _side - 1)
		return clampi(roundi(_rise[y * _side + x]), 1, TOP)

	## The terrace at `t` when it is the same all round, `margin` tiles away; 0 near an edge.
	func flat_level(t: Vector2, margin: float) -> int:
		var own := level(t)
		for o: Vector2 in [Vector2(margin, 0), Vector2(-margin, 0), Vector2(0, margin), Vector2(0, -margin)]:
			if level(t + o) != own:
				return 0
		return own

	## Whether something standing at `t` on terrace `own` can be seen: no higher terrace down the screen covers its spot.
	func seen(t: Vector2, own: int) -> bool:
		var z := LIFT[TOP]
		while z > LIFT[own] + 1.0:
			var d := (z - LIFT[own]) / TILE_H
			if LIFT[level(t + Vector2(d, d))] >= z:
				return false
			z -= 11.0
		return true
