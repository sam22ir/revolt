class_name CampCast
extends RefCounted
## The people and props that show the player's game in the camp (docs/camp-life-plan.md): workers at the building being
## upgraded, fighters drilling, the wounded resting, piles at full producers, columns going out and coming back, tents and people
## as the camp grows. A pure function of a CampSummary and the time: nothing ticks, and a clock that steps back only moves them back.

## Everyone and everything the summary calls for at `now_ms`, as {id, kind, clip, at, dir, frame}, at most CampLayout.MAX_CAST. What
## matters most comes first, so the cap drops the camp's growth before the game's state.
static func cast(summary: Dictionary, now_ms: int) -> Array:
	var out := []
	var looks: Dictionary = summary.get("looks", {})
	for site: String in summary.get("sites", []):
		out.append_array(_workers(site, int(looks.get(site, 1)), now_ms))
	for m: Dictionary in summary.get("marches", []):
		out.append_array(_column(m, now_ms))
	if summary.get("training", false):
		for i in CampPlaces.spots("drill").size():
			out.append(CampLife.still_figure("drill", CampPlaces.spots("drill")[i], CampLayout.DRILL_DIR, now_ms))
	var resting := mini(ceili(float(summary.get("wounded", 0)) / CampLayout.WOUNDED_PER_FIGURE), CampPlaces.spots("wounded").size())
	for i in resting:
		out.append(CampLife.still_figure("wounded", CampPlaces.spots("wounded")[i], 6 if i % 2 == 0 else 7, now_ms, i * 5))
	var piles: Dictionary = summary.get("piles", {})
	for id: String in CampPlaces.piles():
		if piles.has(id):
			out.append({"kind": pile_of(id, piles[id] == "full"), "at": CampPlaces.piles()[id], "dir": 0, "frame": 0})
	var hq := int(summary.get("hq", 1))
	for t: Dictionary in CampPlaces.tents():
		if hq >= int(t["hq"]):
			out.append({"kind": "tent", "at": t["at"], "dir": 0, "frame": 0})
			out.append(CampLife.still_figure("sitting", t["at"] + CampLayout.BY_TENT, 5, now_ms, int(t["hq"]) * 3))
	var by_fire := clampi(roundi(float(summary.get("support_fill", 0.0)) * CampLayout.FIRE_PEOPLE), 0, CampLayout.FIRE_PEOPLE)
	# The people who live here keep the fire going, whoever sits at it.
	if by_fire > 0 or (summary.get("people", false) and (summary.get("built", []) as Array).has("farm")):
		out.append(CampLife.still_figure("fire", CampPlaces.spot("fire"), 0, now_ms))
	for i in by_fire:
		var turn := TAU * (0.15 + float(i) / CampLayout.FIRE_PEOPLE)
		var at := CampPlaces.spot("fire") + Vector2(cos(turn), sin(turn) * 0.5) * CampLayout.FIRE_RADIUS
		out.append(CampLife.still_figure("sitting", at, CampLife.way(CampPlaces.spot("fire") - at), now_ms, i * 6))
	out = out.slice(0, CampLayout.MAX_CAST)
	for i in out.size():
		out[i]["id"] = "cast%d:%s" % [i, out[i]["kind"]]
	return out

## The pile a producer shows: a small one when nearly full, a big one when full.
static func pile_of(resource: String, full: bool) -> String:
	var kind: String = {"food": "sacks", "materiel": "crates", "funds": "chest"}[resource]
	return kind + ("_big" if full else "_small")

## Two workers in front of the building, one on each front wall towards its side corner, facing it.
static func _workers(id: String, look: int, now_ms: int) -> Array:
	var line := CampArt.base(id, look)
	return [
		CampLife.still_figure("worker", _below(id, look, line[0].lerp(line[1], CampLayout.WORKER_ALONG)), 1, now_ms),
		CampLife.still_figure("worker", _below(id, look, line[2].lerp(line[1], CampLayout.WORKER_ALONG)), 3, now_ms, 7),
	]

## The first point straight below `at` that is out of the building's outline, a little further down.
static func _below(id: String, look: int, at: Vector2) -> Vector2:
	var outline := CampArt.outline(id, look)
	var p := at
	for i in 40:
		if not Geometry2D.is_point_in_polygon(p, outline):
			break
		p.y += CampLayout.WORKER_STEP
	return p + Vector2(0.0, CampLayout.WORKER_DROP)

## A march's column on the way out: it walks out from the bend below the hero hall once it has left, and walks back in to arrive
## there when the march is back. Off the way (not yet left, out of sight, home) it is not drawn.
static func _column(m: Dictionary, now_ms: int) -> Array:
	var way: Array = CampPlaces.spots("way_out")
	var length := 0.0
	for i in range(1, way.size()):
		length += (way[i] as Vector2).distance_to(way[i - 1])
	var out := []
	var gone := float(now_ms - int(m["depart"])) / 1000.0 * CampLayout.COLUMN_SPEED
	var left_to_go := float(int(m["back"]) - now_ms) / 1000.0 * CampLayout.COLUMN_SPEED
	var outbound := gone >= 0.0 and gone - CampLayout.COLUMN_GAP * (CampLayout.COLUMN_OUT.size() - 1) <= length
	var inbound := not outbound and left_to_go >= 0.0 and left_to_go - CampLayout.COLUMN_GAP * (CampLayout.COLUMN_IN.size() - 1) <= length
	var kinds: Array[String] = (CampLayout.COLUMN_OUT if outbound else CampLayout.COLUMN_IN).duplicate()
	# The hero walks in front, out and home.
	if String(m.get("lead", "")) != "":
		kinds[0] = "leader"
	if not (outbound or inbound):
		return out
	for i in kinds.size():
		# Distance from the bend: out, the first walks ahead; in, the first is nearest home and the last gets home as the march is back.
		var d := gone - CampLayout.COLUMN_GAP * i if outbound else left_to_go - CampLayout.COLUMN_GAP * (kinds.size() - 1 - i)
		if d < 0.0 or d > length:
			continue
		var pose := CampLife.along(way, d)
		var dir: int = pose["way"] if outbound else posmod(int(pose["way"]) + CampLife.WAYS / 2, CampLife.WAYS)
		# Going out, the distance grows as they walk; coming in, it shrinks.
		var frame := FigureLibrary.frame_walked(kinds[i], CampLife.ground_along(way, d) * (1.0 if outbound else -1.0))
		out.append({"kind": kinds[i], "clip": "walk", "at": pose["at"], "dir": dir, "frame": frame})
	return out
