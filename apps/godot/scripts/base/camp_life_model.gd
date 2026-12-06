class_name CampLifeModel
extends RefCounted
## The camp's people and its mule (docs/camp-3d-plan.md, phase 3b): which role stands or walks where, and which action it plays,
## for the camp at these building levels (id -> level; a missing building is level 0). Pure: no nodes. The view places each person
## from the layout's points (stands) and paths (walks), and plays the action this model gives. The numbers of people scale with the
## HQ and the farm, capped so the zoomed-out budget holds.

const MIN_DRILL := 3
const MAX_DRILL := 6
const MAX_FARMERS := 3
const MAX_PORTERS := 2
const FIRE_PEOPLE := 3
## The gap between the drilling soldiers, in metres along the square (one file).
const DRILL_GAP_M := 1.5
## The fire's people cheer for CHEER_FOR seconds every CHEER_EVERY seconds, each out of step with the others.
const CHEER_EVERY := 15.0
const CHEER_FOR := 3.0
## The cart trails the mule by this many metres.
const CART_TRAIL_M := 2.5

static func level(levels: Dictionary, id: String) -> int:
	return int(levels.get(id, 0))

## The people (and the mule and cart) for the camp at these levels. Each entry: role (FigureModel role, or "cart"), motion ("stand"
## at the layout point `key`, or "march" along the layout path `key`), moving and still (actions), offset (metres along the path,
## negative is behind), and for the fire's people cheer_every, cheer_for and phase (seconds).
static func plan(levels: Dictionary) -> Array:
	var out: Array = []
	var hq := level(levels, "hq")
	var farm := level(levels, "farm")
	var drill := clampi(MIN_DRILL + floori(hq / 2.0), MIN_DRILL, MAX_DRILL)
	for i in range(drill):
		out.append(_march(FigureModel.INFANTRY, "drill", -DRILL_GAP_M * i))
	if hq >= 1:
		out.append(_stand(FigureModel.GUARD, "guard_hq"))
	if level(levels, "watchtower") >= 1:
		out.append(_stand(FigureModel.GUARD, "guard_tower"))
		out.append(_stand(FigureModel.SNIPER, "sniper"))
	if farm >= 1:
		var farmers := clampi(1 + floori(farm / 3.0), 1, MAX_FARMERS)
		for i in range(farmers):
			out.append(_march(FigureModel.FARMER, "farm_a" if i % 2 == 0 else "farm_b", -2.0 * i))
	if level(levels, "armory") >= 1 and level(levels, "barracks") >= 1:
		var porters := clampi(1 + floori(hq / 4.0), 1, MAX_PORTERS)
		for i in range(porters):
			out.append(_march(FigureModel.INFANTRY, "porter", -4.0 * i, "carry"))
	for i in range(FIRE_PEOPLE):
		var fire := _stand(FigureModel.INFANTRY, "fire_%d" % i)
		fire["cheer_every"] = CHEER_EVERY
		fire["cheer_for"] = CHEER_FOR
		fire["phase"] = CHEER_EVERY * i / FIRE_PEOPLE
		out.append(fire)
	out.append(_march(FigureModel.MULE, "road", 0.0))
	out.append(_march("cart", "road", -CART_TRAIL_M))
	return out

static func _stand(role: String, key: String) -> Dictionary:
	return {"role": role, "motion": "stand", "key": key, "moving": "walk", "still": "idle", "offset": 0.0}

static func _march(role: String, key: String, offset: float, moving := "walk") -> Dictionary:
	return {"role": role, "motion": "march", "key": key, "moving": moving, "still": "idle", "offset": offset}

## The closed loop a path walks: its points, and for an open path the way back as well (out, then back, then out again).
static func loop_of(points: Array, closed: bool) -> Array:
	var loop := points.duplicate()
	if closed or points.size() < 3:
		return loop
	for i in range(points.size() - 2, 0, -1):
		loop.append(points[i])
	return loop

## The length of a loop in metres, measured on the ground (x and z; the terrace height is not walked).
static func lap_length(loop: Array) -> float:
	var total := 0.0
	for i in range(loop.size()):
		var a := loop[i] as Vector3
		var b := loop[(i + 1) % loop.size()] as Vector3
		total += Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
	return total

## Where a person on a path is at time `t` (seconds): `at` (Vector3, the height is the path's own), `heading` (flat unit vector, or
## zero) and `moving`. It walks the loop at `speed` metres a second and halts for `halt` seconds at the loop's start, then walks
## again. `offset` is metres along the loop it begins from (negative: behind).
static func march_at(points: Array, closed: bool, speed: float, halt: float, offset: float, t: float) -> Dictionary:
	var loop := loop_of(points, closed)
	if loop.is_empty():
		return {"at": Vector3.ZERO, "heading": Vector2.ZERO, "moving": false}
	var total := lap_length(loop)
	if loop.size() < 2 or total <= 0.0 or speed <= 0.0:
		return {"at": loop[0], "heading": Vector2.ZERO, "moving": false}
	var lap := total / speed
	var phase := fposmod(t + offset / speed, lap + halt)
	if phase >= lap:
		return {"at": loop[0], "heading": _heading_at(loop, 0.0), "moving": false}
	return _along(loop, phase * speed)

static func _along(loop: Array, distance: float) -> Dictionary:
	var left := distance
	for i in range(loop.size()):
		var a := loop[i] as Vector3
		var b := loop[(i + 1) % loop.size()] as Vector3
		var length := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		if length > 0.0 and left <= length:
			return {"at": a.lerp(b, left / length), "heading": _direction(a, b), "moving": true}
		left -= length
	return {"at": loop[0], "heading": _direction(loop[0], loop[1 % loop.size()]), "moving": true}

static func _heading_at(loop: Array, _distance: float) -> Vector2:
	return _direction(loop[0], loop[1 % loop.size()])

static func _direction(a: Vector3, b: Vector3) -> Vector2:
	var d := Vector2(b.x - a.x, b.z - a.z)
	return d.normalized() if d.length_squared() > 1e-12 else Vector2.ZERO

## The action a person plays: its moving action while it walks; otherwise it cheers in its cheer window (if it has one), or idles.
static func action_at(entry: Dictionary, moving: bool, t: float) -> String:
	if moving:
		return String(entry["moving"])
	var every := float(entry.get("cheer_every", 0.0))
	if every > 0.0 and fposmod(t + float(entry.get("phase", 0.0)), every) < float(entry.get("cheer_for", 0.0)):
		return "cheer"
	return String(entry.get("still", "idle"))
