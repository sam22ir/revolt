class_name BagModel
extends RefCounted
## What the modern era's Bag page lists (era plan, phase 5): the speed-up tokens the server holds for the player and the hero shards
## banked on their heroes. Pure: no nodes, no translation. Counts the server has not reported yet are -1 (unknown is not zero).

## One row per kind of item, in the order the page shows them: {id, icon, count}. `count` is -1 until the server has said.
static func rows(wallet: Dictionary, state: Dictionary) -> Array[Dictionary]:
	var tokens := int(wallet["speedupTokens"]) if SpeedupModel.is_wallet(wallet) else -1
	return [
		{"id": "speedup", "icon": "hourglass", "count": tokens},
		{"id": "shards", "icon": "heroes", "count": shards(state)},
	]

## Every shard banked on the owned heroes; -1 while the base state is not here yet.
static func shards(state: Dictionary) -> int:
	var heroes: Variant = state.get("heroes")
	if not (heroes is Dictionary) or not (heroes.get("owned") is Dictionary):
		return -1
	var total := 0
	for entry: Variant in (heroes["owned"] as Dictionary).values():
		if entry is Dictionary and WireCheck.is_num(entry.get("shards")):
			total += int(entry["shards"])
	return total

## True when there is nothing to list yet or at all (the page then says the bag is empty).
static func is_empty(rows_in: Array[Dictionary]) -> bool:
	for r in rows_in:
		if int(r["count"]) > 0:
			return false
	return true
