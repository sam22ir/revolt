class_name CampLiveMath
extends RefCounted
## Pure math for the live 3D camp (docs/camp-3d-plan.md, phase 2b): the camera's pan and zoom limits, the pick ray against a
## building's box, the fit from the 2D camp's coordinates to the ground in metres, and the scale that keeps the 2D overlay in step
## with the 3D view. No engine state: the camera and the models live in CampLiveView.

## The prefix of a loot pile's id in a pick ("loot:crates"): a building's id has none.
const LOOT_PREFIX := "loot:"

## The kit's own projection of a painting point (docs/camp-3d-plan.md, phase 2c): a point (px, py) of the painting at terrace height
## `height_px` (kit px) is ground_of(...) metres in Godot (x right, z towards the viewer, y up). `proj` is the layout's "projection"
## block: centre (the painting px the world origin shows at), up (cos 30), s45 (sqrt(0.5)) and px (metres per kit px). Mirrors
## tools/blender/camp_kit.py `Kit.ground` and camp_live_export.py `project`. It is exact: no fit to the buildings.
static func ground_of(painting: Vector2, height_px: float, proj: Dictionary) -> Vector3:
	var centre: Array = proj["centre"]
	var right := painting.x - float(centre[0])
	var up := float(centre[1]) - painting.y
	var up_k := float(proj["up"])
	var s45 := float(proj["s45"])
	var px := float(proj["px"])
	var back := (up - height_px * up_k) * 2.0
	return Vector3((right - back) * s45 * px, height_px * px, -(right + back) * s45 * px)

## The painting's own scale and direction as a Transform2D, painting px to ground metres (x, z): the derivative of `ground_of`, which
## is affine for a fixed height. Its area scale is the metres per painting px (`scale_of`), which the 2D overlay uses.
static func painting_transform(proj: Dictionary) -> Transform2D:
	var s := float(proj["s45"]) * float(proj["px"])
	return Transform2D(Vector2(s, -s), Vector2(2.0 * s, 2.0 * s), Vector2.ZERO)

## The terrace height (kit px) at a painting point: bilinear over the layout's height grid (origin, step, values[row][col]), clamped
## to the grid's edge. Mirrors camp_live_export.py `grid_height`.
static func height_at(grid: Dictionary, painting: Vector2) -> float:
	var origin: Array = grid["origin"]
	var step := float(grid["step"])
	var cols := int(grid["cols"])
	var rows := int(grid["rows"])
	var fx := (painting.x - float(origin[0])) / step
	var fy := (painting.y - float(origin[1])) / step
	var i := clampi(floori(fx), 0, cols - 2)
	var j := clampi(floori(fy), 0, rows - 2)
	var tx := clampf(fx - float(i), 0.0, 1.0)
	var ty := clampf(fy - float(j), 0.0, 1.0)
	var v: Array = grid["values"]
	var top := lerpf(float(v[j][i]), float(v[j][i + 1]), tx)
	var bottom := lerpf(float(v[j + 1][i]), float(v[j + 1][i + 1]), tx)
	return lerpf(top, bottom, ty)

## How far a view of `size` metres high reaches from its centre along each ground axis, for the camera at 30 degrees down and 45 round
## on a portrait phone (aspect about 0.46): the screen's half-height is size / 2 on the ground's depth (over sin 30, so size), and its
## half-width is size * aspect / 2; both project onto x and z at 1 / sqrt(2). Worked out to 0.707 * (1 + 0.46 / 2), about 0.87 * size.
const REACH_PER_SIZE := 0.87

static func reach_of(size: float) -> float:
	return size * REACH_PER_SIZE

## The camera's ground centre, kept so the view never shows past the terrain: inside `bounds` shrunk by the view's reach. A
## bounds too small for the view centres it.
static func clamp_target(target: Vector2, bounds: Rect2, reach: float) -> Vector2:
	var inner := Rect2(bounds.position + Vector2.ONE * reach, bounds.size - Vector2.ONE * reach * 2.0)
	if inner.size.x < 0.0 or inner.size.y < 0.0:
		return bounds.get_center()
	return target.clamp(inner.position, inner.end)

## The zoom limit (metres of height) that keeps the view inside `bounds`: at most `limit`, and at most the size whose reach is half
## the bounds' smaller side.
static func max_size_within(bounds: Rect2, limit: float) -> float:
	return minf(limit, minf(bounds.size.x, bounds.size.y) * 0.5 / REACH_PER_SIZE)

## The distance along `dir` from `origin` to the box's near face, or -1.0 when the ray misses the box (or it is behind).
static func ray_box_distance(origin: Vector3, dir: Vector3, box: AABB) -> float:
	var t_near := -INF
	var t_far := INF
	for axis in 3:
		var o: float = origin[axis]
		var d: float = dir[axis]
		var lo: float = box.position[axis]
		var hi: float = box.end[axis]
		if absf(d) < 1e-9:
			if o < lo or o > hi:
				return -1.0
			continue
		var t1 := (lo - o) / d
		var t2 := (hi - o) / d
		t_near = maxf(t_near, minf(t1, t2))
		t_far = minf(t_far, maxf(t1, t2))
	if t_near > t_far or t_far < 0.0:
		return -1.0
	return maxf(t_near, 0.0)

## The id whose box the ray hits first, or "" when it hits none. `boxes` maps an id to its AABB. A loot pile ("loot:<item>", only
## given while it can be taken) comes before any building the ray meets: the pile is small, the guide points at it, and it often
## stands beside a building whose own box would otherwise take the tap.
static func pick(origin: Vector3, dir: Vector3, boxes: Dictionary) -> String:
	var loot := _nearest(origin, dir, boxes, true)
	return loot if loot != "" else _nearest(origin, dir, boxes, false)

## The nearest box the ray hits among the loot piles (`loot` true) or among everything else.
static func _nearest(origin: Vector3, dir: Vector3, boxes: Dictionary, loot: bool) -> String:
	var best := ""
	var best_t := INF
	for id: String in boxes:
		if id.begins_with(LOOT_PREFIX) != loot:
			continue
		var t := ray_box_distance(origin, dir, boxes[id])
		if t >= 0.0 and t < best_t:
			best_t = t
			best = id
	return best

## The affine map (x, y) -> (u, v) that fits `dst` to `src` in least squares: u = a x + b y + c, v = d x + e y + f. Returned as a
## Transform2D: x_axis = (a, d), y_axis = (b, e), origin = (c, f). Needs three or more points that are not in a line.
static func fit_affine(src: Array, dst: Array) -> Transform2D:
	# Normal equations for the design rows (x, y, 1): N p = sum(row * target).
	var n := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	var bu := [0.0, 0.0, 0.0]
	var bv := [0.0, 0.0, 0.0]
	for i in src.size():
		var p: Vector2 = src[i]
		var q: Vector2 = dst[i]
		var row := [p.x, p.y, 1.0]
		for r in 3:
			for c in 3:
				n[r][c] += row[r] * row[c]
			bu[r] += row[r] * q.x
			bv[r] += row[r] * q.y
	var inv := _inverse3(n)
	var pu := _mul3(inv, bu)
	var pv := _mul3(inv, bv)
	return Transform2D(Vector2(pu[0], pv[0]), Vector2(pu[1], pv[1]), Vector2(pu[2], pv[2]))

## How many units of the destination one unit of the affine's source covers, on average (the square root of its area scale).
static func scale_of(xf: Transform2D) -> float:
	return sqrt(absf(xf.x.x * xf.y.y - xf.x.y * xf.y.x))

## The 2D overlay's scale in screen pixels per world unit: the view's pixels per metre times the metres per world unit.
static func overlay_scale(px_per_metre: float, metres_per_unit: float) -> float:
	return px_per_metre * metres_per_unit

## Pixels per metre of an orthographic view `size` metres high on a viewport `view_h` px tall.
static func px_per_metre(view_h: float, size: float) -> float:
	return view_h / maxf(size, 0.001)

static func _inverse3(m: Array) -> Array:
	var a: float = m[0][0]; var b: float = m[0][1]; var c: float = m[0][2]
	var d: float = m[1][0]; var e: float = m[1][1]; var f: float = m[1][2]
	var g: float = m[2][0]; var h: float = m[2][1]; var i: float = m[2][2]
	var det := a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
	if absf(det) < 1e-12:
		return [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
	return [
		[(e * i - f * h) / det, (c * h - b * i) / det, (b * f - c * e) / det],
		[(f * g - d * i) / det, (a * i - c * g) / det, (c * d - a * f) / det],
		[(d * h - e * g) / det, (b * g - a * h) / det, (a * e - b * d) / det],
	]

static func _mul3(m: Array, v: Array) -> Array:
	var out := [0.0, 0.0, 0.0]
	for r in 3:
		out[r] = m[r][0] * v[0] + m[r][1] * v[1] + m[r][2] * v[2]
	return out
