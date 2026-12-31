class_name CampWeather
extends RefCounted
## The rain over the camp: a shower now and then, worked out from the time alone, so everyone in the same land sees the same sky. It is only
## seen and heard; no rule of the game knows of it. Pure.

## In every stretch of this long there is a shower or there is none.
const STRETCH_MS := 9 * 60 * 1000
## How many of the stretches have one: the river country is wet, the mountains are dry.
const CHANCE := {"algeria": 0.18, "vietnam": 0.46, "island": 0.32}
const SHORTEST_MS := 95_000
const LONGEST_MS := 190_000
## It comes on and dies away over this long.
const FADE_MS := 9_000
## What the clouds do to the light.
const CLOUDED := Color(0.74, 0.81, 0.88)

## How hard it rains over `land`, 0 (dry) to 1.
static func rain(now_ms: int, land: String) -> float:
	var stretch := floori(float(now_ms) / STRETCH_MS)
	var seed_ := land.hash() % 9973
	if GroundMath.hash01(stretch, seed_, 911) >= float(CHANCE.get(land, 0.0)):
		return 0.0
	var long := lerpf(SHORTEST_MS, LONGEST_MS, GroundMath.hash01(stretch, seed_, 912))
	var from := (STRETCH_MS - long) * GroundMath.hash01(stretch, seed_, 913)
	var into := float(posmod(now_ms, STRETCH_MS)) - from
	return smoothstep(0.0, 1.0, clampf(minf(into, long - into) / FADE_MS, 0.0, 1.0))
