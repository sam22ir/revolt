class_name GuideModel
extends RefCounted
## The guided opening: which step the player is on, what the overlay shows, which plot it points at, and the intent each tap
## sends. A port of the stage order and the step checks in `packages/rules/src/guide.ts` (the checks are golden-tested against
## `data/guide-fixtures.json`). Pure: no nodes, no translation. The server decides every grant and every step (`guide_next` is
## refused until the base meets the step); the client sends `guide_next` once the state it was given meets the step.

const LOOT := ["crates", "sacks", "strongbox"]
const STEPS := ["loot", "hq", "supplies", "barracks", "train", "wall", "raid"]
## The steps that are built and trained through the normal queue; each waits for the base to meet it (`requirement_met`).
const BUILD_STEPS := ["hq", "supplies", "barracks", "train", "wall"]
## Infantry the train step needs (`GUIDE_RECRUITS` in packages/rules/src/data/guide.ts; the fixture carries it too).
const RECRUITS := 10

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

## Whether the base meets a build step (the port of `REQUIRED` in guide.ts). A step with no check (loot, raid) always passes.
## `levels` are the building levels (a missing building counts as level 0), `infantry` the infantry at home and on the way (infantry_coming).
static func requirement_met(step: String, levels: Dictionary, infantry: int) -> bool:
	match step:
		"hq":
			return _level(levels, "hq") >= 1
		"supplies":
			return _level(levels, "farm") >= 1 and _level(levels, "armory") >= 1
		"barracks":
			return _level(levels, "barracks") >= 1
		"train":
			return infantry >= RECRUITS
		"wall":
			return _level(levels, "watchtower") >= 1
	return true

## Whether the overlay sends `guide_next` now without a tap: a build step the base already meets.
static func can_advance(guide: Dictionary, levels: Dictionary, infantry: int) -> bool:
	return is_active(guide) and BUILD_STEPS.has(stage(guide)) and requirement_met(stage(guide), levels, infantry)

## The building the current step points the player at (the plot to tap), or "" for none. Supplies points at the farm, then the
## armory, whichever is still unbuilt.
static func target(guide: Dictionary, levels: Dictionary) -> String:
	match stage(guide):
		"hq":
			return "hq"
		"supplies":
			return "farm" if _level(levels, "farm") < 1 else "armory"
		"barracks", "train":
			return "barracks"
		"wall":
			return "watchtower"
	return ""

## What the card is about: the step, or for the supplies the building that is next, so one card asks for one thing.
static func subject(guide: Dictionary, levels: Dictionary) -> String:
	return target(guide, levels) if stage(guide) == "supplies" else stage(guide)

## The locale key of the current card's title and reason.
static func title_key(guide: Dictionary, levels: Dictionary = {}) -> String:
	return "guide.step.%s.title" % subject(guide, levels)

static func reason_key(guide: Dictionary, levels: Dictionary = {}) -> String:
	return "guide.step.%s.reason" % subject(guide, levels)

## The infantry at home and the infantry in the running batch: the train step counts both (guide.ts).
static func infantry_coming(state: Dictionary) -> int:
	var home: Variant = state.get("troops")
	var batch: Variant = state.get("training")
	var n := int(home.get("infantry", 0)) if home is Dictionary else 0
	if batch is Dictionary and batch.get("troop") == "infantry":
		n += int(batch.get("count", 0))
	return n

## The locale key of the button on the card, or "" when the step is done by tapping the scene or a plot. Only the raid has one.
static func action_key(guide: Dictionary) -> String:
	if stage(guide) == "raid":
		return "guide.action.defend"
	return ""

## The intent a loot pile sends.
static func loot_intent(item: String) -> Dictionary:
	return {"type": "guide_loot", "item": item}

## The intent that completes the current step.
static func next_intent(guide: Dictionary) -> Dictionary:
	return {"type": "guide_next", "step": stage(guide)}

static func skip_intent() -> Dictionary:
	return {"type": "guide_skip"}

## Vars for the "Step {step} of {total}" line.
static func progress_vars(guide: Dictionary) -> Dictionary:
	return {"step": step_number(guide), "total": total()}

static func _level(levels: Dictionary, id: String) -> int:
	return int(levels.get(id, 0))
