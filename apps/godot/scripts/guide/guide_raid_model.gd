class_name GuideRaidModel
extends RefCounted
## The first raid of the guided opening, a colonial patrol,, as the server fought it (`guide_next` on the raid step answers `raid`:
## {held, battle}). Pure: the picture plays what the server decided. The raiders, the rounds and the kills all come from the
## battle, so a base that did not hold is shown as not holding. Nothing here is random.

## Seconds between two raiders' steps toward the wall.
const STEP_S := 0.6
## Seconds one raider takes to walk in from the edge to its place before the wall.
const WALK_S := 1.6
## Seconds one round of the fight takes on the picture.
const ROUND_S := 1.1
## Seconds between two raiders falling within one round.
const FALL_GAP_S := 0.25
## Seconds the picture holds on the last beat before the outcome shows.
const HOLD_S := 0.6
## The most home soldiers the picture draws; with more, each drawn one stands for several.
const MAX_HOME := 6

## Whether the base held: some home troops still stand (the server's `held`).
static func held(raid: Dictionary) -> bool:
	return bool(raid.get("held", false))

## The battle inside the raid reply ({} when missing).
static func battle(raid: Dictionary) -> Dictionary:
	var b: Variant = raid.get("battle")
	return b if b is Dictionary else {}

static func _rounds(raid: Dictionary) -> Array:
	var rounds: Variant = battle(raid).get("rounds")
	return rounds if rounds is Array else []

## The units in a troops record ({infantry: n, ...}) added up.
static func _count(troops: Variant) -> int:
	if not (troops is Dictionary):
		return 0
	var n := 0
	for id: Variant in troops:
		n += int(troops[id])
	return n

## Raiders killed in round `index` (0-based), from the server's round record.
static func _round_kills(raid: Dictionary, index: int) -> int:
	var round_info: Variant = _rounds(raid)[index]
	return _count(round_info.get("attackerKilled")) if round_info is Dictionary else 0

## Home soldiers the picture draws for `home` soldiers at home.
static func home_drawn(home: int) -> int:
	return clampi(home, 0, MAX_HOME)

## Home soldiers killed in all rounds.
static func _defenders_killed(raid: Dictionary) -> int:
	var total := 0
	for round_info: Variant in _rounds(raid):
		if round_info is Dictionary:
			total += _count(round_info.get("defenderKilled"))
	return total

## Drawn home soldiers the fight takes down: the same share of them as the server's losses of `home`.
static func home_fallen(raid: Dictionary, home: int) -> int:
	if home <= 0:
		return 0
	var drawn := home_drawn(home)
	return mini(drawn, int(round(float(drawn) * float(_defenders_killed(raid)) / float(home))))

## Raiders killed in all rounds.
static func fallen(raid: Dictionary) -> int:
	var total := 0
	for i in _rounds(raid).size():
		total += _round_kills(raid, i)
	return total

## Raiders in the fight: those killed plus those still standing at the end.
static func raiders(raid: Dictionary) -> int:
	return fallen(raid) + _count(battle(raid).get("attackerSurvivors"))

## The raid as a battle report, for BattleScene: `home` infantry stood against the raiders; `wounded` of those put out of the fight came home.
static func report(raid: Dictionary, home: int, wounded: int) -> Dictionary:
	var out_of_fight := _defenders_killed(raid)
	return {
		"id": "", "result": "victory" if held(raid) else "defeat", "rounds": _rounds(raid).size(),
		"sent": {"infantry": home}, "defenders": {"infantry": raiders(raid)}, "defendersKilled": {"infantry": fallen(raid)},
		"lost": {"infantry": maxi(0, out_of_fight - wounded)}, "wounded": {"infantry": mini(wounded, out_of_fight)},
	}

## The line the card shows once the outcome is known.
static func outcome_key(raid: Dictionary) -> String:
	return "guide.raid.won" if held(raid) else "guide.raid.lost"

## The line under the outcome.
static func outcome_reason_key(raid: Dictionary) -> String:
	return "guide.raid.wonLine" if held(raid) else "guide.raid.lostLine"

## The beats in time order. Each is {at: seconds, kind, index}:
## - "enemy_walks": raider `index` steps toward the wall (every raider walks in first, one after the other);
## - "enemy_falls": raider `index` falls in a round of the fight (the falls go in the server's order);
## - "home_falls": drawn home soldier `index` falls in a round (the losses of the server's battle, spread over the rounds);
## - "holds" or "breaks" (index -1): the last beat, the wall held or the raiders got through.
static func beats(raid: Dictionary, home: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count := raiders(raid)
	if count == 0:
		return out
	for i in count:
		out.append({"at": STEP_S * i, "kind": "enemy_walks", "index": i})
	# The fight starts once the last raider is in place.
	var t := STEP_S * float(count - 1) + WALK_S
	var next := 0
	var home_total := home_fallen(raid, home)
	var defenders_total := _defenders_killed(raid)
	var defenders_cum := 0
	var home_next := 0
	for r in _rounds(raid).size():
		var kills := _round_kills(raid, r)
		for k in kills:
			out.append({"at": t + FALL_GAP_S * k, "kind": "enemy_falls", "index": next})
			next += 1
		# The home soldiers that fall this round: the share of the fallen that the round's own losses make up.
		var round_info: Variant = _rounds(raid)[r]
		if round_info is Dictionary:
			defenders_cum += _count(round_info.get("defenderKilled"))
		var target := 0
		if defenders_total > 0:
			target = int(round(float(home_total) * float(defenders_cum) / float(defenders_total)))
		for j in range(home_next, target):
			out.append({"at": t + FALL_GAP_S * (kills + j - home_next), "kind": "home_falls", "index": j})
		home_next = target
		t += ROUND_S
	out.append({"at": t, "kind": "holds" if held(raid) else "breaks", "index": -1})
	return out

## Seconds from the first beat to the end of the picture: the last beat, then the hold.
static func duration(raid: Dictionary, home: int) -> float:
	var list := beats(raid, home)
	return float(list[-1]["at"]) + HOLD_S if not list.is_empty() else 0.0
