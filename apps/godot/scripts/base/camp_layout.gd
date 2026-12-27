class_name CampLayout
extends RefCounted
## The base screen's geometry: where the buildings' names go, where people walk, and how the camp fits the screen. Coordinates are
## world units on a 768 x 1376 grid, half the painting px the Blender models use (CampArt has the pictures and tap outlines).
## Vietnam uses the Algerian camp until it has its own (GDD §11, M6).

const WORLD := Vector2(768.0, 1376.0)
## The modern base is a wide walled town on flat ground (tools/town), 880 x 660 world units.
const WORLD_MODERN := Vector2(880.0, 660.0)
## Farthest first, so the nearer one is drawn over it.
const BUILDINGS: Array[String] = ["hq", "watchtower", "barracks", "armory", "academy", "hero_hall", "treasury", "farm", "infirmary"]
## The modern camp adds the well and the oil depot.
## Farthest first (by the foot of each one's picture in the town), so a nearer building is drawn over the one behind it.
const MODERN_BUILDINGS: Array[String] = ["hero_hall", "watchtower", "armory", "academy", "barracks", "hq", "infirmary", "treasury", "farm", "oil_depot", "well"]

## The buildings the camp shows in the current era.
static func buildings() -> Array[String]:
	return MODERN_BUILDINGS if CampArt.modern else BUILDINGS

## How far the camp can be zoomed in from the fit that covers the screen; past it the pictures would blur.
const MAX_ZOOM := 2.2
## The town picture is 3 px per world unit everywhere (ground and buildings), the same sharpness as the liberation camp.
const MAX_ZOOM_MODERN := 2.2

## The size of the picture the camp is drawn on, in the current era.
static func world() -> Vector2:
	return WORLD_MODERN if CampArt.modern else WORLD

static func max_zoom() -> float:
	return MAX_ZOOM_MODERN if CampArt.modern else MAX_ZOOM
## The empty plot of a building at level 0 (art/camp/still/plot.webp, 534 x 354 px, the "plot" still of camp_still.py): the picture is
## PLOT_WIDTH_OF_FOOT foot spans wide, its height is PLOT_ASPECT of its width, and its ground centre sits at PLOT_CENTRE_AT of it.
const PLOT_WIDTH_OF_FOOT := 1.6
const PLOT_ASPECT := 236.0 / 356.0
const PLOT_CENTRE_AT := Vector2(0.5, 0.57)
## The HQ at level 0 is the plain house (art/guide/hq_house.webp): its footprint sits this far from the building's point.
const HOUSE_NUDGE := Vector2(70, 40)
## A name goes this far below the building's front corner.
const LABEL_DROP := 14.0

## Where the people walk, along the painted road and yards and clear of every building's outline.
const ROUTES := {
	# Over the timber bridge, round the bend by the hero hall and down the causeway to the farm.
	"road": [Vector2(768, 544), Vector2(700, 577), Vector2(600, 629), Vector2(540, 655), Vector2(500, 680), Vector2(400, 726), Vector2(305, 772), Vector2(235, 813), Vector2(200, 862), Vector2(231, 914), Vector2(280, 955), Vector2(335, 986), Vector2(362, 1000)],
	"yard": [Vector2(396, 470), Vector2(400, 520), Vector2(325, 578), Vector2(215, 545)],
	# Out of the gallery, bending west of the academy, which stands in the yard's middle.
	"cave": [Vector2(380, 438), Vector2(396, 462), Vector2(405, 505), Vector2(385, 565)],
}

## The people and animals on the ground. A walker goes back and forth along its route, starting `start` world units along it, at
## `speed` world units a second.
const WALKERS := [
	{"kind": "mule", "route": "road", "speed": 13.0, "start": 0.0},
	{"kind": "pack", "route": "road", "speed": 13.0, "start": 40.0},
	{"kind": "crate", "route": "road", "speed": 15.0, "start": 620.0},
	{"kind": "pack", "route": "yard", "speed": 11.0, "start": 0.0},
	{"kind": "crate", "route": "cave", "speed": 12.0, "start": 40.0},
]
## Standing figures face a direction (CampLife.WAYS).
const STANDING := [
	{"kind": "guard", "at": Vector2(199, 238), "dir": 6},
	{"kind": "guard", "at": Vector2(668, 290), "dir": 5},
	{"kind": "farmer", "at": Vector2(600, 1112), "dir": 1},
]

## What the camp shows of the player's game (CampCast, docs/camp-life-plan.md). Spots are world units on open ground, clear of
## every building's outline and the walkers' routes.
## Fighters drilling in the barracks yard while troops train, facing the barracks, to the right of its name plate.
const DRILL := [Vector2(330, 575), Vector2(362, 583), Vector2(394, 591)]
const DRILL_DIR := 3
## The wounded rest beside the infirmary, clear of its name plate: one figure per this many wounded, up to the spots there are.
const WOUNDED := [Vector2(322, 1106), Vector2(346, 1116), Vector2(300, 1096)]
const WOUNDED_PER_FIGURE := 10
## Where a full or nearly full producer piles its stock, by resource, clear of the name plates.
const PILES := {"food": Vector2(505, 1070), "materiel": Vector2(686, 497), "funds": Vector2(700, 905)}
## Food below this share of its cap: the farm's chimney goes cold and the farmer leaves.
const FOOD_LOW := 0.15
## The way out of the camp, from the bend below the hero hall to the top of the road; a march walks it out after it leaves
## and in again before it is back, at COLUMN_SPEED world units a second, its people COLUMN_GAP apart.
const WAY_OUT := [Vector2(200, 862), Vector2(235, 813), Vector2(305, 772), Vector2(400, 726), Vector2(500, 680), Vector2(540, 655), Vector2(600, 629), Vector2(700, 577), Vector2(768, 544)]
const COLUMN_SPEED := 18.0
const COLUMN_GAP := 22.0
const COLUMN_OUT: Array[String] = ["pack", "pack", "mule"]
const COLUMN_IN: Array[String] = ["mule", "crate", "mule"]
## Tents go up as the HQ grows, one at each level here, with someone sitting by each.
const TENTS := [
	{"hq": 2, "at": Vector2(110, 910)},
	{"hq": 4, "at": Vector2(645, 1210)},
	{"hq": 6, "at": Vector2(165, 1265)},
	{"hq": 8, "at": Vector2(600, 290)},
]
const BY_TENT := Vector2(24, 10)
## Support brings up to FIRE_PEOPLE more round the cooking fire, sitting FIRE_RADIUS from it.
const FIRE := Vector2(580, 1070)
const FIRE_PEOPLE := 3
const FIRE_RADIUS := 24.0
## Two workers stand in front of the building being upgraded, WORKER_ALONG of the way in from its side corners (the name plate
## hangs under the front corner): WORKER_DROP below its outline, looked for in steps of WORKER_STEP.
const WORKER_ALONG := 0.2
const WORKER_DROP := 4.0
const WORKER_STEP := 4.0
## At most this many people and props on top of the walkers and the standing ones, so a phone stays fast.
const MAX_CAST := 30

## The building whose outline holds `world`, or "" for empty ground. `looks` is the look each building shows (none: the first).
## A building at level 0 (`levels`, none: all built) is tapped on its plot (unbuilt_outline), not on its walls.
static func building_at(world: Vector2, looks: Dictionary = {}, levels: Dictionary = {}) -> String:
	# The nearest (drawn last) wins where outlines overlap.
	var ids := buildings()
	for i in range(ids.size() - 1, -1, -1):
		var id: String = ids[i]
		var outline := CampArt.outline(id, int(looks.get(id, 1))) if built(levels, id) else unbuilt_outline(id)
		if Geometry2D.is_point_in_polygon(world, outline):
			return id
	return ""

## Whether the building is built (level 1 and up). A building missing from `levels` is built, as the base screen shows it.
static func built(levels: Dictionary, id: String) -> bool:
	return int(levels.get(id, 1)) >= 1

## What a building at level 0 shows: the HQ is the plain house (the same house the guided opening turned into the command post),
## every other building an empty plot.
static func unbuilt_picture(id: String) -> String:
	return "house" if id == "hq" else "plot"

## The top middle of the building's name plate.
static func label_at(id: String, look: int) -> Vector2:
	var base := CampArt.base(id, look)
	return Vector2((base[0].x + base[2].x) * 0.5, minf(base[1].y + LABEL_DROP, world().y))

## A point on the building's walls: the middle of its outline.
static func point_of(id: String, look: int) -> Vector2:
	var sum := Vector2.ZERO
	var outline := CampArt.outline(id, look)
	for p in outline:
		sum += p
	return sum / outline.size()

## How the camp sits on a `view` px screen with `top` px of HUD above and `nav` px of nav bar below: it always covers the
## whole space between them, so the scale is the larger of fitting the width and fitting that height.
## `zoom_by` is how far the player zoomed in from that. {zoom, low, high, start}: `low` and `high` bound the layer offset when
## panning, `start` is the offset to open at (the top of the camp under the HUD, centred across).
static func fit(view: Vector2, top: float, nav: float, zoom_by: float = 1.0) -> Dictionary:
	var zoom := maxf(view.x / world().x, (view.y - top - nav) / world().y) * zoom_by
	var size := world() * zoom
	var low := Vector2(view.x - size.x, view.y - nav - size.y)
	var high := Vector2(0.0, top)
	return {"zoom": zoom, "low": low, "high": high, "start": Vector2((low.x + high.x) * 0.5, high.y)}

## The layer offset that puts the middle of `points` (world units) in the middle of the part of the view that stays clear: `top` px of
## HUD above it and `covered` px (the nav bar, a card) below it. `fit` is a fit() result; the offset stays inside its limits.
static func offset_to_centre(points: PackedVector2Array, fit_: Dictionary, view: Vector2, top: float, covered: float) -> Vector2:
	if points.is_empty():
		return Vector2.INF
	var low := points[0]
	var high := points[0]
	for p in points:
		low = low.min(p)
		high = high.max(p)
	var want := Vector2(view.x * 0.5, top + (view.y - top - covered) * 0.5)
	return (want - (low + high) * 0.5 * float(fit_["zoom"])).clamp(fit_["low"], fit_["high"])

## Whether every one of `points` (world units) shows inside the clear part of the view (see offset_to_centre), `margin` px in from its edges,
## with the layer at `offset`.
static func all_in_view(points: PackedVector2Array, offset: Vector2, zoom: float, view: Vector2, top: float, covered: float, margin: float) -> bool:
	var clear := Rect2(Vector2(margin, top + margin), Vector2(view.x - margin * 2.0, view.y - top - covered - margin * 2.0))
	for p in points:
		if not clear.has_point(offset + p * zoom):
			return false
	return true

## The layer offset that keeps the point under `about` in place when the scale goes from `from` to `to`.
static func zoomed(offset: Vector2, from: float, to: float, about: Vector2) -> Vector2:
	return about - (about - offset) * (to / from)

## The foot of a building (its base line's three corners and the fourth, back one): where an unbuilt building is laid out.
static func foot(id: String) -> PackedVector2Array:
	var base := CampArt.base(id, 1)
	return PackedVector2Array([base[0], base[1], base[2], base[0] + base[2] - base[1]])

## The middle of a building's foot: the centre of its plot.
static func plot_centre(id: String) -> Vector2:
	var base := CampArt.base(id, 1)
	return (base[0] + base[2]) * 0.5

## The empty plot's picture rect, in world units.
static func plot_rect(id: String) -> Rect2:
	var base := CampArt.base(id, 1)
	var width := (base[2].x - base[0].x) * PLOT_WIDTH_OF_FOOT
	var size := Vector2(width, width * PLOT_ASPECT)
	return Rect2(plot_centre(id) - size * PLOT_CENTRE_AT, size)

## The point the HQ house's footprint centres on, in world units.
static func house_point(id: String) -> Vector2:
	return point_of(id, 1) + HOUSE_NUDGE

## The tap area of a building at level 0: its plot's foot, or for the HQ its house's footprint (the house picture's rect).
static func unbuilt_outline(id: String) -> PackedVector2Array:
	if unbuilt_picture(id) == "house":
		var r := GuideArt.piece_rect("hq_house", house_point(id))
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	return foot(id)

