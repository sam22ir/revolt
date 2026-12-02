class_name CampRaidModel
extends RefCounted
## The first raid in the live 3D camp (docs/camp-3d-plan.md, phase 3c): which figure does what at each beat of the picture, and
## which yard the raid clears. Pure: no nodes. The beats themselves are GuideRaidModel's (the server's battle); this only maps them
## to figures and actions, and caps nothing the server decided.

const RAIDER := FigureModel.RAIDER
const DEFENDER := FigureModel.INFANTRY
## Metres from the wall within which the camp's people step aside while the raid plays.
const CLEAR_RADIUS := 9.0
## Seconds the camera takes to ease to the wall at the start, and back at the end.
const EASE_S := 0.8
## The view's height in metres while the raid plays (the default is 60 m).
const RAID_SIZE := 40.0
## Seconds a raider takes to tip over when it falls.
const FALL_S := 0.5
## Seconds an attack pose holds before the figure stands again.
const STRIKE_S := 0.6
## Seconds after the outcome before the raid's figures leave and the camp's people come back.
const AFTERMATH_S := 6.0
## Metres a defender falls back from the wall when the wall does not hold.
const RETREAT_M := 6.0

## The action of a figure at a beat of the picture (GuideRaidModel.beats kinds). "" for a beat that takes no action of its own.
static func beat_action(kind: String, role: String) -> String:
	match kind:
		"enemy_walks":
			return "run" if role == RAIDER else ""
		"enemy_falls", "home_falls":
			return "fall"
		"holds", "breaks":
			return "cheer" if role == RAIDER and kind == "breaks" else ""
	return ""

## The action of the figure that strikes at a beat: a defender strikes when a raider falls, a raider when a home soldier falls.
static func strike_role(kind: String) -> String:
	match kind:
		"enemy_falls":
			return DEFENDER
		"home_falls":
			return RAIDER
	return ""

## The pose a figure holds while it falls, before any tipping. The raiders' fall clip (raider.glb) sinks the hips without tipping
## them, so a raider stands its idle pose and tips over at its feet (CampRaidView._topple); the defenders' clip lies down by itself.
static func fall_pose(role: String) -> String:
	return "idle" if role == RAIDER else "fall"

## The action each figure plays once the outcome is known: the defenders cheer when the wall held and fall back when it did not;
## the raiders retreat when the wall held and cheer when it did not.
static func outcome_action(held: bool, role: String) -> String:
	if role == DEFENDER:
		return "cheer" if held else "run"
	return "run" if held else "cheer"

## Whether a point (metres, x and z) is within the clearing radius of the wall point (metres, x and z).
static func near_wall(at: Vector2, wall: Vector2) -> bool:
	return at.distance_to(wall) <= CLEAR_RADIUS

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
