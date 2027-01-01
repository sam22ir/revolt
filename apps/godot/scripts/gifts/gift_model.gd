class_name GiftModel
extends RefCounted
## The gifts as the server says them (`gifts` of GET /v1/state, rules gifts.ts): the gift of the day, the villages' crate and the parcels.
## Counts what can be opened now by the synced clock. Pure.

static func parse(v: Variant) -> Dictionary:
	if not v is Dictionary or not v.get("daily") is Dictionary or not v.get("crate") is Dictionary or not v.get("parcels") is Array:
		return {}
	return v

## Whether today's gift can be taken. After the server's day has turned it can, whatever the last answer said.
static func daily_ready(g: Dictionary, now: float) -> bool:
	return not g.is_empty() and (bool(g["daily"]["ready"]) or now >= float(g.get("nextDayAt", INF)))

static func crate_left(g: Dictionary, now: float) -> float:
	return maxf(0.0, float(g["crate"]["readyAt"]) - now)

static func waiting(g: Dictionary, now: float) -> int:
	if g.is_empty():
		return 0
	return (1 if daily_ready(g, now) else 0) + (1 if crate_left(g, now) <= 0.0 else 0) + (g["parcels"] as Array).size()

## Each gift that can be opened now, as the intent asks for it, with its reward.
static func openable(g: Dictionary, now: float) -> Array:
	var out: Array = []
	if g.is_empty():
		return out
	for p: Dictionary in g["parcels"]:
		out.append({"pick": {"gift": "parcel", "id": String(p["id"])}, "reward": p["reward"]})
	if daily_ready(g, now):
		out.append({"pick": {"gift": "daily"}, "reward": g["daily"]["reward"]})
	if crate_left(g, now) <= 0.0:
		out.append({"pick": {"gift": "crate"}, "reward": g["crate"]["reward"]})
	return out

## The seven days as the strip shows them: [{day (1 to 7), reward, state: "taken" | "today" | "later"}].
static func week(g: Dictionary, now: float) -> Array:
	var table: Array = Balance.data()["gifts"]["daily"]
	var index := int(g["daily"]["index"])
	var ready := bool(g["daily"]["ready"])
	if not ready and now >= float(g.get("nextDayAt", INF)):
		index = (index + 1) % table.size()
		ready = true
	var out: Array = []
	for i in table.size():
		out.append({"day": i + 1, "reward": table[i], "state": "taken" if i < index or (i == index and not ready) else ("today" if i == index else "later")})
	return out

static func from_text(parcel: Dictionary) -> String:
	if String(parcel["from"]) == "neighbour" and parcel.get("camp") != null:
		return Loc.t("gifts.from.neighbour", {"camp": NeighbourModel.name_of(int(parcel["camp"]))})
	if String(parcel["from"]) == "member" and parcel.get("who") is String:
		# The friend's name is player text: after the words, never in a template.
		return "%s: %s" % [Loc.t("gifts.from.member"), parcel["who"]]
	return Loc.t("gifts.from." + String(parcel["from"]))

## The gifts without those of `picks` (GiftModel.openable's), as they are right after they were opened.
static func without(g: Dictionary, picks: Array, now: float) -> Dictionary:
	if g.is_empty():
		return g
	var out := g.duplicate(true)
	for pick: Dictionary in picks:
		match String(pick["gift"]):
			"daily":
				out["daily"]["ready"] = false
				if now >= float(out.get("nextDayAt", INF)):
					out["nextDayAt"] = now + 86_400_000.0
			"crate":
				out["crate"]["readyAt"] = now + float(Balance.data()["gifts"]["crateEveryMs"])
			"parcel":
				out["parcels"] = (out["parcels"] as Array).filter(func(p: Dictionary) -> bool: return String(p["id"]) != String(pick["id"]))
	return out
