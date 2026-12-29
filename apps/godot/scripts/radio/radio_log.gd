class_name RadioLog
extends RefCounted
## What was on the air and what the player put away: the bar shows the first piece not yet heard, the radio's sheet shows it all.

const KEEP := 14

## News put away or answered, by id.
var heard := {}
## Newest first: [{news, at}]. A piece that keeps changing (a countdown) is kept as it was last.
var past: Array = []
var live: Array = []
signal arrived(news: Dictionary)

## Takes RadioModel.news. Announces what was not there before.
func take(list: Array, now: int) -> void:
	live = list
	for n: Dictionary in list:
		if n.has("note"):
			continue
		var known := false
		for p: Dictionary in past:
			if p["news"]["id"] == n["id"]:
				p["news"] = n
				known = true
				break
		if not known:
			past.push_front({"news": n, "at": now})
			past.resize(mini(past.size(), KEEP))
			arrived.emit(n)

## The piece to show on the bar, or {}.
func current() -> Dictionary:
	for n: Dictionary in live:
		if n["stays"] or not heard.has(n["id"]):
			return n
	return {}

## How many more wait behind it.
func waiting() -> int:
	return live.filter(func(n: Dictionary) -> bool: return n["stays"] or not heard.has(n["id"])).size()

func hear(id: String) -> void:
	heard[id] = true

## What was on the air and is no more.
func over() -> Array:
	var now_on := live.map(func(n: Dictionary) -> String: return n["id"])
	return past.filter(func(p: Dictionary) -> bool: return not now_on.has(p["news"]["id"]))
