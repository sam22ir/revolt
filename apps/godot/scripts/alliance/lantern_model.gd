class_name LanternModel
extends RefCounted
## The alliance's lantern posts as the page and the map show them: which stand, how many more there may be, and the army on its way to one.
## Pure functions of the alliance view; the server decides.

static func posts(alliance: Variant) -> Array:
	if not alliance is Dictionary or not alliance.get("buildings") is Array:
		return []
	var out: Array = (alliance["buildings"] as Array).filter(func(b: Variant) -> bool: return b is Dictionary and AllianceBuildingsModel.is_lantern(String(b.get("building", ""))))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["building"]).naturalnocasecmp_to(String(b["building"])) < 0)
	return out

static func room_for(alliance: Dictionary) -> int:
	return int(alliance.get("lanternSlots", 0))

static func may_place(alliance: Dictionary) -> bool:
	return alliance.get("hq") is Dictionary and posts(alliance).size() < room_for(alliance)

## The army on its way to a post: {post, x, y, at, wins, need, held}, or {} when none is seen or it is already there.
static func raid(alliance: Variant, now: float) -> Dictionary:
	var r: Variant = alliance.get("raid") if alliance is Dictionary else null
	if not r is Dictionary or not WireCheck.is_num(r.get("at")) or float(r["at"]) <= now:
		return {}
	var need := int(r.get("winsNeeded", 1))
	return {"post": String(r["post"]), "x": int(r["x"]), "y": int(r["y"]), "at": float(r["at"]), "wins": mini(int(r.get("wins", 0)), need), "need": need, "held": int(r.get("wins", 0)) >= need}
