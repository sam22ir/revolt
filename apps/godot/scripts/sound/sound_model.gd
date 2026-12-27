class_name SoundModel
extends RefCounted
## What the camp sounds like from where the player looks: how loud each bed (a loop in audio/camp) is, and which music plays. Pure: the
## view, the time of day and what the camp is doing go in, gains from 0 to 1 come out. Zoomed in on the stream you hear the stream; from
## above it is mostly wind and birds.

const BEDS: Array[String] = ["wind", "stream", "fire", "birds", "night", "camp", "hammer", "column"]
## Where a bed comes from, in the camp's world units, and how far it carries.
const STREAM: Array[Vector2] = [Vector2(505, 420), Vector2(545, 590), Vector2(490, 800), Vector2(430, 930), Vector2(485, 1120)]
const NEAR := 230.0
## Heard this much from anywhere: the fall at the top of the camp carries.
const STREAM_FAR := 0.16
## A bed under this is not worth a decoder.
const SILENT := 0.02

## `view`: {centre (world units the screen's middle shows), zoom (1 = the whole camp)}. `scene`: {night 0 to 1, hammer_at (Vector2 or null),
## column_at (Vector2 or null), fire (bool), people (0 to 1)}. Empty `view` (no camp on screen) is silence.
static func beds(view: Dictionary, scene: Dictionary) -> Dictionary:
	var out := {}
	for id in BEDS:
		out[id] = 0.0
	if view.is_empty():
		return out
	var at: Vector2 = view["centre"]
	var zoom := float(view["zoom"])
	var close := clampf((zoom - 1.0) / 1.2, 0.0, 1.0)
	var night := clampf(float(scene.get("night", 0.0)), 0.0, 1.0)
	out["wind"] = lerpf(0.75, 0.4, close)
	var water := 0.0
	for p in STREAM:
		water = maxf(water, near(at, p, close))
	out["stream"] = maxf(STREAM_FAR, water * lerpf(0.45, 1.0, close))
	if scene.get("fire", false):
		out["fire"] = near(at, CampLayout.FIRE, close) * lerpf(0.4, 1.0, close)
	out["birds"] = (1.0 - night) * lerpf(0.8, 0.5, close)
	out["night"] = night * 0.9
	out["camp"] = float(scene.get("people", 1.0)) * lerpf(0.55, 0.35, night) * lerpf(0.7, 0.45, close)
	for bed: String in ["hammer", "column"]:
		var where: Variant = scene.get(bed + "_at")
		if where is Vector2:
			out[bed] = lerpf(0.3, 1.0, near(at, where, close)) * lerpf(0.5, 1.0, close)
	return out

## How near `at` is to `source`, 1 on it to 0 out of earshot. Zoomed out, everything is about as near as everything else.
static func near(at: Vector2, source: Vector2, close: float) -> float:
	var reach := lerpf(NEAR * 4.0, NEAR, close)
	return clampf(1.0 - at.distance_to(source) / reach, 0.0, 1.0)

## The music for a screen: "" keeps silence. `night` is 0 to 1.
static func track(screen: String, night: float, modern: bool) -> String:
	if screen == "battle":
		return "battle"
	# The modern era has no music of its own yet: the wind is better than the wrong song.
	if modern:
		return ""
	return "camp_night" if night > 0.5 else "camp_day"
