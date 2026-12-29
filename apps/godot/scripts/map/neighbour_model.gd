class_name NeighbourModel
extends RefCounted
## The neighbours of the map (GDD §4.14): camps and alliances of the movement that the game runs. What the snapshot says of them, their
## names and colours, who is calling for help, and how the player stands with each alliance. Pure.

## Each alliance's own colour, on its cloths, plates and roads. None is the player's gold, an ally's green or the army's red.
const COLORS: Array[Color] = [Color("2f9a92"), Color("ea9438"), Color("b389d6"), Color("a5b548")]

static func _part(snapshot: Dictionary, part: String) -> Array:
	var n: Variant = snapshot.get("neighbours")
	return n[part] if n is Dictionary and n.get(part) is Array else []

static func camps(snapshot: Dictionary) -> Array:
	return _part(snapshot, "camps")

static func marches(snapshot: Dictionary) -> Array:
	return _part(snapshot, "marches")

static func by_id(snapshot: Dictionary, id: String) -> Dictionary:
	for c: Dictionary in camps(snapshot):
		if String(c["id"]) == id:
			return c
	return {}

static func at(snapshot: Dictionary, x: int, y: int) -> Dictionary:
	for c: Dictionary in camps(snapshot):
		if int(c["x"]) == x and int(c["y"]) == y:
			return c
	return {}

static func allies() -> int:
	return (Balance.data()["neighbours"]["allies"] as Array).size()

static func color(ally: int) -> Color:
	return COLORS[posmod(ally, COLORS.size())]

static func tag(ally: int) -> String:
	return String(Balance.data()["neighbours"]["allies"][posmod(ally, allies())]["tag"])

static func ally_name(ally: int) -> String:
	return Loc.t("neighbour.ally.%d" % ally)

static func name_of(name_number: int) -> String:
	return Loc.t("neighbour.camp.%d" % name_number)

static func camp_name(camp: Dictionary) -> String:
	return name_of(int(camp["name"]))

## The raiders standing at a neighbour's gate now, nearest to `from` first: [{npc, camp, left_ms}]. A call that ran out is not one.
static func calls(snapshot: Dictionary, from: Vector2i, now: float) -> Array:
	var out: Array = []
	for n: Dictionary in snapshot.get("npcs", []):
		if n.get("camp") == null:
			continue
		var camp := by_id(snapshot, String(n["camp"]))
		var left := float(n.get("until", 0.0)) - now
		if not camp.is_empty() and left > 0.0:
			out.append({"npc": n, "camp": camp, "left_ms": left})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _far(a["npc"], from) < _far(b["npc"], from))
	return out

static func _far(t: Dictionary, from: Vector2i) -> float:
	return Vector2(float(t["x"]), float(t["y"])).distance_to(Vector2(from))

## The call a player would answer: the nearest within the rules' reach of their camp, or {}.
static func nearest_call(snapshot: Dictionary, from: Vector2i, now: float, reach := 30.0) -> Dictionary:
	var all := calls(snapshot, from, now)
	return all[0] if not all.is_empty() and from.x >= 0 and _far(all[0]["npc"], from) <= reach else {}

## What a neighbour gives for driving off raiders of `level`.
static func thanks(level: int) -> Dictionary:
	var table: Array = Balance.data()["neighbours"]["thanks"]
	return table[clampi(level, 1, table.size()) - 1]

## How often the player came to the aid of an alliance, and what they are called for it: 0 (strangers) to 4.
static func helps(state: Dictionary, ally: int) -> int:
	var friends: Variant = state.get("friends")
	return int(friends.get(str(ally), 0)) if friends is Dictionary else 0

static func standing(times: int) -> int:
	var at_ := 0
	for from: Variant in Balance.data()["neighbours"]["standingFrom"]:
		at_ += 1 if times >= int(from) else 0
	return at_ - 1

## How many more times to the next name, or 0 at the top.
static func to_next(times: int) -> int:
	var from: Array = Balance.data()["neighbours"]["standingFrom"]
	var next := standing(times) + 1
	return int(from[next]) - times if next < from.size() else 0

## The regions an alliance of the neighbours holds now.
static func regions_of(snapshot: Dictionary, ally: int) -> Array:
	return (snapshot.get("liberations", []) as Array).filter(func(l: Dictionary) -> bool:
		return l.get("until") == null and l.get("ally") != null and int(l["ally"]) == ally).map(func(l: Dictionary) -> int: return int(l["region"]))

## Who holds a freed region: an alliance's tag or a neighbour alliance's name, or "" when it is not known.
static func holder(liberation: Dictionary) -> String:
	if liberation.get("ally") != null:
		return ally_name(int(liberation["ally"]))
	return "" if liberation.get("alliance") == null else String(liberation["alliance"])

## The snapshot after a `neighbours` message: their camps and columns, without the targets that are gone and with the new ones.
static func merged(snapshot: Dictionary, msg: Dictionary) -> Dictionary:
	var out := snapshot.duplicate()
	var away := {}
	for id: Variant in msg["gone"]:
		away[String(id)] = true
	for n: Dictionary in msg["npcs"]:
		away[String(n["id"])] = true
	var npcs := (snapshot["npcs"] as Array).filter(func(n: Dictionary) -> bool: return not away.has(String(n["id"])))
	npcs.append_array(msg["npcs"])
	out["npcs"] = npcs
	out["neighbours"] = msg["neighbours"]
	out["now"] = msg["now"]
	return out
