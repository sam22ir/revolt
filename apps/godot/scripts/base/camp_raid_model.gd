class_name CampRaidModel
extends RefCounted
## The first raid in the live 3D camp (docs/camp-3d-plan.md, phase 3c): which figure does what at each beat of the picture, and
## which yard the raid clears. Pure: no nodes. The beats themselves are GuideRaidModel's (the server's battle); this only maps them
## to figures and actions, and caps nothing the server decided.

const RAIDER := FigureModel.RAIDER
const DEFENDER := FigureModel.INFANTRY
## Metres the raid area reaches past its outermost point (the entries, the stops, the home troops and the wall): the camp's people
## and soldiers inside it step aside for the whole raid.
const AREA_MARGIN_M := 4.0
## Seconds the view's height in metres while the raid plays (the default is 60 m).
const RAID_SIZE := 40.0
## Seconds the camera takes to ease to the wall at the start, and back at the end.
const EASE_S := 0.8
## Seconds a fallen figure lies on the ground before it goes (a lost one sinks, a wounded one gets up).
const LIE_S := 1.5
## Metres a lost figure sinks into the ground, and the seconds it takes.
const SINK_M := 1.2
const SINK_S := 1.0
## The clip a defender falls with; a wounded one gets up by playing it backwards.
const FALL_ACTION := "fall"
## Seconds an attack pose holds before the figure stands again.
const STRIKE_S := 0.6
## Seconds after the outcome before the raid's figures leave and the camp's people come back.
const AFTERMATH_S := 6.0
## Metres a defender falls back from the wall when the wall does not hold.
const RETREAT_M := 6.0
## Metres a wounded defender walks toward the barracks once it is up, and the seconds that takes.
const WOUNDED_WALK_M := 10.0
const WOUNDED_WALK_S := 4.0

## The action of a figure at a beat of the picture (GuideRaidModel.beats kinds). "" for a beat that takes no action of its own.
static func beat_action(kind: String, role: String) -> String:
	match kind:
		"enemy_walks":
			return "run" if role == RAIDER else ""
		"enemy_falls", "home_falls":
			return FALL_ACTION
		"holds", "breaks":
			return "cheer" if role == RAIDER and kind == "breaks" else ""
	return ""

## The role of the figure that strikes at a beat: a defender strikes when a raider falls, a raider when a home soldier falls.
static func strike_role(kind: String) -> String:
	match kind:
		"enemy_falls":
			return DEFENDER
		"home_falls":
			return RAIDER
	return ""

## The action each figure plays once the outcome is known: the defenders cheer when the wall held and fall back when it did not;
## the raiders retreat when the wall held and cheer when it did not.
static func outcome_action(held: bool, role: String) -> String:
	if role == DEFENDER:
		return "cheer" if held else "run"
	return "run" if held else "cheer"

## Whether the `order`-th home soldier to fall (0-based, in the fight's order) is lost rather than wounded: the lost are spread
## evenly through the falls, so their share matches the server's (`lostShare` of the killed are lost, the rest wounded).
static func lost_fallen(order: int, share: float) -> bool:
	return floori(float(order + 1) * share) > floori(float(order) * share)

## Where a wounded defender walks once it is up: WOUNDED_WALK_M toward the barracks from where it stands (or to them, when nearer).
static func wounded_target(at: Vector3, barracks: Vector3) -> Vector3:
	var to := Vector2(barracks.x - at.x, barracks.z - at.z)
	var step := minf(WOUNDED_WALK_M, to.length())
	if to.length_squared() <= 1e-8 or step <= 0.0:
		return at
	var d := to.normalized() * step
	return Vector3(at.x + d.x, at.y, at.z + d.y)

## The yard the raid clears: the box round every point of the raid (metres, x and z), grown by AREA_MARGIN_M on each side.
static func raid_area(points: Array[Vector2]) -> Rect2:
	if points.is_empty():
		return Rect2()
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var margin := Vector2(AREA_MARGIN_M, AREA_MARGIN_M)
	return Rect2(lo - margin, (hi - lo) + margin * 2.0)

## Whether a point (metres, x and z) is inside the raid's yard (an empty area clears nothing).
static func in_raid_area(at: Vector2, area: Rect2) -> bool:
	return area.size != Vector2.ZERO and area.has_point(at)

## The index of a point of a ring of `count` points for figure `index` (the ring is reused when there are more figures).
static func ring_index(index: int, count: int) -> int:
	return 0 if count <= 0 else posmod(index, count)

## The first standing figure at or after `start` (wrapping round), or -1 when none stands. `fallen[i]` is true for a figure down.
static func standing_index(fallen: Array, start: int) -> int:
	var n := fallen.size()
	for k in n:
		var i := posmod(start + k, n) if n > 0 else 0
		if n > 0 and not bool(fallen[i]):
			return i
	return -1
