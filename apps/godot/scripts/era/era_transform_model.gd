class_name EraTransformModel
extends RefCounted
## When the jump's transformation plays (era plan): a screen that was showing the camp fades to a dark card ("A new era dawns"),
## the scene reloads in the modern look, and there the card lifts while the walled town builds up piece by piece.

## Seconds: the camp fading out, the card held, the card lifting, and the town's pieces appearing.
const OUT_FADE_S := 1.1
const HOLD_S := 1.6
const IN_FADE_S := 1.4
const BUILD_S := 3.2

## The camp fades out only when a first-era screen is on display and the server's era is now modern.
static func plays_out(drawn: String, now: String, displayed: bool) -> bool:
	return displayed and drawn != "modern" and now == "modern"

## The town builds up in the scene made right after such a jump (the marker "transform_in" is saved before the reload).
static func plays_in(marker: String, era: String) -> bool:
	return marker != "" and era == "modern"

## How opaque building `index` of `count` is when `reveal` (0 to 1) of the town stands: each piece fades in over its own slice of
## the build-up, in order, so the town rises piece by piece. A full reveal shows everything; none shows nothing.
static func piece_alpha(reveal: float, index: int, count: int) -> float:
	if reveal >= 1.0:
		return 1.0
	if count <= 0:
		return 1.0
	return clampf(reveal * float(count) - float(index), 0.0, 1.0)
