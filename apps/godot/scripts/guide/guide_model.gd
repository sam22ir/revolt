class_name GuideModel
extends RefCounted
## The guided opening: which step the player is on, what the overlay shows, and the intent each tap sends. A port of the stage
## order in `packages/rules/src/guide.ts`. Pure: no nodes, no translation. The server decides every grant (the intents
## `guide_loot`, `guide_next` and `guide_skip`); the client only asks.

const LOOT := ["trees", "stones", "dirt", "water_can"]
const STEPS := ["loot", "hq", "housing", "supplies", "wall", "garrison", "raid"]

## {stage, loot} from a reply's "guide" entry, or {} when it is missing or malformed (then no guide is shown).
static func parse(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var stage: Variant = v.get("stage")
	if not (stage is String) or not (stage == "done" or STEPS.has(stage)):
		return {}
	var loot: Variant = v.get("loot")
	if not (loot is Array):
		return {}
	var items: Array[String] = []
	for item: Variant in loot:
		if not (item is String) or not LOOT.has(item):
			return {}
		if not items.has(item):
			items.append(item)
	return {"stage": stage, "loot": items}

## The stage, or "done" when there is no guide.
static func stage(guide: Dictionary) -> String:
	return String(guide.get("stage", "done"))

## Whether the opening still runs for this player.
static func is_active(guide: Dictionary) -> bool:
	return stage(guide) != "done" and STEPS.has(stage(guide))

## 1-based number of the current step (1 for the loot step, `total()` for the raid).
static func step_number(guide: Dictionary) -> int:
	return STEPS.find(stage(guide)) + 1

static func total() -> int:
	return STEPS.size()

static func loot_collected(guide: Dictionary, item: String) -> bool:
	return (guide.get("loot", []) as Array).has(item)

## Whether a loot pile can be tapped now: the loot step, a pile not yet collected.
static func can_tap_loot(guide: Dictionary, item: String) -> bool:
	return is_active(guide) and stage(guide) == "loot" and LOOT.has(item) and not loot_collected(guide, item)

## Whether the command post (the house) can be tapped now.
static func can_tap_house(guide: Dictionary) -> bool:
	return is_active(guide) and stage(guide) == "hq"

## The loot piles still to collect, in order.
static func loot_left(guide: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for item in LOOT:
		if not loot_collected(guide, item):
			out.append(item)
	return out

## Whether the step is past `step` (it has been completed), for the scene's stage-based pictures.
static func passed(guide: Dictionary, step: String) -> bool:
	if not is_active(guide):
		return STEPS.has(step)
	return STEPS.find(stage(guide)) > STEPS.find(step)

## The locale key of the current step's title and reason. Only the steps listed in STEPS have keys.
static func title_key(guide: Dictionary) -> String:
	return "guide.step.%s.title" % stage(guide)

static func reason_key(guide: Dictionary) -> String:
	return "guide.step.%s.reason" % stage(guide)

## The locale key of the button on the card, or "" when the step is done by tapping the scene (loot, house) or by the raid.
static func action_key(guide: Dictionary) -> String:
	match stage(guide):
		"housing", "supplies", "wall":
			return "guide.action.build"
		"garrison":
			return "guide.action.train"
		"raid":
			return "guide.action.defend"
	return ""

## The intent a loot pile sends.
static func loot_intent(item: String) -> Dictionary:
	return {"type": "guide_loot", "item": item}

## The intent that completes the current step (not the loot, not the house tap of the HQ step, which sends it too).
static func next_intent(guide: Dictionary) -> Dictionary:
	return {"type": "guide_next", "step": stage(guide)}

static func skip_intent() -> Dictionary:
	return {"type": "guide_skip"}

## Vars for the "Step {step} of {total}" line.
static func progress_vars(guide: Dictionary) -> Dictionary:
	return {"step": step_number(guide), "total": total()}
