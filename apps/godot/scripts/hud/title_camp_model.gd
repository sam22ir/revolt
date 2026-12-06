class_name TitleCampModel
extends RefCounted
## The painted camp behind the first screen (TitleCamp): a quiet, built-up camp and the slow drift of the view over it. Pure: the
## caller passes the time, nothing ticks here.

## How far the camera is zoomed in from the fit that covers the screen: enough to drift over the camp rather than show it whole.
const ZOOM_BY := 1.35
## Seconds for one slow trip down the camp and back.
const LOOP_S := 80.0
## Where the drift starts and ends, as a share of the scroll range on each axis (0 is the camp's top left, 1 its bottom right).
const FROM := Vector2(0.15, 0.0)
const TO := Vector2(0.85, 0.5)
## The camp is dimmed to dusk behind the title, so the words and buttons read on any part of it.
const DUSK := Color(0.74, 0.66, 0.6)
## The camp's levels on this screen: everything standing, the command post at its best look.
const LEVEL := 4
const HQ_LEVEL := 8
## A fixed clock origin for the camp's life (ms), so the soldiers' walks do not depend on the real date.
const CLOCK_ORIGIN_MS := 1_793_800_000_000

static func levels() -> Dictionary:
	var out := {}
	for id: String in CampLayout.buildings():
		out[id] = HQ_LEVEL if id == "hq" else LEVEL
	return out

## The camp's life clock (ms) `seconds` after the screen opened.
static func clock_ms(seconds: float) -> int:
	return CLOCK_ORIGIN_MS + int(maxf(seconds, 0.0) * 1000.0)

## The share of the scroll range the view is at, `seconds` in: eased out from FROM to TO and back, every LOOP_S.
static func drift(seconds: float) -> Vector2:
	var phase := fposmod(seconds / LOOP_S, 1.0)
	var k := 0.5 - 0.5 * cos(phase * TAU)
	return FROM.lerp(TO, k)

## The layer offset for a fit (CampLayout.fit at ZOOM_BY) `seconds` in; the top left of the camp is `fit.high`, the far corner `fit.low`.
static func offset(fit: Dictionary, seconds: float) -> Vector2:
	var share := drift(seconds)
	var high: Vector2 = fit["high"]
	var low: Vector2 = fit["low"]
	return Vector2(lerpf(high.x, low.x, share.x), lerpf(high.y, low.y, share.y))
