class_name CampDay
extends RefCounted
## The time of day in the camp. A camp day lasts CYCLE_MS of real time, the same for everyone (it is worked out from the server's clock), so a
## player who only comes at midnight still sees the sun. Mostly day: the camp was painted in the sun (GDD section 7). Pure.

const CYCLE_MS := 24 * 60 * 1000
## The parts of the day and where each one starts, as a share of the cycle.
const PARTS := {"morning": 0.0, "day": 0.12, "evening": 0.60, "night": 0.72}
const DUSK := 0.72
const DAWN := 0.985
## The light at each moment: [share of the cycle, colour the picture is multiplied by, how much it is night].
const LIGHT: Array = [
	[0.0, Color(1.0, 0.86, 0.76), 0.18], [0.05, Color(1.0, 0.95, 0.88), 0.0], [0.12, Color.WHITE, 0.0], [0.56, Color.WHITE, 0.0],
	[0.64, Color(1.0, 0.86, 0.68), 0.0], [0.69, Color(0.94, 0.66, 0.54), 0.35], [0.74, Color(0.46, 0.45, 0.66), 0.9], [0.80, Color(0.38, 0.43, 0.66), 1.0],
	[0.92, Color(0.38, 0.43, 0.66), 1.0], [0.97, Color(0.62, 0.58, 0.70), 0.6], [1.0, Color(1.0, 0.86, 0.76), 0.18],
]

static func phase(now_ms: int) -> float:
	return float(posmod(now_ms, CYCLE_MS)) / CYCLE_MS

static func part(now_ms: int) -> String:
	var p := phase(now_ms)
	var out := "night"
	for id: String in PARTS:
		if p >= float(PARTS[id]):
			out = id
	return out

## {tint, night}: what the picture is multiplied by, and 0 (day) to 1 (night) for the lamps, the crickets and the music.
static func light(now_ms: int) -> Dictionary:
	var p := phase(now_ms)
	for i in range(1, LIGHT.size()):
		if p <= float(LIGHT[i][0]):
			var a: Array = LIGHT[i - 1]
			var b: Array = LIGHT[i]
			var t := smoothstep(0.0, 1.0, (p - float(a[0])) / (float(b[0]) - float(a[0])))
			return {"tint": (a[1] as Color).lerp(b[1], t), "night": lerpf(a[2], b[2], t)}
	return {"tint": Color.WHITE, "night": 0.0}

## How much of someone shows who is only about from `from` to `to` (shares of the cycle): they fade in and out over a few seconds.
static func about(now_ms: int, from: float, to: float) -> float:
	const FADE := 2500.0 / CYCLE_MS
	var p := phase(now_ms)
	return clampf(minf(p - from, to - p) / FADE, 0.0, 1.0)
