class_name ItemModel
extends RefCounted
## The speed-ups a player keeps in the bag (rules items.ts, jobs.ts): what each takes off which job, what runs now, and the choice that
## finishes a job with the least waste. The numbers come from the exported balance; the server decides what is spent. Pure.

## Each kind's colour and small icon.
const COLORS := {"any": Color("d79a2b"), "build": Color("a8632f"), "train": Color("6f8a35"), "heal": Color("b0452f"), "study": Color("3f7f8c"), "march": Color("7a4fa3")}
const ICONS := {"any": "hourglass", "build": "hammer", "train": "train", "heal": "wounded", "study": "book", "march": "marches"}
## The state's field for each job.
const FIELDS := {"upgrade": "queue", "upgrade2": "queue2", "training": "training", "healing": "healing", "study": "study"}
const MINUTE_MS := 60_000.0

static func ids() -> Array:
	return Balance.data()["items"]["ids"]

static func kind(id: String) -> String:
	return String(Balance.data()["items"]["table"][id]["kind"])

static func ms(id: String) -> float:
	return float(Balance.data()["items"]["table"][id]["minutes"]) * MINUTE_MS

static func is_item(id: String) -> bool:
	return (Balance.data()["items"]["table"] as Dictionary).has(id)

## The one thing that hurries a march, and how many the base holds.
static func march_item() -> String:
	return String(Balance.data()["items"]["march"])

static func march_items(state: Dictionary) -> int:
	return int((state["items"] as Dictionary).get(march_item(), 0)) if state.get("items") is Dictionary else 0

static func works_on(id: String, job: String) -> bool:
	return (Balance.data()["items"]["worksOn"][kind(id)] as Array).has(job)

static func icon(id: String) -> String:
	return ICONS[kind(id)]

static func name_of(id: String) -> String:
	return Loc.t("item." + kind(id))

## "15 min", "3 h".
static func time_text(id: String) -> String:
	var share: Variant = (Balance.data()["items"]["table"][id] as Dictionary).get("share")
	if WireCheck.is_num(share):
		return Loc.t("item.share", {"percent": Fmt.amount(Fmt.lang(), roundi(float(share) * 100.0))})
	return Fmt.duration(ms(id))

## The bag of a base's state: {item id: count}, known items only.
static func bag(state: Dictionary) -> Dictionary:
	var out := {}
	var held: Variant = state.get("items")
	if held is Dictionary:
		for id: String in ids():
			if int(held.get(id, 0)) > 0:
				out[id] = int(held[id])
	return out

## The items of `held` that work on `job`, the longest first.
static func useful(held: Dictionary, job: String) -> Array:
	return _spending_order(held.keys().filter(func(id: String) -> bool: return int(held[id]) > 0 and works_on(id, job)))

## Long ones first, and of the same length the ones that fit fewer jobs.
static func _spending_order(list: Array) -> Array:
	var works: Dictionary = Balance.data()["items"]["worksOn"]
	var all := ids()
	var out := list.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool:
		if ms(a) != ms(b):
			return ms(a) > ms(b)
		if (works[kind(a)] as Array).size() != (works[kind(b)] as Array).size():
			return (works[kind(a)] as Array).size() < (works[kind(b)] as Array).size()
		return all.find(a) < all.find(b))
	return out

## The speed-ups that finish `left_ms` of `job` with the least waste (rules bestItems; golden cases in data/display-fixtures.json).
static func best(held: Dictionary, job: String, left_ms: float) -> Dictionary:
	var list := useful(held, job)
	var out := {}
	var left := left_ms
	for id: String in list:
		var n := mini(int(held[id]), floori(maxf(0.0, left) / ms(id)))
		if n > 0:
			out[id] = n
			left -= n * ms(id)
	if left > 0.0:
		for i in range(list.size() - 1, -1, -1):
			var id: String = list[i]
			if int(out.get(id, 0)) < int(held[id]) and ms(id) >= left:
				out[id] = int(out.get(id, 0)) + 1
				return out
		for id: String in list:
			out[id] = int(held[id])
	return out

static func total_ms(picked: Dictionary) -> float:
	var sum := 0.0
	for id: String in picked:
		sum += ms(id) * int(picked[id])
	return sum

## Everything that runs now: [{job, started, ends, title, building}], in the order of the rules.
static func running(state: Dictionary, now: float) -> Array:
	var out: Array = []
	for job: String in FIELDS:
		var j: Variant = state.get(FIELDS[job])
		if not j is Dictionary or float(j["endsAt"]) <= now:
			continue
		var title := Loc.t("speed.job." + job)
		if j.has("building"):
			title = "%s · %s" % [Loc.t("building.%s.name" % j["building"]), Loc.t("panel.level", {"level": Fmt.amount(Fmt.lang(), int(j["toLevel"]))})]
		elif job == "study" and j.has("lesson"):
			title = Loc.t("lesson.%s.name" % j["lesson"])
		out.append({"job": job, "started": float(j.get("startedAt", j["endsAt"])), "ends": float(j["endsAt"]), "title": title})
	return out

## The items of a reward as reward entries ({"kind": "item", "id", "amount"}).
static func entries(items: Variant) -> Array:
	var out: Array = []
	if items is Dictionary:
		for id: String in ids():
			if int(items.get(id, 0)) > 0:
				out.append({"kind": "item", "id": id, "amount": int(items[id])})
	return out
