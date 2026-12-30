class_name MapPicture
extends RefCounted
## A small painting of the whole land for the minimap, one px a tile: woods, fields, sand, mountains lit from one side, rivers and roads.
## Pure: read from the same fields as the big map (LandPlan.Ground).

const SAND := Color("d8b47e")
const STEPPE := Color("c3ad62")
const MEADOW := Color("9cad57")
const HILL := Color("b09a56")
const WOOD := Color("5f7d3c")
const ROCK := Color("a5724e")
const PEAK := Color("e0c7a0")
const WATER := Color("4a93a0")
const LAGOON := Color("58b7b3")
const ROAD := Color("ecd6a8")

static func of(g: LandPlan.Ground) -> Image:
	var size := g.size
	var bytes := PackedByteArray()
	bytes.resize(size * size * 3)
	for y in size:
		for x in size:
			var c := colour_at(g, x, y)
			var i := (y * size + x) * 3
			bytes[i] = c.r8
			bytes[i + 1] = c.g8
			bytes[i + 2] = c.b8
	return Image.create_from_data(size, size, false, Image.FORMAT_RGB8, bytes)

static func colour_at(g: LandPlan.Ground, x: int, y: int) -> Color:
	var i := y * g.size + x
	var land := g.land_of(i)
	var f: int = g.flags[i]
	if (f & Geography.GEO_LAGOON) != 0:
		return LAGOON
	if (f & (Geography.GEO_WADI | Geography.GEO_OASIS)) != 0:
		return WATER
	if (f & Geography.GEO_ROAD) != 0:
		return ROAD
	match g.terrain[i]:
		LandPlan.FOREST:
			return LandLook.tone(land, "wood", WOOD)
		LandPlan.MOUNTAIN:
			# Lit where the land behind is lower, in shade where the land in front is.
			var lit := 0
			for step: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1)]:
				lit += 1 if g.terrain_at(x + step.x, y + step.y) != LandPlan.MOUNTAIN else 0
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				lit -= 1 if g.terrain_at(x + step.x, y + step.y) != LandPlan.MOUNTAIN else 0
			var rock := LandLook.tone(land, "rock", ROCK)
			return rock.lerp(LandLook.tone(land, "peak", PEAK), 0.45 + 0.35 * signi(lit)) if lit >= 0 else rock.darkened(0.22)
	var green := g.fertility[i]
	var c := LandLook.tone(land, "sand", SAND).lerp(LandLook.tone(land, "steppe", STEPPE), smoothstep(0.30, 0.50, green)).lerp(LandLook.tone(land, "meadow", MEADOW), smoothstep(0.52, 0.68, green))
	return c.lerp(LandLook.tone(land, "hill", HILL), 0.45) if g.terrain[i] == LandPlan.HILLS else c
