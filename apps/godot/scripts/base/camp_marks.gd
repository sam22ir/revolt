class_name CampMarks
extends RefCounted
## What waits for the player in the camp, shown by the camp itself (docs/design/design-system.md, "The camp is the menu"): Rabah stands on the road
## with a letter when a battle report has come, the fighters just trained stand in line, Zohra calls when someone wounded could be treated, and
## the old radio by the fire hums when there is news. Each has a small paper tag over it, and a tap on either goes there. Pure.

const RADIO := Vector2(652, 1064)
const RADIO_SIZE := 46.0
## Where Rabah waits with a letter: the middle of the road, below the command post.
const LETTER := Vector2(500, 684)
const LINE: Array[Vector2] = [Vector2(300, 566), Vector2(330, 575), Vector2(362, 583), Vector2(394, 591), Vector2(426, 599)]
const TAG := 17.0
const ABOVE := 64.0

## [{"what" ("letter", "recruits", "care" or "radio"), "icon", "at" (the tag's middle)}] for a CampSummary.
static func list(summary: Dictionary, now_ms: int) -> Array:
	var out: Array = []
	if not summary.get("people", false):
		return out
	var bob := 3.0 * sin(now_ms / 300.0)
	if int(summary.get("letters", 0)) > 0:
		out.append(_tag("letter", "reports", LETTER, ABOVE + bob))
	if int(summary.get("recruits", 0)) > 0:
		out.append(_tag("recruits", "train", LINE[2], ABOVE + bob))
	if summary.get("care", false) and CampPeople.lives_here("zohra", summary):
		out.append(_tag("care", "wounded", CampPeople.ZOHRA, ABOVE + bob))
	return out

static func _tag(what: String, icon: String, at: Vector2, above: float) -> Dictionary:
	return {"what": what, "icon": icon, "at": at - Vector2(0.0, above)}

## The new fighters in line, waiting to be sent: as many as five of them.
static func recruits(summary: Dictionary, now_ms: int) -> Array:
	var out: Array = []
	var many := clampi(ceili(float(summary.get("recruits", 0)) / 4.0), 0, LINE.size())
	for i in many:
		var f := CampLife.still_figure("guard", LINE[i], CampLayout.DRILL_DIR, now_ms, i * 4)
		f["id"] = "recruit%d" % i
		out.append(f)
	return out

## What was tapped at `world`: a tag, someone in the line, the radio, or a full pile ("pile:food"); "" for none of them.
static func hit(summary: Dictionary, now_ms: int, world: Vector2) -> String:
	if not summary.get("people", false):
		return ""
	for m: Dictionary in list(summary, now_ms):
		if world.distance_to(m["at"]) < TAG * 1.9:
			return m["what"]
	if int(summary.get("letters", 0)) > 0 and Rect2(LETTER - Vector2(26, 62), Vector2(52, 74)).has_point(world):
		return "letter"
	for f: Dictionary in recruits(summary, now_ms):
		if Rect2(f["at"] - Vector2(18, 56), Vector2(36, 66)).has_point(world):
			return "recruits"
	if Rect2(RADIO - Vector2.ONE * RADIO_SIZE * 0.62, Vector2.ONE * RADIO_SIZE * 1.24).has_point(world):
		return "radio"
	for id: String in summary.get("piles", {}):
		if CampLayout.PILES.has(id) and Rect2(CampLayout.PILES[id] - Vector2(34, 44), Vector2(68, 58)).has_point(world):
			return "pile:" + id
	return ""
