class_name MarchColumn
extends RefCounted
## Who walks in a march column on the world map, and how each one is drawn. Pure: no nodes, no time.
## The colonial era keeps its porters and mules (MarchMarkers.column_for). The modern era shows the troops a march carries: snipers
## and infantry walk, and a tank and the logistics truck roll (one picture each, row 0 of the sheet). An enemy column in the modern
## era is tinted ash-red, as its buildings are (the Ash Legion). The sheets are rendered by tools/blender/modern_march.py.

## The modern column's kinds, and the sheets they read from art/camp_modern/life/.
const MODERN_KINDS: Array[String] = ["infantry", "sniper", "tank", "truck"]
const VEHICLES: Array[String] = ["tank", "truck"]
## How big each kind is drawn against the infantry. Each sheet is framed to fit its kind (tools/blender/modern_march.py), so this sets
## the size on the map, not the proportion inside the picture.
const SIZE := {"infantry": 1.5, "sniper": 1.5, "tank": 2.2, "truck": 2.6}
## The ash-red wash on an enemy column (the figures are multiplied by it).
const ASH_RED := Color(1.0, 0.5, 0.44)
## Walkers in a modern column, most a column can hold, and where each walks (in disc widths, as MarchMarkers' COLUMN lists).
const MAX_WALKERS := 4
const WALK_OFFSETS := {2: [-0.32, 0.42], 3: [-0.95, -0.32, 0.42], 4: [-0.95, -0.32, 0.42, 1.05]}
## The tank leads the column and the truck trails it, in disc widths.
const TANK_OFFSET := -1.6
const TRUCK_OFFSET := 2.0

## The walkers and vehicles of a column, as [kind, offset] pairs, in the order they are drawn. `troops` is the march's troops by
## id (empty when the client does not know them: then the column is infantry). `figures` is the colonial count (MarchMarkers).
static func walkers(troops: Dictionary, figures: int, modern: bool) -> Array:
	if not modern:
		return MarchMarkers.column_for(figures)
	var snipers := int(troops.get("sniper", 0))
	var infantry := int(troops.get("infantry", 0))
	var n := clampi(figures, 2, MAX_WALKERS)
	var out: Array = []
	var offsets: Array = WALK_OFFSETS[n]
	for i in n:
		# Snipers and infantry alternate when there are both; otherwise the one there is.
		var kind := "infantry"
		if snipers > 0 and (infantry == 0 or i % 2 == 1):
			kind = "sniper"
		out.append([kind, offsets[i]])
	if int(troops.get("tank", 0)) > 0:
		out.push_front(["tank", TANK_OFFSET])
	if int(troops.get("truck", 0)) > 0:
		out.append(["truck", TRUCK_OFFSET])
	return out

## How big a kind is drawn, against the infantry's square.
static func size_of(kind: String) -> float:
	return float(SIZE.get(kind, 1.0))

## Vehicles have one row of directions; the walking kinds have one per step.
static func frame_for(kind: String, walk_frame: int) -> int:
	return 0 if VEHICLES.has(kind) else walk_frame

## The colour a column is drawn in: an enemy's in the modern era is ash-red, anything else keeps its colours.
static func tint(mine: bool, modern: bool) -> Color:
	return ASH_RED if modern and not mine else Color.WHITE

## The way (0 to 7) a column faces for its heading on the screen, the same sheet row a walker takes (CampLife.way).
static func way_for(heading: Vector2) -> int:
	return CampLife.way(heading)
