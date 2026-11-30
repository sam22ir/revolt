class_name GuideRaidModel
extends RefCounted
## The scripted Ash Legion raid of the guided opening. Pure and deterministic: the enemy count is fixed, and the infantry the
## player has decides whether the wall holds. The scene plays `beats()`; the client then sends `guide_next` for the raid step,
## and the server grants the reward. Nothing here is random, so every player sees the same raid.

const ENEMIES := 6
## Infantry needed to hold the wall against the raid.
const NEEDED := 4
## Seconds between one enemy's steps toward the wall.
const STEP_S := 0.6

## Whether `infantry` soldiers hold the wall.
static func victory(infantry: int) -> bool:
	return infantry >= NEEDED

## The beats in time order. Each is {at: seconds, kind: "enemy_walks" | "enemy_falls" | "holds", index: int} where index is the
## enemy (-1 for "holds").
static func beats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in ENEMIES:
		out.append({"at": STEP_S * i, "kind": "enemy_walks", "index": i})
	for i in ENEMIES:
		out.append({"at": STEP_S * (ENEMIES + i), "kind": "enemy_falls", "index": i})
	out.append({"at": STEP_S * ENEMIES * 2.0, "kind": "holds", "index": -1})
	return out
