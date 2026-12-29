class_name GoalModel
extends RefCounted
## Where the player goes to work on a goal: every unfinished mission, first step and story goal has a "Go" that leads there. Pure.
##
## {"to": "building" (with "building" and "mode"), "village", "targets" (the search of the map), "map", "heroes", "alliance"}, or {} when there is
## nowhere to send them.

static func _building(id: String, mode := "upgrade") -> Dictionary:
	return {"to": "building", "building": id, "mode": mode}

## For a mission, by the word its id ends with.
static func of_mission(id: String) -> Dictionary:
	match id.get_slice("_", id.get_slice_count("_") - 1):
		"build":
			return {"to": "building", "building": "", "mode": "upgrade"}
		"train":
			return _building("barracks", "train")
		"fight", "tactic":
			return {"to": "targets"}
		"help":
			return {"to": "alliance"}
		"harvest":
			return {"to": "map"}
		"village":
			return {"to": "village"}
		"hero":
			return {"to": "heroes"}
	return {}

## For an objective of the story or of a first step ({kind, building, ...}).
static func of_objective(o: Dictionary) -> Dictionary:
	match String(o.get("kind", "")):
		"building_level":
			return _building(String(o.get("building", "hq")))
		"troops_owned", "troop_owned", "troops_total", "troop_type":
			return _building("barracks", "train")
		"hero_recruited", "hero_level", "heroes_owned":
			return {"to": "heroes"}
		"victories", "era_victories", "hero_victories":
			return {"to": "targets"}
		"villages_helped":
			return {"to": "village"}
		"lessons_studied":
			return _building("academy", "study")
		"chapters_claimed":
			return {"to": "story"}
		"in_alliance":
			return {"to": "alliance"}
	return {}
