class_name CinematicModel
extends RefCounted
## The opening movie, as data and pure functions (no nodes): six painted shots (art/cinematic/<id>.webp, see its
## README), each with a slow camera move, a line of subtitle and a few lights and particles tied to points in the picture
## (data/cinematic-art.json). The story is a fictional hidden camp
## at dawn: nameless fighters, no faces, no real event or person (GDD §6). `CinematicScene` plays it; `ShotLayer` draws a shot.
## Everything here is a function of the time since the movie began, so the same time always gives the same picture.

const PLATE_DIR := "res://art/cinematic/"
const ANCHORS_PATH := "res://data/cinematic-art.json"
## The plates' size in pixels; every plate has it.
const PLATE_SIZE := Vector2(1536, 2304)
## Where the launch screen looks on the camp's picture (a fraction of it): the houses, the tower and the flag on the narrowest phone.
const REST_AT := Vector2(0.55, 0.5)
## A shot melts into the next one over this many seconds, ending where the next shot's own time starts.
const FADE := 0.9
## From black at the very start, and into the launch screen at the very end.
const OPEN_S := 0.8
const CLOSE_S := 0.7
## A line waits this long after its shot starts, comes in over LINE_IN and goes out over the last LINE_OUT seconds of the shot.
const LINE_DELAY := 0.6
const LINE_IN := 0.7
const LINE_OUT := 0.6

## The narration (ElevenLabs, see audio/vo/README.md): one clip per shot in each of these languages, `audio/vo/<lang>/<shot id>.ogg`. It starts
## with the line's subtitle (LINE_DELAY) and has to end before the shot does. Other languages (French) have subtitles only.
const VOICE_DIR := "res://audio/vo/"
const VOICE_LANGUAGES := ["en", "ar"]

const WARM := Color(1.0, 0.62, 0.28)
const LAMP := Color(1.0, 0.78, 0.42)
const GOLD := Color(1.0, 0.82, 0.55)

## Each shot: the picture id, its length, the subtitle key and the camera at the start and the end (`zoom` over a picture that just
## covers the screen, `at` the centre as a fraction of the plate). `fx` are lights and particles: {kind: glow | embers | smoke | motes,
## anchor: a point of cinematic-art.json, radius in plate pixels, color, strength, flicker}.
const SHOTS := [
	{"id": "night", "secs": 6.2, "line": "cinematic.line.night",
		"from": {"zoom": 1.0, "at": Vector2(0.5, 0.5)}, "to": {"zoom": 1.4, "at": Vector2(0.57, 0.5)},
		"fx": [{"kind": "glow", "anchor": "fire", "radius": 110.0, "color": WARM, "strength": 0.6, "flicker": 0.45},
			{"kind": "glow", "anchor": "moon", "radius": 260.0, "color": Color(0.8, 0.86, 1.0), "strength": 0.16, "flicker": 0.05}]},
	{"id": "fire", "secs": 6.4, "line": "cinematic.line.fire",
		"from": {"zoom": 1.0, "at": Vector2(0.5, 0.5)}, "to": {"zoom": 1.25, "at": Vector2(0.54, 0.54)},
		"fx": [{"kind": "glow", "anchor": "fire", "radius": 520.0, "color": WARM, "strength": 0.3, "flicker": 0.5},
			{"kind": "embers", "anchor": "fire", "radius": 40.0}]},
	{"id": "map", "secs": 6.6, "line": "cinematic.line.map",
		"from": {"zoom": 1.35, "at": Vector2(0.3, 0.3)}, "to": {"zoom": 1.08, "at": Vector2(0.56, 0.5)},
		"fx": [{"kind": "glow", "anchor": "lamp", "radius": 380.0, "color": LAMP, "strength": 0.35, "flicker": 0.15}]},
	{"id": "column", "secs": 7.0, "line": "cinematic.line.column",
		"from": {"zoom": 1.2, "at": Vector2(0.74, 0.5)}, "to": {"zoom": 1.2, "at": Vector2(0.28, 0.5)},
		"fx": [{"kind": "glow", "anchor": "sun", "radius": 620.0, "color": GOLD, "strength": 0.25, "flicker": 0.1},
			{"kind": "motes"}]},
	{"id": "house", "secs": 6.9, "line": "cinematic.line.house",
		"from": {"zoom": 1.0, "at": Vector2(0.45, 0.55)}, "to": {"zoom": 1.22, "at": Vector2(0.64, 0.4)},
		"fx": [{"kind": "smoke", "anchor": "smoke", "radius": 14.0}, {"kind": "motes"}]},
	{"id": "camp", "secs": 6.9, "line": "cinematic.line.camp",
		"from": {"zoom": 1.35, "at": Vector2(0.62, 0.42)}, "to": {"zoom": 1.0, "at": REST_AT},
		"fx": [{"kind": "smoke", "anchor": "smoke_hq", "radius": 12.0}, {"kind": "motes"}]},
]

static var _anchors: Dictionary = {}

static func count() -> int:
	return SHOTS.size()

static func total_seconds() -> float:
	var total := 0.0
	for s: Dictionary in SHOTS:
		total += float(s["secs"])
	return total

## The second shot `i` starts at.
static func start_of(i: int) -> float:
	var at := 0.0
	for k in mini(i, SHOTS.size()):
		at += float(SHOTS[k]["secs"])
	return at

static func shot_id(i: int) -> String:
	return String(SHOTS[i]["id"])

static func shot_index(id: String) -> int:
	for i in SHOTS.size():
		if SHOTS[i]["id"] == id:
			return i
	return -1

static func plate_path(id: String) -> String:
	return PLATE_DIR + id + ".webp"

## The narration clip of shot `i` in language `lang` ("en", "ar"), or "" when that language has no narration.
static func voice_path(i: int, lang: String) -> String:
	if not VOICE_LANGUAGES.has(lang):
		return ""
	return "%s%s/%s.ogg" % [VOICE_DIR, lang, shot_id(i)]

static func line_key(i: int) -> String:
	return String(SHOTS[i]["line"])

static func fx(i: int) -> Array:
	return SHOTS[i]["fx"]

## A point of picture `id` in plate pixels, or (-1, -1) when the shot has no such point.
static func anchor(id: String, name: String) -> Vector2:
	if _anchors.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ANCHORS_PATH))
		_anchors = parsed if parsed is Dictionary else {}
	var shot: Variant = _anchors.get(id)
	if shot is Dictionary:
		var p: Variant = shot["anchors"].get(name)
		if p is Array and p.size() == 2:
			return Vector2(float(p[0]), float(p[1]))
	return Vector2(-1, -1)

## The camera `local` seconds into shot `i` (a straight move; the shots melt into each other, so no easing is needed).
static func view(i: int, local: float) -> Dictionary:
	var shot: Dictionary = SHOTS[i]
	var u := clampf(local / float(shot["secs"]), 0.0, 1.0)
	var a: Dictionary = shot["from"]
	var b: Dictionary = shot["to"]
	return {"zoom": lerpf(float(a["zoom"]), float(b["zoom"]), u), "at": (a["at"] as Vector2).lerp(b["at"], u)}

## The slow drift of the launch screen's key art (the camp shot at rest, starting where the movie's last shot ends).
static func rest_view(seconds: float) -> Dictionary:
	return {"zoom": 1.0 + 0.04 * (0.5 - 0.5 * cos(seconds * 0.18)), "at": REST_AT + Vector2(0.012 * sin(seconds * 0.11), 0.0)}

## Pixels on the screen per plate pixel when the plate covers `viewport` and is zoomed by `zoom`.
static func scale_for(viewport: Vector2, zoom: float) -> float:
	return maxf(viewport.x / PLATE_SIZE.x, viewport.y / PLATE_SIZE.y) * zoom

## The part of the plate (in plate pixels) that fills `viewport`, kept inside the plate.
static func view_rect(viewport: Vector2, zoom: float, at: Vector2) -> Rect2:
	var visible := viewport / scale_for(viewport, zoom)
	var centre := Vector2(
		clampf(at.x * PLATE_SIZE.x, visible.x * 0.5, maxf(visible.x * 0.5, PLATE_SIZE.x - visible.x * 0.5)),
		clampf(at.y * PLATE_SIZE.y, visible.y * 0.5, maxf(visible.y * 0.5, PLATE_SIZE.y - visible.y * 0.5)))
	return Rect2(centre - visible * 0.5, visible)

## Where a plate pixel lands on the screen.
static func to_screen(viewport: Vector2, view_: Dictionary, plate_point: Vector2) -> Vector2:
	var rect := view_rect(viewport, float(view_["zoom"]), view_["at"])
	return (plate_point - rect.position) * scale_for(viewport, float(view_["zoom"]))

## A flame's unsteadiness in 0..1: three sines that never line up for long. `seed_` tells two flames apart.
static func flicker(t: float, seed_: float) -> float:
	return 0.5 + 0.25 * sin(t * 7.3 + seed_) + 0.15 * sin(t * 13.1 + seed_ * 2.1) + 0.1 * sin(t * 23.7 + seed_ * 3.7)

## Everything the scene needs at second `t` of the movie: the shot on screen and the one melting in over it (`next`, -1 when none;
## `mix` its opacity), each shot's own time, the black at the start, the subtitle and its opacity, the dissolve at the end.
static func state(t: float) -> Dictionary:
	var total := total_seconds()
	t = clampf(t, 0.0, total)
	var i := 0
	for k in SHOTS.size():
		if start_of(k) <= t:
			i = k
	var n := i + 1
	var mix := 0.0
	if n < SHOTS.size():
		mix = clampf((t - (start_of(n) - FADE)) / FADE, 0.0, 1.0)
	var local := t - start_of(i)
	var secs := float(SHOTS[i]["secs"])
	var line_in := clampf((local - LINE_DELAY) / LINE_IN, 0.0, 1.0)
	var line_out := clampf((secs - local) / LINE_OUT, 0.0, 1.0)
	return {
		"shot": i,
		"next": n if mix > 0.0 else -1,
		"mix": mix,
		"local": local,
		"next_local": t - start_of(n) if n < SHOTS.size() else 0.0,
		"black": clampf(1.0 - t / OPEN_S, 0.0, 1.0),
		"line": line_key(i),
		"line_alpha": minf(line_in, line_out),
		"dissolve": clampf((t - (total - CLOSE_S)) / CLOSE_S, 0.0, 1.0),
		"done": t >= total,
	}
