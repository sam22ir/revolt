class_name CampLife
extends RefCounted
## The living camp: where the people and mules walking the routes in CampLayout and the ones standing are at any time; CampPicture
## draws them among the buildings, with the sheets of FigureLibrary. All of it is cosmetic and worked out from the time the caller
## gives, so nothing here ticks or touches game state.

## Things that keep still (tents, piles): one picture each, at the figures' scale, its foot at the bottom middle STILL_FOOT of the
## way down. One not rendered yet is not drawn.
const STILL_ART := "res://art/camp/still/"
const STILL_FOOT := 0.8
const WAYS := FigureLibrary.WAYS
## The area a tap on someone lands on, in world units round their feet: wider than they are, so a finger finds them.
const TAP_WIDTH := 26.0
const TAP_HEIGHT := 48.0
const TAP_BELOW := 8.0
const GROUND_SHADOW := Color(0.2, 0.13, 0.07, 0.34)
## Soft enough to read as smoke, small enough to be cheap.
const PUFF_SIZE := 48

## Kept, so a picture is read from disk once.
static var _stills := {}

## A soft white disc: smoke, and tinted dark the shadow under a figure.
static func puff_texture() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.width = PUFF_SIZE
	tex.height = PUFF_SIZE
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex

## A still thing's picture, or null while it has none.
static func still(kind: String) -> Texture2D:
	if not _stills.has(kind):
		var path := STILL_ART + kind + ".webp"
		_stills[kind] = load(path) if ResourceLoader.exists(path) else null
	return _stills[kind]

## The direction (0 to 7) that walks the way `step` points on the screen. The ground is seen from 30° up, so away counts double.
static func way(step: Vector2) -> int:
	return posmod(roundi(Vector2(step.x, -step.y * 2.0).angle() / (TAU / WAYS)), WAYS)

## Where a walker is, `distance` world units into its walk back and forth along `points`: {at, way} where `way` is the direction it
## is heading. Any distance is fine, negative too, so a clock that steps back only moves it back.
static func along(points: Array, distance: float) -> Dictionary:
	var total := 0.0
	for i in range(1, points.size()):
		total += (points[i] as Vector2).distance_to(points[i - 1])
	var d := fposmod(distance, total * 2.0)
	var returning := d >= total
	var left_to_go := total * 2.0 - d if returning else d
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var length := a.distance_to(b)
		if left_to_go <= length:
			return {"at": a.lerp(b, left_to_go / length), "way": way(a - b if returning else b - a)}
		left_to_go -= length
	var last: Vector2 = points[points.size() - 1]
	return {"at": last, "way": 0}

## How far over the ground someone has walked after `distance` world units on the screen, back and forth along `points`: the ground is
## seen from 30° up, so a step away counts double. The feet follow this, so they do not slide.
static func ground_along(points: Array, distance: float) -> float:
	var screen := PackedFloat32Array()
	var ground := PackedFloat32Array()
	var total := 0.0
	var total_ground := 0.0
	for i in range(1, points.size()):
		var step: Vector2 = points[i] - points[i - 1]
		screen.append(step.length())
		ground.append(Vector2(step.x, step.y * 2.0).length())
		total += screen[-1]
		total_ground += ground[-1]
	if total <= 0.0:
		return 0.0
	var laps := floorf(distance / total)
	var left := distance - laps * total
	# Every other lap runs the other way.
	var back := posmod(int(laps), 2) == 1
	var walked := laps * total_ground
	for n in screen.size():
		var i := screen.size() - 1 - n if back else n
		var part := minf(left, screen[i])
		walked += part / screen[i] * ground[i] if screen[i] > 0.0 else 0.0
		left -= part
	return walked

## Everyone at `now_ms`, farthest first: {id, kind, clip, at, dir, frame}; `id` names who it is, so a speech bubble can follow them. `summary` (CampSummary) adds what shows the player's game
## (CampCast) and the people who live here (CampPeople); with food low, or at night, the farmer is gone.
static func figures(now_ms: int, summary: Dictionary = {}) -> Array:
	var out := []
	if CampArt.modern:
		out = ModernTraffic.figures(now_ms, summary)
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"].y < b["at"].y)
		return out
	for i in CampLayout.WALKERS.size():
		var w: Dictionary = CampLayout.WALKERS[i]
		var walked := float(w["start"]) + float(w["speed"]) * now_ms / 1000.0
		var pose := along(CampPlaces.route(w["route"]), walked)
		out.append({"id": "walk%d" % i, "kind": w["kind"], "clip": "walk", "at": pose["at"], "dir": pose["way"], "frame": FigureLibrary.frame_walked(w["kind"], ground_along(CampPlaces.route(w["route"]), walked))})
	for i in CampPlaces.standing().size():
		var s: Dictionary = CampPlaces.standing()[i]
		if s["kind"] == "farmer" and (summary.get("food_low", false) or (summary.get("people", false) and CampDay.part(now_ms) == "night")):
			continue
		var stood := still_figure(s["kind"], s["at"], s["dir"], now_ms, i * 5)
		stood["id"] = "stand%d" % i
		out.append(stood)
	out.append_array(CampCast.cast(summary, now_ms))
	out.append_array(CampPeople.figures(summary, now_ms))
	out.append_array(CampMarks.recruits(summary, now_ms))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"].y < b["at"].y)
	return out

## Someone who stays where they are, playing their own clip (idle or work), started `offset` frames in so two side by side are not in step.
static func still_figure(kind: String, at: Vector2, dir: int, now_ms: int, offset := 0) -> Dictionary:
	var clip := FigureLibrary.clip_name(kind, "work" if FigureLibrary.clips_of(kind).has("work") else "idle")
	return {"kind": kind, "clip": clip, "at": at, "dir": dir, "frame": FigureLibrary.frame_at(kind, clip, now_ms, offset)}

## Who talks at `world` among `list` (CampLife.figures): the one in front whose body holds the point, or {} for no one.
static func talker_at(list: Array, world: Vector2) -> Dictionary:
	var best := {}
	for f: Dictionary in list:
		if not CampTalk.talks(f["kind"]):
			continue
		var at: Vector2 = f["at"]
		var half := TAP_WIDTH * FigureLibrary.tap_width_of(f["kind"]) * 0.5
		if Rect2(at.x - half, at.y - TAP_HEIGHT, half * 2.0, TAP_HEIGHT + TAP_BELOW).has_point(world) and (best.is_empty() or at.y > best["at"].y):
			best = f
	return best
