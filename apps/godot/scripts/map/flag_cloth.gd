class_name FlagCloth
extends RefCounted
## A flag in the wind, drawn into any canvas item: on a pole, its foot where it stands. The country's own over freed land and the player's
## camp; plain cloth in a colour for anyone else. The country is invented and so is its flag: saffron over clay, with a cream star of eight points.

const POLE := Color("5a3d22")
const INK := Color("241508")
const SAFFRON := Color("e0a233")
const CLAY := Color("ab3a22")
const CREAM := Color("f8edd2")
const GOLD_CLOTH := Color("d9a93a")
const STEPS := 12
## How much of the cloth is saffron, from its top; the rest is clay.
const FIELD := 0.68
## Where the star sits: along the cloth from the pole, and down it.
const STAR_AT := Vector2(0.32, 0.34)

## Whether the player's revolution is the first country's (the flag is drawn for it).
static func home() -> bool:
	return Loc.background_id in ["", "algeria"]

## `k` scales it (1 is 150 px tall), `low` hangs it part way down. `plain` is a colour for a cloth without emblem (null: the country's own); it blows to the
## right, or to the left with `side` -1.
static func draw(on: CanvasItem, foot: Vector2, k: float, now_ms: float, low := 0.0, plain: Variant = null, tall := 150.0, side := 1.0) -> void:
	var height := tall * k
	var top := foot - Vector2(0.0, height)
	on.draw_set_transform(foot, 0.0, Vector2(1.0, 0.5))
	on.draw_circle(Vector2.ZERO, 16.0 * k, Color(0.1, 0.06, 0.03, 0.3))
	on.draw_set_transform(Vector2.ZERO)
	on.draw_line(foot, top, INK, 9.0 * k, true)
	on.draw_line(foot, top, POLE.lightened(0.18), 5.0 * k, true)
	on.draw_circle(top, 5.5 * k, GOLD_CLOTH)
	cloth(on, top + Vector2(2.0 * k * side, 6.0 * k + height * 0.42 * low), k, now_ms, plain, side)

## The cloth alone, its upper corner at the pole at `from`.
static func cloth(on: CanvasItem, from: Vector2, k: float, now_ms: float, plain: Variant = null, side := 1.0) -> void:
	var wide := 96.0 * k * side
	var high := 60.0 * k
	var own := plain == null and home()
	var flat: Color = plain if plain != null else GOLD_CLOTH
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var wave := sin(u * 6.5 - now_ms / 260.0) * 7.0 * u * k
		upper.append(from + Vector2(u * wide, wave))
		lower.append(from + Vector2(u * wide, wave + high))
	for i in STEPS:
		var u := float(i) / STEPS
		var light := 1.0 + 0.16 * cos(u * 6.5 - now_ms / 260.0)
		if not own:
			on.draw_colored_polygon(PackedVector2Array([upper[i], upper[i + 1], lower[i + 1], lower[i]]), _lit(flat, light))
			continue
		var split := Vector2(0.0, high * FIELD)
		on.draw_colored_polygon(PackedVector2Array([upper[i], upper[i + 1], upper[i + 1] + split, upper[i] + split]), _lit(SAFFRON, light))
		on.draw_colored_polygon(PackedVector2Array([upper[i] + split, upper[i + 1] + split, lower[i + 1], lower[i]]), _lit(CLAY, light))
	var edge := upper.duplicate()
	var under := lower.duplicate()
	under.reverse()
	edge.append_array(under)
	edge.append(upper[0])
	on.draw_polyline(edge, INK, 2.4 * k, true)
	if own:
		var mid := upper[roundi(STEPS * STAR_AT.x)] + Vector2(0.0, high * STAR_AT.y)
		on.draw_colored_polygon(star(mid, 15.0 * k), CREAM)

static func _lit(c: Color, light: float) -> Color:
	return Color(c.r * light, c.g * light, c.b * light)

## The star of eight points: two squares laid across each other.
static func star(mid: Vector2, reach: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 16:
		points.append(mid + Vector2.from_angle(-PI / 2.0 + i * PI / 8.0) * reach * (1.0 if i % 2 == 0 else 0.62))
	return points

## A speck of a flag, `high` px high, for the corner map: its two bands and a dot, on a short pole that stands at `foot`.
static func speck(on: CanvasItem, foot: Vector2, high: float) -> void:
	var own := home()
	var wide := high * 1.6
	var from := foot - Vector2(0.0, high * 2.3)
	on.draw_line(foot, from, INK, high * 0.22, true)
	on.draw_rect(Rect2(from, Vector2(wide, high)), SAFFRON if own else GOLD_CLOTH)
	if own:
		on.draw_rect(Rect2(from + Vector2(0.0, high * FIELD), Vector2(wide, high * (1.0 - FIELD))), CLAY)
		on.draw_circle(from + Vector2(wide * STAR_AT.x, high * STAR_AT.y), high * 0.2, CREAM)
	on.draw_rect(Rect2(from, Vector2(wide, high)), INK, false, maxf(1.0, high * 0.1))
