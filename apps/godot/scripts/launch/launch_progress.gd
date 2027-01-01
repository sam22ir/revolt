class_name LaunchProgress
extends RefCounted
## How full the launch screen's bar is. Nobody can tell how long a phone or a network takes, so each stage has its own part of the bar: it
## is crossed quickly at first and then ever slower, never to its end, until the next stage begins. The bar never goes back. Pure.

## Stage -> the share of the bar it ends at. "game": the game itself loads; "server": the account is asked for; "camp": the camp is built.
const ENDS := {"game": 0.4, "server": 0.75, "camp": 0.96, "done": 1.0}
const STAGES: Array[String] = ["game", "server", "camp", "done"]
## Seconds in which about two thirds of a stage's part is crossed.
const PACE := 1.6

## The bar after `delta` more seconds in `stage`.
static func step(value: float, stage: String, delta: float) -> float:
	var end := float(ENDS.get(stage, 0.0))
	if value >= end:
		return value
	var pace := PACE * (0.12 if stage == "done" else 1.0)
	return minf(end, value + (end - value) * (1.0 - exp(-delta / pace)))

## Whether `to` comes after `from` ("" is before everything).
static func is_later(to: String, from: String) -> bool:
	return STAGES.find(to) > STAGES.find(from)
