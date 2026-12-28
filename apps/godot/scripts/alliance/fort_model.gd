class_name FortModel
extends RefCounted
## The alliance's great fort of the week, from GET /v1/alliance/fort. Pure.

static func is_view(v: Variant) -> bool:
	return v is Dictionary and WireCheck.is_num(v.get("damage")) and v.get("parts") is Array and v.get("top") is Array and WireCheck.is_num(v.get("endsAt"))

## The damage the last part needs: the whole fort.
static func strength(view: Dictionary) -> int:
	var most := 1
	for p: Dictionary in view["parts"]:
		most = maxi(most, int(p["at"]))
	return most

static func fallen(view: Dictionary) -> bool:
	return int(view["damage"]) >= strength(view)

## "claimed", "ready" (it fell and the player helped), "watch" (it fell without them) or "standing".
static func part_state(view: Dictionary, part: Dictionary) -> String:
	if bool(part.get("claimed", false)):
		return "claimed"
	if not bool(part.get("fallen", false)):
		return "standing"
	return "ready" if int(view.get("mine", 0)) > 0 else "watch"

static func waiting(view: Dictionary) -> int:
	return (view["parts"] as Array).filter(func(p: Dictionary) -> bool: return part_state(view, p) == "ready").size() if is_view(view) else 0
