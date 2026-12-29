class_name CampPeople
extends RefCounted
## The five who live in the camp, by name, and the village round them. Invented, not historical (GDD section 6): Yamina cooks, Kaddour knows the
## mountain and brings the story, Zohra nurses, Rabah runs with the letters, Salah builds. Where each one is follows the time of day and what the
## player is doing; what they say, too. Pure: a CampSummary with `people` set and the time go in, figures and line names come out.

const IDS: Array[String] = ["yamina", "kaddour", "zohra", "rabah", "salah"]
## The building that brings each one to the camp: they come once it stands.
const COMES_WITH := {"yamina": "farm", "kaddour": "hq", "zohra": "infirmary", "rabah": "hero_hall", "salah": "hq"}

const YAMINA := Vector2(538, 1090)
const ZOHRA := Vector2(368, 1104)
const SALAH := Vector2(80, 876)
const KADDOUR := Vector2(424, 480)
const KADDOUR_NIGHT := Vector2(600, 1098)
## Kaddour comes out of the gallery to here when he has news.
const MEETING: Array[Vector2] = [Vector2(384, 440), Vector2(398, 470), Vector2(420, 520)]
const MEETING_SPEED := 14.0
## Rabah runs the road from the pass to the hero hall and down to the farm, and stops at each end.
const RUN: Array[Vector2] = [Vector2(768, 544), Vector2(700, 577), Vector2(600, 629), Vector2(540, 655), Vector2(500, 680), Vector2(400, 726), Vector2(305, 772), Vector2(235, 813), Vector2(200, 862)]
const RUN_SPEED := 34.0
const RUN_REST_S := 14.0
## The village: women who carry water up from the well, children about the hall's terrace.
const WATER_WAY: Array[Vector2] = [Vector2(300, 1068), Vector2(314, 1044), Vector2(332, 1018), Vector2(350, 1002), Vector2(335, 986), Vector2(280, 955), Vector2(231, 914), Vector2(196, 872)]
const CHILD_WAY: Array[Vector2] = [Vector2(36, 842), Vector2(96, 836), Vector2(172, 852)]
const CHILD_TWO: Array[Vector2] = [Vector2(24, 818), Vector2(74, 824), Vector2(150, 846), Vector2(200, 880)]
## In the evening, more people sit round the fire for tea.
const TEA: Array[Vector2] = [Vector2(570, 1096), Vector2(612, 1060)]
## Those who welcome a column at the bend, or stand a minute in silence there.
const WELCOME: Array[Vector2] = [Vector2(158, 842), Vector2(146, 862), Vector2(170, 884), Vector2(178, 836), Vector2(262, 834)]
const HOME_MS := 26000

## Whether `who` lives in the camp yet.
static func lives_here(who: String, summary: Dictionary) -> bool:
	return bool(summary.get("people", false)) and (summary.get("built", []) as Array).has(COMES_WITH[who])

## Everyone here at `now_ms`, as CampLife's figures ({id, kind, clip, at, dir, frame}) with `alpha` for who is coming or going. Ids of the five
## are "who:<name>".
static func figures(summary: Dictionary, now_ms: int) -> Array:
	var out := []
	if not summary.get("people", false):
		return out
	for who in IDS:
		if lives_here(who, summary):
			out.append_array(_one(who, summary, now_ms))
	# The village comes by day.
	if lives_here("zohra", summary):
		out.append_array(_faded(errand("water", WATER_WAY, 11.0, 9.0, now_ms), CampDay.about(now_ms, 0.03, 0.66), "water1"))
		out.append_array(_faded(errand("water", WATER_WAY, 11.0, 9.0, now_ms + 47000), CampDay.about(now_ms, 0.10, 0.62), "water2"))
	if lives_here("rabah", summary):
		out.append_array(_faded(errand("child", CHILD_WAY, 15.0, 5.0, now_ms), CampDay.about(now_ms, 0.06, 0.64), "child1"))
	if lives_here("yamina", summary):
		out.append_array(_faded(errand("child", CHILD_TWO, 14.0, 6.0, now_ms), CampDay.about(now_ms, 0.14, 0.60), "child2"))
		for i in TEA.size():
			out.append_array(_faded(CampLife.still_figure("sitting", TEA[i], CampLife.way(CampLayout.FIRE - TEA[i]), now_ms, i * 7), CampDay.about(now_ms, 0.61, 0.90), "tea%d" % i))
	out.append_array(_homecoming(summary, now_ms))
	return out

static func _faded(figure: Dictionary, alpha: float, id: String) -> Array:
	if alpha <= 0.0:
		return []
	figure["id"] = id
	figure["alpha"] = alpha
	return [figure]

static func _one(who: String, summary: Dictionary, now_ms: int) -> Array:
	var id := "who:" + who
	match who:
		"yamina":
			# At night she sits with the others; the pot is off the fire.
			var cooking: bool = CampDay.part(now_ms) != "night" and not summary.get("food_low", false)
			return _faded(_playing(who, "work" if cooking else "idle", YAMINA, 7, now_ms), 1.0, id)
		"zohra":
			var busy := int(summary.get("wounded", 0)) > 0
			return _faded(_playing(who, "work" if busy else "idle", ZOHRA, 5, now_ms), 1.0, id)
		"salah":
			var site := String(summary.get("upgrading", ""))
			if site != "":
				return _faded(_playing(who, "work", site_of(site, int((summary.get("looks", {}) as Dictionary).get(site, 1))), 3, now_ms), 1.0, id)
			return _faded(_playing(who, "idle" if CampDay.part(now_ms) == "night" else "work", SALAH, 3, now_ms), 1.0, id)
		"rabah":
			# With a report in his bag he waits on the road for the player.
			if int(summary.get("letters", 0)) > 0:
				return _faded(_playing(who, "idle", CampMarks.LETTER, 6, now_ms), 1.0, id)
			return _faded(errand(who, RUN, RUN_SPEED, RUN_REST_S, now_ms), 1.0, id)
		"kaddour":
			if String(summary.get("story", "")) != "":
				var since := float(now_ms - int(summary.get("story_since", 0))) / 1000.0
				var length := _length(MEETING)
				var d := clampf(since * MEETING_SPEED, 0.0, length)
				if d < length:
					var pose := CampLife.along(MEETING, d)
					return _faded({"kind": who, "clip": "walk", "at": pose["at"], "dir": pose["way"], "frame": FigureLibrary.frame_walked(who, CampLife.ground_along(MEETING, d))}, 1.0, id)
				return _faded(_playing(who, "idle", MEETING[-1], 6, now_ms), 1.0, id)
			var by_fire := CampDay.about(now_ms, CampDay.PARTS["evening"], 0.985)
			if by_fire > 0.0:
				return _faded(_playing(who, "idle", KADDOUR_NIGHT, 5, now_ms), by_fire, id)
			var p := CampDay.phase(now_ms)
			return _faded(_playing(who, "idle", KADDOUR, 6, now_ms), CampDay.about(now_ms, 0.0, CampDay.PARTS["evening"]) if p < 0.985 else 0.0, id)
	return []

static func _playing(kind: String, clip: String, at: Vector2, dir: int, now_ms: int) -> Dictionary:
	var name := FigureLibrary.clip_name(kind, clip)
	return {"kind": kind, "clip": name, "at": at, "dir": dir, "frame": FigureLibrary.frame_at(kind, name, now_ms)}

static func _length(points: Array[Vector2]) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total

## Someone who goes to the end of a way, stays there `rest_s`, comes back, and stays there too.
static func errand(kind: String, way: Array[Vector2], speed: float, rest_s: float, now_ms: int) -> Dictionary:
	var length := _length(way)
	var leg := length / speed + rest_s
	var t := fposmod(now_ms / 1000.0, leg * 2.0)
	var back := t >= leg
	var walked := (t - leg if back else t) * speed
	if walked >= length:
		var at := way[0] if back else way[-1]
		if FigureLibrary.clips_of(kind).has("idle"):
			return _playing(kind, "idle", at, 6, now_ms)
		var last := CampLife.along(way, length * (2.0 if back else 1.0) - 0.5)
		return {"kind": kind, "clip": "walk", "at": at, "dir": last["way"], "frame": 0}
	var pose := CampLife.along(way, walked + (length if back else 0.0))
	return {"kind": kind, "clip": "walk", "at": pose["at"], "dir": pose["way"], "frame": FigureLibrary.frame_walked(kind, CampLife.ground_along(way, walked + (length if back else 0.0)))}

## Where Salah works on a building site: out in front of its left wall, clear of the two builders.
static func site_of(building: String, look: int) -> Vector2:
	var line := CampArt.base(building, look)
	var at: Vector2 = line[0].lerp(line[1], 0.62)
	var outline := CampArt.outline(building, look)
	for i in 50:
		if not Geometry2D.is_point_in_polygon(at, outline):
			break
		at.y += 4.0
	return at + Vector2(-6.0, 8.0)

## A column is home (`home`: {at, result, lost}): the camp cheers, or stands in silence when some did not come back.
static func _homecoming(summary: Dictionary, now_ms: int) -> Array:
	var home: Variant = summary.get("home")
	if not home is Dictionary:
		return []
	var since := now_ms - int(home["at"])
	if since < -12000 or since > HOME_MS:
		return []
	var alpha := clampf(minf(since + 12000, HOME_MS - since) / 900.0, 0.0, 1.0)
	var out := []
	var mourning: bool = int(home["lost"]) > 0 and since > 0
	if not mourning and String(home["result"]) != "victory":
		return []
	for i in WELCOME.size():
		var f := _playing("mourner", "idle", WELCOME[i], 1, now_ms + i * 330) if mourning else _playing("crowd", "cheer", WELCOME[i], 1 if WELCOME[i].x < 220.0 else 5, now_ms + i * 270)
		out.append_array(_faded(f, alpha, "home%d" % i))
	return out

## What `who` says when tapped, for the `pick`-th time: the name of a line under people.<who>.say. What is happening comes first.
static func line(who: String, summary: Dictionary, now_ms: int, pick: int) -> String:
	# With news he says nothing else: he calls the player over.
	if who == "kaddour" and String(summary.get("story", "")) != "":
		return "ready" if summary["story"] == "ready" else "story"
	var pool := now_lines(who, summary, now_ms)
	pool.append_array(["hello1", "hello2"] if who != "zohra" or int(summary.get("wounded", 0)) == 0 else ["hello1"])
	return pool[posmod(pick, pool.size())]

## The lines that fit this moment.
static func now_lines(who: String, summary: Dictionary, now_ms: int) -> Array[String]:
	var out: Array[String] = []
	match who:
		"yamina":
			if summary.get("food_low", false):
				out.append("low")
			elif (summary.get("piles", {}) as Dictionary).get("food", "") == "full":
				out.append("full")
		"zohra":
			if int(summary.get("wounded", 0)) > 0:
				out.append("hurt")
		"salah":
			out.append("building" if String(summary.get("upgrading", "")) != "" else "idle")
		"kaddour":
			var home: Variant = summary.get("home")
			if home is Dictionary and int(home["lost"]) > 0 and now_ms - int(home["at"]) < HOME_MS:
				out.append("lost")
	if CampDay.part(now_ms) == "night":
		out.append("night")
	return out

## Every line each one has; each is a locale key and, when recorded, a clip.
const LINES := {
	"yamina": ["hello1", "hello2", "night", "low", "full", "feast"],
	"kaddour": ["hello1", "hello2", "night", "story", "ready", "lost"],
	"zohra": ["hello1", "hello2", "night", "hurt", "bring"],
	"rabah": ["hello1", "hello2", "night", "leaving", "back", "beaten"],
	"salah": ["hello1", "hello2", "night", "building", "built", "idle"],
}
