class_name ShopModel
extends RefCounted
## The alliance's shop: the player's sparks and what each offer asks. Pure functions of the base and the alliance's level; the numbers come
## from the balance data and the server checks every purchase again.

static func ids() -> Array:
	return Balance.data()["allianceShopIds"]

static func sparks(state: Dictionary) -> int:
	return int((state["sparks"] as Dictionary).get("have", 0)) if state.get("sparks") is Dictionary else 0

## An offer as the page shows it: {id, price, level, left (today), items (LiveModel.items), lock ("", "level", "sold", "sparks")}. `day` is
## the server's day now: what was bought on an earlier one no longer counts.
static func offer(state: Dictionary, id: String, alliance_level: int, day: int) -> Dictionary:
	var def: Dictionary = Balance.data()["allianceShop"][id]
	var ledger: Dictionary = state["sparks"] if state.get("sparks") is Dictionary else {}
	var bought := int((ledger.get("bought", {}) as Dictionary).get(id, 0)) if int(ledger.get("day", 0)) >= day else 0
	var left := maxi(0, int(def["perDay"]) - bought)
	var lock := ""
	if alliance_level < int(def["level"]):
		lock = "level"
	elif left == 0:
		lock = "sold"
	elif sparks(state) < int(def["price"]):
		lock = "sparks"
	return {"id": id, "price": int(def["price"]), "level": int(def["level"]), "left": left, "items": LiveModel.items(def["reward"]), "lock": lock}
