class_name KindModel
extends RefCounted
## The three kinds of fighters of the first era (rules: data/tactics.ts KIND_AGAINST): each is at its best against one way an enemy stands.
## Pure; the numbers are the server's (balance.json).

static func ids() -> Array:
	return (Balance.data()["tactics"]["kinds"] as Dictionary).keys()

## What the damage of `kind` is multiplied by against `stands` (1 for a kind that does not care).
static func against(kind: String, stands: String) -> float:
	return float((Balance.data()["tactics"]["kinds"] as Dictionary).get(kind, {}).get(stands, 1.0))

## "strong", "weak" or "".
static func word(kind: String, stands: String) -> String:
	var k := against(kind, stands)
	return "strong" if k > 1.05 else ("weak" if k < 0.95 else "")

## The kind that does best against `stands`.
static func best(stands: String) -> String:
	var out := "infantry"
	for id: String in ids():
		if against(id, stands) > against(out, stands):
			out = id
	return out

static func count(troops: Dictionary) -> int:
	var n := 0
	for id: String in ids():
		n += int(troops.get(id, 0))
	return n

## What `troops` are worth against `stands`, counted in plain mountain fighters.
static func force(troops: Dictionary, stands: String) -> float:
	var rows: Dictionary = Balance.data()["troops"]
	var plain := float(rows["infantry"]["attack"]) * float(rows["infantry"]["hp"])
	var sum := 0.0
	for id: String in ids():
		sum += int(troops.get(id, 0)) * sqrt(float(rows[id]["attack"]) * float(rows[id]["hp"]) * against(id, stands) / plain)
	return sum

## A sign for the row of a kind: how it does here.
static func badge(kind: String, stands: String) -> PanelContainer:
	var w := word(kind, stands)
	return UiKit.badge(Loc.t("kind." + w), Color("4c6b2c") if w == "strong" else Color("7a3226"))
