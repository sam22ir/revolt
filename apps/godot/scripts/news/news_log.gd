class_name NewsLog
extends RefCounted
## What the messenger carries now and what the player has read: the portrait counts what is new, the sheet shows it all.

const KEEP := 14

## News read or answered, by id.
var read := {}
## Newest first: [{news, at}]. A piece that keeps changing (a countdown) is kept as it was last.
var past: Array = []
var live: Array = []
signal arrived(news: Dictionary)

## Takes NewsModel.news. Announces what was not there before.
func take(list: Array, now: int) -> void:
	live = list
	for n: Dictionary in list:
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

## How many pieces the player has not read.
func waiting() -> int:
	return live.filter(func(n: Dictionary) -> bool: return not read.has(n["id"])).size()

func hear(id: String) -> void:
	read[id] = true

## The sheet was opened: all of it is read.
func hear_all() -> void:
	for n: Dictionary in live:
		read[n["id"]] = true

## The army that is on its way, or {}.
func danger() -> Dictionary:
	for n: Dictionary in live:
		if n["stays"]:
			return n
	return {}

## What he carried and carries no more.
func over() -> Array:
	var now_on := live.map(func(n: Dictionary) -> String: return n["id"])
	return past.filter(func(p: Dictionary) -> bool: return not now_on.has(p["news"]["id"]))
