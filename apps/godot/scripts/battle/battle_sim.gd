class_name BattleSim
extends RefCounted
## The fight of the battle picture, worked out step by step before it is shown: who runs to which cover, who rises to fire and at whom, who
## is hit, when they move up, who blows the gate, who meets whom in the charge, and who leaves the field. The report already says who wins
## and how many fall (BattleCast); this decides only when and by whose shot. The dice are seeded by the report, so it is the same fight
## every time it is watched. Pure: nothing here draws.

const STEP := 0.05
## How fast they run and creep, units of the picture a second where things are their full size.
const RUN := 190.0
const CREEP := 105.0
## Seconds of each movement (the clips' frames over their speed).
const SHOOT_S := 0.846
const SHOT_AT := 0.44
const FIRE_S := 0.667
const FIRE_AT := 0.3
const RELOAD_S := 0.667
const STRIKE_S := 0.667
const STRIKE_AT := 0.37
const HIT_S := 0.417
const FALL_S := 0.667
const THROW_S := 0.667
const THROW_AT := 0.34
const ORDER_S := 0.64
const PLANT_S := 0.8
const RISE_S := 1.0
const FLIGHT_S := 0.8
## Where the end of the rifle and the middle of the body are from the feet, for ours; the other side's mirror across the field.
const MUZZLE_LOW := Vector2(28, -59)
const MUZZLE_HIGH := Vector2(28, -72)
const THEIR_MUZZLE_LOW := Vector2(-28, -18)
const THEIR_MUZZLE_HIGH := Vector2(-28, -31)
const BODY_LOW := Vector2(0, -37)
const BODY_HIGH := Vector2(0, -54)
## Behind a piece of cover, and where along it.
const BEHIND := Vector2(-16, 21)
const SEATS := {"wide": [0.0, -48.0, 48.0], "short": [-25.0, 25.0]}
## Where those who come second to someone already fighting stand, from the middle of that fight: round it, with room to fire past.
const ROUND: Array[Vector2] = [Vector2(-74, 40), Vector2(36, 62), Vector2(-112, 6), Vector2(92, 44), Vector2(-34, 84), Vector2(-150, 50)]
## How near two who fight hand to hand stand, from the middle between them.
const CLOSE := Vector2(20, -16)

var rng := RandomNumberGenerator.new()
var place := ""
var ground: Dictionary = {}
var win := true
var tactic := ""
var posture := ""
## Ours hold the ground and the others come (an army sweep on the camp).
var held := false
var soldiers: Array = []
var covers: Array = []
var shots: Array = []
var blasts: Array = []
var throws: Array = []
var smokes: Array = []
var blows: Array = []
var shouts: Array = []
## When each part begins: fight, bound, second, charge, melee, end.
var at := {}
var _t := 0.0
## Shots, blows and throws on their way: [time, soldier, what].
var _due: Array = []
## When someone of each side must be put out of the fight, soonest first.
var _toll := {"ours": [], "theirs": []}
## The saboteur who blows the gate, or -1.
var _gate_man := -1
var _charged := false
var _second := false

func run(cast: Array, seed_: int) -> void:
	rng.seed = seed_
	var few := maxi(_side(cast, "ours").size(), _side(cast, "theirs").size()) <= 4
	for c: Dictionary in cast:
		var s := c.duplicate()
		s.merge({"at": Vector2.ZERO, "moves": [], "until": 0.0, "down": -1.0, "seat": Vector2.ZERO, "cover": -1, "clip": "stand", "beats": rng.randi_range(0, 2), "i": soldiers.size(), "foe": -1, "gone": false, "size": 1.0 if c["lead"] else rng.randf_range(0.95, 1.03), "tint": rng.randf()})
		soldiers.append(s)
	_lay_cover()
	_times(few)
	_take_places()
	var end := float(at["end"]) + 4.0
	while _t < end:
		_lead_on()
		_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		while not _due.is_empty() and float(_due[0][0]) <= _t:
			_happen(_due.pop_front())
		for s: Dictionary in soldiers:
			if _t >= float(s["until"]) and float(s["down"]) < 0.0 and not s["gone"]:
				_next(s)
		if _t < float(at["end"]):
			_overdue()
		_t += STEP

# --- the ground -----------------------------------------------------------------------------------------------------------------------

func _attackers() -> String:
	return "theirs" if held else "ours"

func _line(side: String, second: bool) -> float:
	if second and side == _attackers():
		return float(ground["mid"])
	return float(ground[side])

func _lay_cover() -> void:
	var wide_first := rng.randf() < 0.5
	for line: String in ["theirs", "mid", "ours"]:
		var kinds: Array = ground["cover"][line]
		var side := line if line != "mid" else _attackers()
		var shift := 14.0 if side == "theirs" else -14.0
		for i in 3:
			var wide := i != 1 or wide_first
			var piece := String(kinds[0 if wide else 1])
			var spot := BattlePlaces.on_line(float(ground[line]), [-0.72, 0.02, 0.74][i] + rng.randf_range(-0.05, 0.05)) + Vector2(shift, rng.randf_range(-9, 9))
			covers.append({"piece": _either(piece), "at": spot, "side": side, "line": line, "wide": wide})
		# A second row behind theirs and behind our first, in the gaps.
		if line != "mid":
			for u: float in [-0.34, 0.4]:
				covers.append({"piece": _either(String(kinds[1])), "at": BattlePlaces.on_line(float(ground[line]) + (62.0 if line == "ours" else -58.0), u + rng.randf_range(-0.05, 0.05)) + Vector2(shift, 0), "side": side, "line": line, "wide": false})

## Stones come in two shapes of each.
func _either(piece: String) -> String:
	return piece + "_b" if piece.begins_with("boulder") and rng.randf() < 0.5 else piece

func _behind(side: String) -> Vector2:
	return BEHIND if side == "ours" else -BEHIND

## Gives every one of a side still on their feet a place on a line: those who lead in the middle of it, scouts on the flank.
func _seat(side: String, second: bool) -> void:
	var line := "mid" if second and side == _attackers() else side
	var seats := []
	for i in covers.size():
		var c: Dictionary = covers[i]
		if c["line"] != line:
			continue
		for along: float in SEATS["wide" if c["wide"] else "short"]:
			seats.append([c["at"] + (Vector2(along, along * 0.24) + _behind(side)) * BattlePlaces.depth(place, c["at"].y), i])
	var y := _line(side, second)
	# The middle of the front row first.
	seats.sort_custom(func(a: Array, b: Array) -> bool: return _far(a[0], y) < _far(b[0], y))
	var flank := 0
	var lead := 0
	var spare := 0
	for s: Dictionary in _side(soldiers, side):
		if s["role"] == "flank":
			if second:
				continue
			# Out to the sides and ahead of the line, where they see past the cover.
			var out := 1.0 if flank % 2 == 0 else -1.0
			s["seat"] = BattlePlaces.on_line(lerpf(float(ground["ours"]), float(ground["mid"]), 0.35 + 0.22 * (flank / 2)), out * (1.06 - 0.1 * (flank / 2)))
			s["cover"] = -1
			flank += 1
			continue
		if seats.is_empty():
			# No room left: a second row, spread along the line, each in the gap between two before them.
			var row := 1.0 + 0.55 * float(spare / 5)
			s["seat"] = BattlePlaces.on_line(y + (82.0 if side == "ours" else -84.0) * row, -0.8 + 0.4 * (spare % 5) + 0.2 * (spare / 5 % 2)) + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9))
			s["cover"] = -1
			spare += 1
			continue
		var pick: Array = seats.pop_at(mini(lead, seats.size() - 1)) if s["role"] == "lead" else seats.pop_front()
		lead += 1 if s["role"] == "lead" else 0
		s["seat"] = pick[0]
		s["cover"] = pick[1]

static func _far(p: Vector2, y: float) -> float:
	return absf(p.x - BattlePlaces.MID_X) + absf(p.y - y) * 2.2

static func _side(list: Array, side: String) -> Array:
	return list.filter(func(s: Dictionary) -> bool: return s["side"] == side)

func _standing(side: String) -> Array:
	return soldiers.filter(func(s: Dictionary) -> bool: return s["side"] == side and float(s["down"]) < 0.0 and not s["gone"])

# --- the plan ------------------------------------------------------------------------------------------------------------------------

func _times(few: bool) -> void:
	var come: float = {"ambush": 2.5, "night": 2.9}.get(tactic, 2.2)
	at["fight"] = come
	at["bound"] = come + (2.4 if few else 3.1)
	at["second"] = float(at["bound"]) + 1.5
	at["charge"] = float(at["second"]) + (2.0 if few else 2.8)
	# A saboteur needs time to reach the gate.
	if win and not held and bool(ground.get("gate", false)):
		for s: Dictionary in soldiers:
			if s["role"] == "sapper" and (_gate_man < 0 or not s["falls"]):
				_gate_man = s["i"]
				if not s["falls"]:
					break
	if _gate_man >= 0:
		at["charge"] = float(at["second"]) + 4.4
	at["melee"] = float(at["charge"]) + 1.1
	at["end"] = float(at["melee"]) + (1.5 if few else 2.3)
	for side: String in ["ours", "theirs"]:
		var falls := _side(soldiers, side).filter(func(s: Dictionary) -> bool: return s["falls"])
		var from := float(at["fight"]) + 0.5
		var to := float(at["end"]) - 0.15
		for i in falls.size():
			# Those who lose the ground hold most of it until the charge.
			var share := (float(i) + rng.randf_range(0.3, 0.9)) / falls.size()
			_toll[side].append(lerpf(from, to, pow(share, 0.62) if (side == "ours") != win else share))
		# Who leads them falls last, as it is decided.
		if falls.any(func(s: Dictionary) -> bool: return s["lead"]):
			_toll[side][-1] = float(at["end"]) - 0.1

func _take_places() -> void:
	_seat("ours", false)
	_seat("theirs", false)
	var fight := float(at["fight"])
	for s: Dictionary in soldiers:
		var ours: bool = s["side"] == "ours"
		var seat: Vector2 = s["seat"]
		var late := rng.randf_range(0.0, 0.35)
		if ours and tactic == "ambush":
			# Already there, and still.
			s["at"] = seat
			_play(s, "crouch", fight - 0.15 + rng.randf_range(0.0, 0.12))
			# They all rise and fire at once.
			s["beats"] = 1
		elif ours and held:
			s["at"] = seat
			_play(s, "crouch", fight - 0.5 + late)
		elif not ours and not held and posture == "dug_in":
			s["at"] = seat
			_play(s, "crouch", 0.9 + late * 2.0)
		elif not ours and not held and (tactic == "ambush" or posture == "moving"):
			# On the march, in a line across the field, when it starts.
			var i: int = s["i"]
			var road := BattlePlaces.on_line(lerpf(float(ground["theirs"]), float(ground["mid"]), 0.45), 0.9 - 1.7 * float(i % 9) / 9.0) + Vector2(0, -26.0 if i % 2 == 0 else 8.0)
			s["at"] = road + Vector2(250, -150)
			_go(s, road, 0.0, (fight - 0.3) / maxf((road - s["at"]).length(), 1.0))
			s["until"] = fight - 0.3 + late * 0.5
			_wait_to(s)
			_go(s, seat, 0.0)
		elif not ours and not held:
			# At rest behind their line, until someone sees us.
			s["at"] = seat + Vector2(rng.randf_range(-34, 34), rng.randf_range(-46, -14))
			_play(s, "stand", fight - 0.75 + late)
			_go(s, seat, 0.0)
		else:
			# They come on from their own edge.
			var from := seat + (Vector2(-95, 330) if ours else Vector2(110, -330))
			s["at"] = from
			s["until"] = late
			_wait_to(s)
			_go(s, seat, 0.0, (fight - 0.1 - late - rng.randf_range(0.0, 0.25)) / (seat - from).length())
	match tactic if not held else "held":
		"ambush":
			shouts.append([fight - 0.3, "ambush"])
		"held":
			shouts.append([0.5, "cover"])
		_:
			shouts.append([fight - 0.8, "spotted" if posture != "dug_in" else "cover"])

# --- orders -------------------------------------------------------------------------------------------------------------------------

## What the whole side is told to do as each part begins.
func _lead_on() -> void:
	var side := _attackers()
	if not _second and _t >= float(at["bound"]):
		_second = true
		_seat(side, true)
		var i := 0
		for s: Dictionary in _standing(side):
			if s["role"] == "flank":
				continue
			# By halves: one moves while the other fires.
			s["bound"] = _t + (0.0 if i % 2 == 0 else 0.85) + rng.randf_range(0.0, 0.15)
			i += 1
		if not held:
			shouts.append([_t, "forward"])
		if _gate_man >= 0:
			for k in 5:
				smokes.append({"at": float(at["second"]) + 0.1 + k * 0.16, "pos": BattlePlaces.on_line(lerpf(float(ground["mid"]), float(ground["theirs"]), 0.25 + 0.17 * k), -0.98 + 0.16 * k)})
	if not _charged and _t >= float(at["charge"]) - ORDER_S * 0.7:
		_charged = true
		for s: Dictionary in _standing(side):
			if s["role"] == "lead":
				_stop(s)
				_play(s, "order", ORDER_S)
		shouts.append([float(at["charge"]) - 0.1, "charge" if not held else "hold"])
		_pair(side)

## Who runs at whom: everyone on the line, nearest first.
func _pair(side: String) -> void:
	var other := "theirs" if side == "ours" else "ours"
	var free := _standing(other)
	for s: Dictionary in _standing(side):
		if s["role"] == "flank" or s["i"] == _gate_man:
			continue
		if free.is_empty():
			free = _standing(other)
			if free.is_empty():
				return
		var best: Dictionary = free[0]
		for f: Dictionary in free:
			if s["lead"] and f["lead"]:
				best = f
				break
			if _now(f).distance_squared_to(_now(s)) < _now(best).distance_squared_to(_now(s)):
				best = f
		free = free.filter(func(f: Dictionary) -> bool: return f["i"] != best["i"])
		s["foe"] = best["i"]
		if int(best["foe"]) < 0:
			best["foe"] = s["i"]
			# They meet a little before the line that is attacked.
			var ahead := 52.0 if side == "ours" else -52.0
			var meet: Vector2 = best["seat"] + Vector2(-0.35 * ahead + rng.randf_range(-14, 14), ahead + rng.randf_range(-16, 16))
			best["meet"] = meet
		s["charge"] = float(at["charge"]) + rng.randf_range(0.0, 0.22)
		best["charge"] = float(at["charge"]) + 0.3 + rng.randf_range(0.0, 0.2)

# --- each one ---------------------------------------------------------------------------------------------------------------------

func _next(s: Dictionary) -> void:
	if _t >= float(at["end"]):
		_finish(s)
		return
	if s.has("charge") and _t >= float(s["charge"]) - 0.02:
		_close_in(s)
		return
	if s["i"] == _gate_man and _second and not s.has("set") and _t >= float(at["second"]):
		_to_the_gate(s)
		return
	if s.has("bound") and _t >= float(s["bound"]):
		s.erase("bound")
		_go(s, s["seat"], 0.0)
		return
	if (s["at"] as Vector2).distance_to(s["seat"]) > 4.0 and not s.has("meet"):
		_go(s, s["seat"], 0.0)
		return
	# From behind cover: down, up and fire, down, and the bolt every few shots.
	var calm := clampf(soldiers.size() / 14.0, 0.45, 1.25)
	if s["role"] == "sapper" or (s["kind"] in ["fighter", "legion"] and rng.randf() < 0.10):
		if _may_throw(s):
			_play(s, "throw", THROW_S)
			_due.append([_t + THROW_AT, s, "throw"])
			s["thrown"] = true
			return
	match int(s["beats"]) % 3:
		0:
			_play(s, "crouch", rng.randf_range(0.35, 1.15) * calm)
		1:
			_play(s, "shoot", SHOOT_S)
			_due.append([_t + SHOT_AT, s, "shot"])
		2:
			_play(s, "reload", RELOAD_S * (1.0 if rng.randf() < 0.6 else 2.0))
	s["beats"] = int(s["beats"]) + 1

func _may_throw(s: Dictionary) -> bool:
	if s.has("thrown") or _t < float(at["fight"]) + 0.6 or _t > float(at["charge"]) - 1.3 or soldiers.size() < 8:
		return false
	return _recent(throws, 1.1) == 0

func _recent(list: Array, seconds: float) -> int:
	return list.filter(func(e: Dictionary) -> bool: return float(e["at"]) > _t - seconds).size()

func _to_the_gate(s: Dictionary) -> void:
	s["set"] = true
	var gate: Vector2 = ground["blast"]
	var edge := BattlePlaces.on_line(lerpf(float(ground["theirs"]), float(ground["mid"]), 0.3), -1.0)
	var foot := gate + Vector2(-26, 52)
	var fast := 1.0 / (RUN * 1.3)
	_go(s, edge, 0.0, fast)
	_go(s, Vector2(edge.x + 40, foot.y + 46), 0.0, fast)
	_go(s, foot, 0.0, fast)
	_play(s, "plant", PLANT_S)
	var away := foot + Vector2(-122, 44)
	_go(s, away, 0.0, fast)
	var boom := float(s["until"]) + 0.25
	_play(s, "crouch", 1.4)
	blasts.append({"at": boom, "pos": gate, "gate": true, "from": "sapper"})
	shouts.append([boom + 0.05, "gate"])
	_due.append([boom, s, "gate"])
	# The charge waits for the gate.
	var late := boom + 0.45 - float(at["charge"])
	if late > 0.0:
		for part: String in ["charge", "melee", "end"]:
			at[part] = float(at[part]) + late
		for side: String in _toll:
			if not _toll[side].is_empty() and _side(soldiers, side).any(func(x: Dictionary) -> bool: return x["lead"] and x["falls"]):
				_toll[side][-1] = float(at["end"]) - 0.1
	s["seat"] = away

## Hand to hand, or as near to it as there are enemies.
func _close_in(s: Dictionary) -> void:
	var foe := _foe(s)
	if foe.is_empty() or float(foe["down"]) >= 0.0 or foe["gone"]:
		foe = _nearest(s)
		s["foe"] = foe.get("i", -1)
	if foe.is_empty():
		_play(s, "stand", 0.3)
		return
	var ours: bool = s["side"] == "ours"
	var second: bool = int(foe["foe"]) != int(s["i"])
	var meet: Vector2 = s.get("meet", foe.get("meet", foe["at"] + (CLOSE if not ours else -CLOSE)))
	var spot := meet + (-CLOSE if ours else CLOSE)
	if second:
		if int(s.get("with", -1)) != int(foe["i"]):
			s["with"] = foe["i"]
			s["round"] = int(foe.get("others", 0))
			foe["others"] = int(foe.get("others", 0)) + 1
		var out := ROUND[int(s["round"]) % ROUND.size()]
		spot = meet + (out if ours else -out)
	if (s["at"] as Vector2).distance_to(spot) > 14.0:
		_go(s, spot, 0.0, 1.0 / (RUN * 1.25))
		return
	if second or rng.randf() < 0.14:
		_play(s, "fire", FIRE_S)
		_due.append([_t + FIRE_AT, s, "shot"])
		return
	if rng.randf() < 0.24:
		_play(s, "stand", rng.randf_range(0.1, 0.3))
		return
	_play(s, "strike", STRIKE_S)
	_due.append([_t + STRIKE_AT, s, "blow"])

func _foe(s: Dictionary) -> Dictionary:
	return soldiers[s["foe"]] if int(s["foe"]) >= 0 else {}

func _nearest(s: Dictionary) -> Dictionary:
	var best := {}
	for f: Dictionary in _standing("theirs" if s["side"] == "ours" else "ours"):
		if best.is_empty() or _now(f).distance_squared_to(_now(s)) < _now(best).distance_squared_to(_now(s)):
			best = f
	return best

## It is over: those who hold the ground go forward and cheer, the others leave it.
func _finish(s: Dictionary) -> void:
	var ours: bool = s["side"] == "ours"
	if s.has("over"):
		if ours == win:
			_play(s, "cheer", 30.0)
		else:
			s["gone"] = true
		return
	s["over"] = true
	if ours == win:
		var ahead := Vector2(0, -rng.randf_range(20, 64)) if ours else Vector2(0, rng.randf_range(14, 44))
		_go(s, (s["at"] as Vector2) + ahead + Vector2(rng.randf_range(-14, 14), 0), 0.0)
	else:
		s["until"] = _t + rng.randf_range(0.0, 0.3)
		_wait_to(s)
		_go(s, (s["at"] as Vector2) + (Vector2(-150, 460) if ours else Vector2(190, -400)), 0.0, 1.0 / (RUN * 1.35))

# --- what happens --------------------------------------------------------------------------------------------------------------------

func _happen(what: Array) -> void:
	var s: Dictionary = what[1]
	if float(s["down"]) >= 0.0 and what[2] != "gate" and what[2] != "land":
		return
	match String(what[2]):
		"shot":
			_shoot(s, what[0])
		"blow":
			_strike(s, what[0])
		"throw":
			var ours: bool = s["side"] == "ours"
			var to := BattlePlaces.on_line(_line("theirs" if ours else "ours", _second), rng.randf_range(-0.8, 0.8)) + Vector2(0, 24.0 if ours else -30.0)
			# What stands on their ground and can be blown open is the saboteurs' first aim.
			if ours and win and not held and ground.has("blast") and not ground.get("gate", false) and not blasts.any(func(b: Dictionary) -> bool: return b.get("big", false)):
				to = ground["blast"]
			var land := float(what[0]) + FLIGHT_S
			throws.append({"at": what[0], "from": (s["at"] as Vector2) + Vector2(14.0 if ours else -14.0, -70.0), "to": to, "fire": true})
			_due.append([land, {"side": s["side"], "to": to, "down": -1.0}, "land"])
			blasts.append({"at": land, "pos": to, "gate": false, "big": to == ground.get("blast", Vector2.INF)})
		"land":
			_shake_up(s["to"], 74.0, "theirs" if s["side"] == "ours" else "ours")
		"gate":
			_shake_up((ground["blast"] as Vector2) + Vector2(0, 90), 190.0, "theirs")

## Near a blast: the next who must fall, fall; the others are thrown off their feet for a moment.
func _shake_up(at_: Vector2, r: float, side: String) -> void:
	var felled := 0
	for s: Dictionary in _standing(side):
		if _now(s).distance_to(at_) > r or s["i"] == _gate_man:
			continue
		if felled < 2 and _owed(side, 1.6) and _may_fall(s):
			_fall(s)
			felled += 1
		else:
			_stop(s)
			_play(s, "hit", HIT_S)

func _owed(side: String, early: float) -> bool:
	return not _toll[side].is_empty() and float(_toll[side][0]) <= _t + early

func _may_fall(s: Dictionary) -> bool:
	if not s["falls"] or float(s["down"]) >= 0.0 or (s["i"] == _gate_man and _t < float(at["charge"])):
		return false
	# Who leads is the last of theirs.
	return not s["lead"] or _toll[s["side"]].size() == 1

func _up(s: Dictionary) -> bool:
	return not (s["clip"] in ["crouch", "reload", "plant"])

func _shoot(s: Dictionary, when: float) -> void:
	var ours: bool = s["side"] == "ours"
	var other := "theirs" if ours else "ours"
	var low: bool = s["clip"] == "shoot"
	var size := BattlePlaces.depth(place, (s["at"] as Vector2).y)
	var muzzle := MUZZLE_LOW if low else MUZZLE_HIGH
	if not ours:
		muzzle = THEIR_MUZZLE_LOW if low else THEIR_MUZZLE_HIGH
	var from: Vector2 = s["at"] + muzzle * size
	var foes := _standing(other)
	if foes.is_empty():
		return
	if _owed(other, 0.1):
		# A scout's shot tells first: they look for whoever shows themselves.
		for f: Dictionary in _mixed(foes):
			if _may_fall(f) and (_up(f) or float(_toll[other][0]) < _t - 0.5):
				shots.append({"at": when, "from": from, "to": _body(f), "side": s["side"], "what": "hit", "cover": -1})
				_fall(f)
				return
	var f: Dictionary = foes[rng.randi_range(0, foes.size() - 1)]
	var to := _body(f) + Vector2(rng.randf_range(-16, 16), rng.randf_range(-12, 10))
	if int(f["cover"]) >= 0 and f["at"] == f["seat"] and rng.randf() < 0.72:
		var c: Dictionary = covers[f["cover"]]
		# Into what they hide behind.
		to = (c["at"] as Vector2) + Vector2(rng.randf_range(-46, 46), rng.randf_range(-30, -8)) * size
		shots.append({"at": when, "from": from, "to": to, "side": s["side"], "what": "chip", "cover": f["cover"]})
	else:
		to += (to - from).normalized() * rng.randf_range(20, 70) + Vector2(0, 34)
		shots.append({"at": when, "from": from, "to": to, "side": s["side"], "what": "dust", "cover": -1})

func _strike(s: Dictionary, when: float) -> void:
	var foe := _foe(s)
	if foe.is_empty() or float(foe["down"]) >= 0.0 or (foe["at"] as Vector2).distance_to(s["at"]) > 90.0:
		return
	blows.append({"at": when, "pos": ((s["at"] as Vector2) + foe["at"]) * 0.5 + Vector2(0, -44)})
	if _owed(foe["side"], 0.15) and _may_fall(foe):
		_fall(foe)
	elif foe["clip"] != "walk":
		_stop(foe)
		_play(foe, "hit", HIT_S)

func _mixed(list: Array) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out

func _body(s: Dictionary) -> Vector2:
	return _now(s) + (BODY_LOW if s["clip"] in ["shoot", "crouch", "reload"] else BODY_HIGH) * BattlePlaces.depth(place, (s["at"] as Vector2).y)

## Nobody is let off: who should have fallen and was not hit in time is hit now.
func _overdue() -> void:
	for side: String in _toll:
		while not _toll[side].is_empty() and float(_toll[side][0]) < _t - (0.7 if _t < float(at["end"]) - 0.5 else 0.0) or (not _toll[side].is_empty() and _t >= float(at["end"]) - STEP * 1.5):
			var who := {}
			for s: Dictionary in _mixed(_standing(side)):
				if _may_fall(s) and (who.is_empty() or (_up(s) and not _up(who))):
					who = s
			if who.is_empty():
				# Only one who may not fall yet is left to: wait for them.
				if _t < float(at["end"]) - STEP * 1.5:
					return
				for s: Dictionary in _standing(side):
					if s["falls"]:
						who = s
						break
				if who.is_empty():
					_toll[side].clear()
					return
			var by := _nearest(who)
			if not by.is_empty():
				shots.append({"at": _t, "from": _body(by) + Vector2(0, -6), "to": _body(who), "side": by["side"], "what": "hit", "cover": -1})
			_fall(who)

func _fall(s: Dictionary) -> void:
	_toll[s["side"]].pop_front()
	var low: bool = s["clip"] in ["shoot", "crouch", "reload"]
	_stop(s)
	s["down"] = _t
	# Who was on a knee has less far to fall.
	_add(s, "fall", FALL_S, s["at"], 0.17 if low else 0.0)
	_add(s, "fall", 60.0, s["at"], FALL_S - 0.01)
	if s["rises"]:
		var up := float(at["end"]) + rng.randf_range(0.9, 1.7)
		s["rise_at"] = up

# --- writing it down -------------------------------------------------------------------------------------------------------------

## Where someone is now, on their way or not.
func _now(s: Dictionary) -> Vector2:
	for i in range((s["moves"] as Array).size() - 1, -1, -1):
		if float(s["moves"][i]["at"]) <= _t:
			return place_in(s["moves"][i], _t)
	return s["at"]

static func place_in(m: Dictionary, t: float) -> Vector2:
	var long := float(m["end"]) - float(m["at"])
	return (m["from"] as Vector2).lerp(m["to"], clampf((t - float(m["at"])) / maxf(long, 0.001), 0.0, 1.0))

## Breaks off what they are doing.
func _stop(s: Dictionary) -> void:
	var moves: Array = s["moves"]
	while not moves.is_empty() and float(moves[-1]["at"]) > _t:
		moves.pop_back()
	if not moves.is_empty() and float(moves[-1]["end"]) > _t:
		var m: Dictionary = moves[-1]
		s["at"] = place_in(m, _t)
		m["to"] = s["at"]
		m["end"] = _t
	s["until"] = _t

func _add(s: Dictionary, clip: String, seconds: float, to: Vector2, into := 0.0) -> void:
	var from := maxf(float(s["until"]), _t)
	var start: Vector2 = s["at"]
	(s["moves"] as Array).append({"at": from, "end": from + seconds, "clip": clip, "from": start, "to": to, "into": into, "back": (to.y > start.y) if clip == "walk" else false})
	s["at"] = to
	s["until"] = from + seconds
	s["clip"] = clip

func _play(s: Dictionary, clip: String, seconds: float) -> void:
	_add(s, clip, maxf(seconds, STEP), s["at"])

## They wait, where they are, until the time they were told.
func _wait_to(s: Dictionary) -> void:
	var until := float(s["until"])
	s["until"] = float(s["moves"][-1]["end"]) if not (s["moves"] as Array).is_empty() else 0.0
	if until > float(s["until"]):
		_play(s, "stand", until - float(s["until"]))

## Runs to a place; `per_unit`: seconds for each unit, or 0 for the usual speed.
func _go(s: Dictionary, to: Vector2, wait := 0.0, per_unit := 0.0) -> void:
	var way := to - (s["at"] as Vector2)
	if way.length() < 1.0:
		return
	var each := per_unit if per_unit > 0.0 else 1.0 / (RUN * BattlePlaces.depth(place, to.y))
	_add(s, "walk", way.length() * each + wait, to)
