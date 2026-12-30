class_name SweepModel
extends RefCounted
## The army sweep on its way to the camp (GDD section 4.6), from the server's `sweep` in /v1/state: how long is left, what each order costs and
## how the fight would look. Pure. The server settles the sweep when it arrives; its report carries `sweep` ({choice, stolen}).

const CHOICES: Array[String] = ["defend", "hide", "move"]
const NEEDED: Array[String] = ["warnAt", "arriveAt"]

## The sweep as the server sent it, or {} when none is in sight (or the shape is wrong).
static func parse(v: Variant) -> Dictionary:
	if not v is Dictionary:
		return {}
	for key in NEEDED:
		if not WireCheck.is_num(v.get(key)):
			return {}
	for key: String in ["force", "moveCost", "hideLoss", "defeatLoss"]:
		if not v.get(key) is Dictionary:
			return {}
	return (v as Dictionary).duplicate(true)

static func ms_left(sweep: Dictionary, now_ms: int) -> int:
	return maxi(0, int(sweep.get("arriveAt", 0)) - now_ms)

static func showing(sweep: Dictionary, now_ms: int) -> bool:
	return not sweep.is_empty() and ms_left(sweep, now_ms) > 0

## The order given, or "" (the camp then hides).
static func order(sweep: Dictionary) -> String:
	var choice: Variant = sweep.get("choice")
	return choice if choice is String and CHOICES.has(choice) else ""

static func banner_text(sweep: Dictionary, now_ms: int) -> String:
	if not showing(sweep, now_ms):
		return ""
	var time := Fmt.duration(ms_left(sweep, now_ms))
	if order(sweep) == "":
		return Loc.t("sweep.banner", {"time": time})
	return Loc.t("sweep.bannerOrder", {"order": Loc.t("sweep.%s.done" % order(sweep)), "time": time})

static func total(troops: Dictionary) -> int:
	var n := 0
	for id: Variant in troops:
		n += maxi(0, int(troops[id]))
	return n

## The friends' fighters who stand guard in the camp at `at` (epoch ms), from the base's `guards`.
static func guards(state: Dictionary, at: float) -> int:
	var n := 0
	for g: Variant in state.get("guards", []) if state.get("guards") is Array else []:
		if g is Dictionary and at >= float(g["from"]) and at < float(g["until"]):
			n += total(g["troops"])
	return n

## "good", "even" or "bad": how a stand in the camp looks, by the numbers and the cover of its own rocks. A guide, not a promise.
static func odds(sweep: Dictionary, home: Dictionary) -> String:
	var them := total(sweep.get("force", {}))
	if them == 0:
		return "good"
	var share := float(total(home)) * 1.12 * (1.0 + Balance.lesson_bonus("defence")) / float(them)
	return "good" if share >= 1.12 else ("even" if share >= 0.9 else "bad")

## The amounts of a Resources table that are above zero, as [{id, amount}] in the kit's order.
static func amounts(table: Dictionary) -> Array:
	var out: Array = []
	for id: String in MissionsModel.RESOURCE_IDS:
		var n := int(table.get(id, 0))
		if n > 0:
			out.append({"id": id, "amount": n})
	return out

static func can_pay(cost: Dictionary, have: Dictionary) -> bool:
	for item: Dictionary in amounts(cost):
		if float(have.get(item["id"], 0.0)) < float(item["amount"]):
			return false
	return true

static func moved_days() -> int:
	return int(Balance.data()["sweeps"]["movedCalmMs"]) / 86400000
