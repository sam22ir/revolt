class_name FlagCloth
extends RefCounted
## A flag in the wind, drawn into any canvas item: on a pole, its foot where it stands. Algeria's own over freed land and the player's
## camp; plain cloth in a colour for anyone else.

const POLE := Color("5a3d22")
const INK := Color("241508")
const GREEN := Color("2f7d4a")
const WHITE_CLOTH := Color("f4efe2")
const RED := Color("c4322d")
const GOLD_CLOTH := Color("d9a93a")
const STEPS := 12

## Whether the player's revolution is Algeria's (the flag drawn for it).
static func algeria() -> bool:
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
	var own := plain == null and algeria()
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
		var c := (GREEN if u < 0.5 else WHITE_CLOTH) if own else flat
		var light := 1.0 + 0.16 * cos(u * 6.5 - now_ms / 260.0)
		on.draw_colored_polygon(PackedVector2Array([upper[i], upper[i + 1], lower[i + 1], lower[i]]), Color(c.r * light, c.g * light, c.b * light))
	var edge := upper.duplicate()
	var under := lower.duplicate()
	under.reverse()
	edge.append_array(under)
	edge.append(upper[0])
	on.draw_polyline(edge, INK, 2.4 * k, true)
	if own:
		var mid := (upper[STEPS / 2] + lower[STEPS / 2]) * 0.5
		on.draw_arc(mid, 13.0 * k, 0.75, TAU - 0.75, 22, RED, 5.0 * k, true)
		var star := PackedVector2Array()
		for i in 10:
			star.append(mid + Vector2(8.0 * k, 0.0) + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (8.0 if i % 2 == 0 else 3.4) * k)
		on.draw_colored_polygon(star, RED)

## A speck of a flag, `high` px high, for the corner map: its two fields and a dot, on a short pole that stands at `foot`.
static func speck(on: CanvasItem, foot: Vector2, high: float) -> void:
	var own := algeria()
	var wide := high * 1.6
	var from := foot - Vector2(0.0, high * 2.3)
	on.draw_line(foot, from, INK, high * 0.22, true)
	on.draw_rect(Rect2(from, Vector2(wide * 0.5, high)), GREEN if own else GOLD_CLOTH)
	on.draw_rect(Rect2(from + Vector2(wide * 0.5, 0.0), Vector2(wide * 0.5, high)), WHITE_CLOTH if own else GOLD_CLOTH)
	if own:
		on.draw_circle(from + Vector2(wide, high) * 0.5, high * 0.22, RED)
	on.draw_rect(Rect2(from, Vector2(wide, high)), INK, false, maxf(1.0, high * 0.1))
