class_name BattleCast
extends RefCounted
## Who is seen in the battle picture, from a report's numbers: as many figures of each kind as its share of the troops really sent, every
## hero who went, and how many of each fall and get up again. A few fighters are drawn one for one; of many, both sides are drawn to the
## same scale, so an army twice as large looks it. Pure.

## Up to this many a figure is one fighter; the most figures of troops a side has; the most heroes.
const ONE_FOR_ONE := 10
const MAX_DRAWN := 16
const MAX_HEROES := 3
## The figure of each kind of our troops, and its part in the fight. A kind not named here is drawn as a fighter.
const KINDS := {"infantry": ["fighter", "line"], "scout": ["marksman", "flank"], "saboteur": ["sapper", "sapper"]}

static func count(troops: Variant) -> int:
	var n := 0
	if troops is Dictionary:
		for id: Variant in troops:
			n += maxi(0, int(troops[id]))
	return n

## How many figures stand for the larger of two sides with this many troops.
static func drawn(troops: int) -> int:
	if troops <= ONE_FOR_ONE:
		return maxi(0, troops)
	return clampi(roundi(ONE_FOR_ONE + 1.5 * log(float(troops) / ONE_FOR_ONE) / log(2.0)), ONE_FOR_ONE, MAX_DRAWN)

## How many stand for each of two sides: {ours, theirs}, in the proportion of their numbers. Nobody who came is left out.
static func sides(ours: int, theirs: int) -> Vector2i:
	var most := maxi(ours, theirs)
	var n := drawn(most)
	var of := func(troops: int) -> int: return clampi(roundi(float(n) * troops / maxi(most, 1)), mini(troops, 2), n)
	return Vector2i(of.call(ours), of.call(theirs))

## `figures` shared among the kinds by their numbers: every kind that was sent is seen.
static func share(troops: Dictionary, figures: int) -> Dictionary:
	var total := count(troops)
	var out := {}
	var rest := []
	var given := 0
	for id: String in troops:
		if int(troops[id]) <= 0:
			continue
		var exact := float(figures) * int(troops[id]) / total
		out[id] = maxi(1, floori(exact))
		given += int(out[id])
		rest.append([exact - floorf(exact), id])
	rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else String(a[1]) < String(b[1]))
	var i := 0
	while given < figures and not rest.is_empty():
		out[rest[i % rest.size()][1]] += 1
		given += 1
		i += 1
	return out

## How many of `figures` fall when `out` of `total` troops were put out of the fight. Someone falls if anyone did, and someone stands if anyone did.
static func falling(figures: int, out: int, total: int) -> int:
	if out <= 0 or total <= 0:
		return 0
	var n := clampi(roundi(float(figures) * float(out) / float(total)), 1, figures)
	return mini(n, figures - 1) if out < total and figures > 1 else n

static func _of(troops: Variant, id: String) -> int:
	return maxi(0, int(troops.get(id, 0))) if troops is Dictionary else 0

## One side's figures: [{side, kind, role ("line", "flank", "sapper", "lead"), troop, falls (they are put out of the fight), rises (they
## were wounded: they get up when it is over), worth (how many troops go down with them), lead, hero}]. Who leads comes first.
static func ours(report: Dictionary, figures: int) -> Array:
	var out := []
	var heroes: Variant = report.get("heroes")
	if heroes is Array:
		for hero: Variant in (heroes as Array).slice(0, MAX_HEROES):
			out.append({"side": "ours", "kind": "champion", "role": "lead", "troop": "", "falls": false, "rises": false, "worth": 0, "lead": out.is_empty(), "hero": String(hero)})
	var shared := share(report["sent"], figures)
	for id: String in shared:
		var part: Array = KINDS.get(id, KINDS["infantry"])
		var wounded := _of(report.get("wounded"), id)
		out.append_array(_kind("ours", part[0], part[1], id, int(shared[id]), int(report["sent"][id]), _of(report.get("lost"), id) + wounded, wounded))
	return out

static func theirs(report: Dictionary, figures: int) -> Array:
	var out := []
	var shared := share(report["defenders"], figures)
	for id: String in shared:
		out.append_array(_kind("theirs", "legion", "line", id, int(shared[id]), int(report["defenders"][id]), _of(report.get("defendersKilled"), id), 0))
	if out.size() >= 3:
		# One of them leads, and is the last to fall.
		var chief := 0
		for i in out.size():
			if not out[i]["falls"]:
				chief = i
		out[chief].merge({"kind": "officer", "role": "lead", "lead": true}, true)
		var first: Dictionary = out[chief]
		out.remove_at(chief)
		out.insert(0, first)
	return out

static func _kind(side: String, kind: String, role: String, id: String, figures: int, total: int, out_: int, wounded: int) -> Array:
	var list := []
	var down := falling(figures, out_, total)
	var rise := falling(down, wounded, out_) if wounded > 0 else 0
	if wounded > 0 and wounded < out_ and down == 1:
		rise = 1 if wounded * 2 >= out_ else 0
	for i in figures:
		var falls := i < down
		# What they stand for adds up to the report's own number.
		var worth := floori(float(out_) * (i + 1) / down) - floori(float(out_) * i / down) if falls else 0
		list.append({"side": side, "kind": kind, "role": role, "troop": id, "falls": falls, "rises": falls and i < rise, "worth": worth, "lead": false, "hero": ""})
	return list
