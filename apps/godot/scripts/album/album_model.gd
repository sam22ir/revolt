class_name AlbumModel
extends RefCounted
## The album: the chapters the camp has lived through as painted pages, and its own numbers so far. Pure, over the base.

const LAST := "ch10"

## [{index, chapter, picture, lived}] for every chapter of the first era that has a painting.
static func pages(state: Dictionary, background: String) -> Array:
	var out: Array = []
	var all := StoryModel.chapters(background)
	var claimed := StoryModel.claimed(state)
	for i in all.size():
		var picture := StoryModel.picture(background, all[i])
		if picture != "":
			out.append({"index": i, "chapter": all[i], "picture": picture, "lived": i < claimed})
	return out

## The camp's numbers: [{key, icon, count}].
static func numbers(state: Dictionary) -> Array:
	var story: Variant = state.get("story")
	var heroes: Variant = state.get("heroes")
	var owned: Variant = heroes.get("owned") if heroes is Dictionary else null
	return [
		{"key": "album.fought", "icon": "victory", "count": int(story.get("victories", 0)) if story is Dictionary else 0},
		{"key": "album.sweeps", "icon": "npc_patrol", "count": sweeps(state)},
		{"key": "album.villages", "icon": "support", "count": int(StoryModel.progress(state, {"kind": "villages_helped", "count": 1 << 30})["have"])},
		{"key": "album.tales", "icon": "chat", "count": TaleModel.told_count(state)},
		{"key": "album.heroes", "icon": "heroes", "count": (owned as Dictionary).size() if owned is Dictionary else 0},
	]

static func sweeps(state: Dictionary) -> int:
	var ledger: Variant = state.get("sweep")
	return int(ledger.get("survived", 0)) if ledger is Dictionary else 0

## Whether the last chapter's reward has been collected: the last day has been lived.
static func finished(state: Dictionary, background: String) -> bool:
	var all := StoryModel.chapters(background)
	for i in all.size():
		if all[i].get("id") == LAST:
			return StoryModel.claimed(state) > i
	return false
