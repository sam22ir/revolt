class_name LadderModel
extends RefCounted
## The enemy ladder (src/ladder.ts in the rules): the target levels a player climbs alone, which ones they have beaten, and what the first
## victory at each pays. The level after the last is the strongholds of the regions, which have a name and no number. Pure; the server pays.

static func top_level() -> int:
	return int(Balance.data()["maxTargetLevel"])

## Whether targets of `level` are region strongholds, which only a rally can take.
static func is_fort(level: int) -> bool:
	return level > top_level()

## The level strongholds have in the snapshot.
static func fort_level() -> int:
	return (Balance.data()["npcLevels"] as Array).size()

static func is_garrison(level: int) -> bool:
	var def: Variant = TileModel.npc_def(level)
	return def != null and String(def["kind"]) == "garrison"

static func beaten(state: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var list: Variant = state.get("beaten")
	if list is Array:
		for level: Variant in list:
			out.append(int(level))
	return out

static func highest(state: Dictionary) -> int:
	var top := 0
	for level in beaten(state):
		top = maxi(top, level)
	return top

## The level to try next, or 0 once the last is beaten.
static func next(state: Dictionary) -> int:
	return 0 if highest(state) >= top_level() else highest(state) + 1

## What the first victory at `level` pays, as RewardChips takes it; empty for a level that pays nothing.
static func first_win(level: int) -> Array:
	var def: Variant = TileModel.npc_def(level)
	if def == null or not def.get("firstWin") is Dictionary:
		return []
	var out: Array = []
	for id: String in Balance.data()["resourceIds"]:
		var amount := int(def["firstWin"]["resources"].get(id, 0))
		if amount > 0:
			out.append({"kind": "resource", "id": id, "amount": amount})
	if int(def["firstWin"]["shards"]) > 0:
		out.append({"kind": "shards", "amount": int(def["firstWin"]["shards"])})
	return out

## The line over the levels: how far the player has climbed.
static func progress_line(state: Dictionary) -> String:
	var lang := Fmt.lang()
	var top := highest(state)
	if top == 0:
		return Loc.t("search.progressNone")
	if top >= top_level():
		return Loc.t("search.progressAll")
	return Loc.t("search.progress", {"level": Fmt.amount(lang, top), "max": Fmt.amount(lang, top_level())})

## A target by its name and level ("Colonial patrol · level 4"); a stronghold, now or from the days it was called level 4, by its name.
static func titled(shown: String, kind: String, level: int) -> String:
	return shown if kind == "fortified_line" else Loc.t("march.entry", {"name": shown, "level": Fmt.amount(Fmt.lang(), level)})
