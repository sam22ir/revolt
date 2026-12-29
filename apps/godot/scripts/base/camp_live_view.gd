class_name CampLiveView
extends Node3D
## The live 3D camp (docs/camp-3d-plan.md, phase 2b): the terrain, every building at its look (CampLiveModel), the plots, the HQ house,
## the camp's props and about twenty soldiers walking their yards, placed from data/camp_live_layout.json. A fixed orthographic camera
## (30 degrees down, 45 round) that the player pans and zooms inside the camp's bounds. It also picks buildings and gives the 2D
## overlay (BaseView) the screen points of its labels and outlines. Dev-free, and nothing here is user-facing text.

const LAYOUT := "res://data/camp_live_layout.json"
const ATLAS := "res://art/iso_test/materials/iso_atlas.webp"
const EARTH := "res://art/iso_test/ground_earth.webp"
const TOON := preload("res://shaders/iso_toon.gdshader")
const INK := preload("res://shaders/camp_3d_outline.gdshader")
const BLOB := preload("res://shaders/iso_blob.gdshader")
## The backdrop (tools/iso/make_backdrop.py): sky and mountains on a canvas layer drawn behind the 3D scene (Environment.BG_CANVAS draws
## every canvas layer up to BACKDROP_LAYER first), locked to the screen. The camera stays inside the terrain, so it only shows where the
## terrain ends: past the command post's rim and at the east edge.
const BACKDROP := "res://art/camp_live/backdrop.webp"
const BACKDROP_LAYER := -10
const ELEVATION_DEG := 30.0
const YAW_DEG := 45.0
## The view's height in metres at the default zoom, and its limits: the default shows the camp's middle at about the 2D camp's
## scale (the stress scene's 30 m is too close for a camp about 100 m across). The zoom out stops where the view would reach past
## the terrain (CampLiveMath.max_size_within).
const DEFAULT_SIZE := 60.0
const MIN_SIZE := 12.0
const MAX_SIZE := 160.0
const WHEEL_STEP := 1.1
const INK_PX := 2.4
const PEOPLE_SCALE := 1.5
## The cart the mule pulls (a static prop on the atlas, exported by camp_mule_export.py).
const CART_MODEL := "camp_live/props/cart"
## The camera's view size (metres) from which the figures drop their ink pass: zoomed out past the default (60 m) by a tenth.
const FIGURE_INK_SIZE := 64.0
const BLOB_SIZE := 1.8
## The soldiers' shadow discs grow with the zoom-out, up to this factor, so they stay readable on the phone.
const BLOB_GROW_MAX := 2.5
const SUN_ROTATION := Vector3(-52.0, -35.0, 0.0)
const SHADOW_MAP := 3072
const SHADOW_RANGE := 70.0
## The default view's middle: between the camp's north-west edge (the guided piles and the barracks) and the academy.
const VIEW_AT := Vector2(-30.0, -14.0)
const CAMERA_BACK := 60.0
const PROPS := ["pine", "crate", "barrel"]

var _camera := Camera3D.new()
var _target := Vector2.ZERO
var _size := DEFAULT_SIZE
var _bounds := Rect2(-100.0, -100.0, 200.0, 200.0)
var _buildings := {}
var _painting := Transform2D.IDENTITY
var _soldiers: Array[Dictionary] = []
## The camp's people, the mule and the cart (CampLifeModel.plan): {entry, node, anim, action, ...}, rebuilt when the plan changes.
var _people: Array[Dictionary] = []
var _people_key := ""
var _people_blobs: MultiMesh
var _people_blob_node: MultiMeshInstance3D
var _blobs: MultiMesh
var _toon: ShaderMaterial
## The toon without the ink pass: the terrain's rock, the small props, and the figures when zoomed out (one draw call per mesh).
var _toon_flat: ShaderMaterial
## Whether the figures draw their ink. Off once the view is zoomed out past FIGURE_INK_SIZE (the ink is then a pixel or two).
var _figure_ink := true
var _earth: ShaderMaterial
var _ink: ShaderMaterial
var _scaffolds := {}
var _clock := 0.0
var _camp: Dictionary = {}
## The kit's projection and the terrace height grid (CampLiveMath.ground_of, height_at): the 2D camp's points on the ground.
var _proj: Dictionary = {}
var _grid: Dictionary = {}
## The loot piles' 3D models by item: {node, box}. A pile is shown while it can still be taken (set_loot_shown).
var _loot_nodes := {}
## The sandbag wall at the guide's wall point (phase 3d): built once, shown from the watchtower step on (set_wall_shown).
var _wall_node: Node3D
## The guided opening's first raid (CampRaidView), while it plays and through its aftermath; null otherwise. Its wall point (metres).
var _raid: CampRaidView
var _raid_rest := Vector2.ZERO
var _raid_rest_size := DEFAULT_SIZE
var _ease: Tween
var _wall := Vector2.ZERO
## The yard the raid clears (metres, x and z): the camp's people and soldiers inside it stand aside while the raid plays.
var _raid_area := Rect2()
var _stats_layer: CanvasLayer
var _backdrop_layer: CanvasLayer
var _stats: Label
var _stats_clock := 0.0

## Whether the player's setting asks for the live camp (project setting revolt/camp/live_3d).
static func enabled() -> bool:
	return bool(ProjectSettings.get_setting("revolt/camp/live_3d", false))

## Builds the whole camp once. `painting` is the 2D camp's centre of each building (CampLayout.plot_centre) fitted to the layout.
func build() -> void:
	_build_environment()
	_build_materials()
	add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.1
	_camera.far = 400.0
	_camp = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	_wall = _guide_xz("wall_wall")
	_build_terrain(_camp["terrain"])
	_target = VIEW_AT
	_size = minf(DEFAULT_SIZE, _max_size())
	_proj = _camp["projection"]
	_grid = _camp["heights"]
	_painting = CampLiveMath.painting_transform(_proj)
	_build_props(_camp["props"])
	_build_loot(_camp["guide"]["loot"])
	_build_wall(_camp["guide"]["wall"])
	_build_fire(_camp["life"]["fire"])
	var walkers: Array = _camp["life"]["walkers"]
	_spawn_loops(_camp["loops"], walkers.size())
	_spawn_walkers(walkers, _camp["life"]["routes"])
	_build_stats()
	_place_camera()

## Emitted when the raid's beats have played out (the picture holds on the last one); the outcome follows with raid_outcome.
signal raid_played

## The shown picture of the camp: each building's look, the plot of one at level 0 and the HQ's house. Each of the `sites` being upgraded gets a scaffold.
func apply(levels: Dictionary, sites: Array) -> void:
	if not _camp.is_empty():
		_build_people(levels)
	for id in CampLayout.BUILDINGS:
		var level := int(levels.get(id, 1))
		var model := CampLiveModel.building_model(id, level)
		if _buildings.get(id, {}).get("model", "") != model:
			_swap(id, model, level)
		var scaffold := _scaffolds.get(id) as Node3D
		if sites.has(id) and _buildings.has(id):
			if scaffold == null:
				scaffold = _make_scaffold(id, level)
				_scaffolds[id] = scaffold
			scaffold.visible = true
		elif scaffold != null:
			scaffold.visible = false

## The scaffold round building `id` at `level`, already in the tree: the exported model for its look (phase 4), standing on the
## building's own anchor; the box-built one when that file is missing, so a half-exported art folder still shows a scaffold.
func _make_scaffold(id: String, level: int) -> Node3D:
	var node := _instance(CampLiveModel.scaffold_model(id, level))
	if node == null:
		var fallback := CampLiveScaffold.build(_buildings[id]["box"])
		add_child(fallback)
		return fallback
	node.position = _buildings[id]["ground"]
	node.name = "scaffold"
	add_child(node)
	_merge([node], node)
	return node

## Shows the camp (and takes the 3D view's camera) or hides it. A hidden camp draws nothing and runs no soldiers.
func show_camp(on: bool) -> void:
	visible = on
	set_process(on)
	if _stats_layer != null:
		_stats_layer.visible = on
	if _backdrop_layer != null:
		_backdrop_layer.visible = on
	_camera.current = on
	if on:
		_place_camera()

func _process(delta: float) -> void:
	_clock += delta
	var want_ink := _size < FIGURE_INK_SIZE
	if want_ink != _figure_ink:
		_figure_ink = want_ink
		for s in _soldiers:
			for mesh in (s["node"] as Node3D).find_children("*", "MeshInstance3D", true, false):
				(mesh as MeshInstance3D).material_override = _figure_material()
	var grow := clampf(_size / DEFAULT_SIZE, 1.0, BLOB_GROW_MAX)
	for idx in range(_soldiers.size()):
		var s := _soldiers[idx]
		var node := s["node"] as Node3D
		var at: Vector3
		var heading: Vector2
		if s["kind"] == "walk":
			# A walker goes along its painted route at the 2D camp's pace (the route's points are painting px).
			var route: Array = s["route"]
			var d := float(s["start"]) + float(s["speed"]) * _clock
			at = ground_of_painting(CampLife.along(route, d)["at"])
			var ahead := ground_of_painting(CampLife.along(route, d + 1.0)["at"])
			heading = Vector2(ahead.x - at.x, ahead.z - at.z)
		else:
			var angle := IsoPathMath.angle_at(s["phase"], s["speed"], s["radius"], _clock, s["clockwise"])
			var p := IsoPathMath.point_on_loop(s["centre"], s["radius"], angle)
			at = Vector3(p.x, float(s["y"]), p.y)
			heading = IsoPathMath.heading(angle, s["clockwise"])
		# A figure walks while it moves and stands idle when it stops (FigureModel.action_for).
		_play(s, FigureModel.action_for(at.distance_squared_to(node.position) > 1e-6))
		node.position = at
		if heading.length_squared() > 1e-8:
			node.rotation.y = IsoPathMath.yaw_for_direction(heading.normalized())
		var clear := _clear_of_raid(at)
		node.visible = clear
		_blobs.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(BLOB_SIZE * grow * float(clear), 1.0, BLOB_SIZE * grow * float(clear))), Vector3(at.x, at.y + 0.02, at.z)))
	_move_people(grow)
	_update_stats(delta)

## Pan by a screen delta (the content follows the finger), clamped to the camp.
func pan_px(delta_px: Vector2) -> void:
	var k := _size / _view_h()
	var xform := _camera.global_transform.basis
	var right := Vector3(xform.x.x, 0.0, xform.x.z).normalized()
	var forward := Vector3(-xform.z.x, 0.0, -xform.z.z).normalized()
	var step := Vector2(right.x, right.z) * delta_px.x * k - Vector2(forward.x, forward.z) * delta_px.y * k / sin(deg_to_rad(ELEVATION_DEG))
	_target -= step
	_place_camera()

## Zooms by `factor` (above 1 zooms in) about the screen point `about`, which stays under the same ground point.
func zoom_about(factor: float, about: Vector2) -> void:
	var before := ground_at(about)
	_size = clampf(_size / factor, MIN_SIZE, _max_size())
	_place_camera()
	var after := ground_at(about)
	_target += before - after
	_place_camera()

## The ground point (x, z) under a screen point.
func ground_at(screen: Vector2) -> Vector2:
	var origin := _camera.project_ray_origin(screen)
	var dir := _camera.project_ray_normal(screen)
	var t := -origin.y / dir.y if absf(dir.y) > 1e-6 else 0.0
	var hit := origin + dir * t
	return Vector2(hit.x, hit.z)

## Pixels per metre of the current view.
func px_per_metre() -> float:
	return CampLiveMath.px_per_metre(_view_h(), _size)

## Screen pixels per world unit of the 2D camp: the overlay's scale.
func overlay_scale() -> float:
	return CampLiveMath.overlay_scale(px_per_metre(), CampLiveMath.scale_of(_painting))

## The zoom the camera is at, 1 at the default view and up when zoomed in.
func zoom_ratio() -> float:
	return DEFAULT_SIZE / _size

## The screen point of a ground point (metres).
func screen_of(ground: Vector3) -> Vector2:
	return _camera.unproject_position(ground)

## The ground point (metres) of a 2D camp point: the kit's own projection at the terrace height under it (no fit).
func ground_of_painting(world: Vector2) -> Vector3:
	return CampLiveMath.ground_of(world, CampLiveMath.height_at(_grid, world), _proj)

## Shows or hides a loot pile's 3D model (the guide's piles stay until they are taken).
func set_loot_shown(item: String, on: bool) -> void:
	if _loot_nodes.has(item):
		(_loot_nodes[item]["node"] as Node3D).visible = on

## The roof anchor of a building: the middle of its box's top (where its name sits).
func anchor_of(id: String) -> Vector3:
	if not _buildings.has(id):
		return Vector3.ZERO
	var box: AABB = _buildings[id]["box"]
	return Vector3(box.get_center().x, box.end.y, box.get_center().z)

## The screen point of a building's roof anchor.
func anchor_screen(id: String) -> Vector2:
	return screen_of(anchor_of(id))

## The screen point of a building's ground centre (its plot or foot).
func ground_screen(id: String) -> Vector2:
	if not _buildings.has(id):
		return Vector2.ZERO
	return screen_of(_buildings[id]["ground"])

## The screen rectangle a building's box covers (for the action ring).
func screen_rect(id: String) -> Rect2:
	if not _buildings.has(id):
		return Rect2()
	var pts := _box_points(_buildings[id]["box"])
	var low := pts[0]
	var high := pts[0]
	for p in pts:
		low = low.min(p)
		high = high.max(p)
	return Rect2(low, high - low)

## The footprint of a building's box on the ground, in screen points, in order round it (the tap and selection outline).
func footprint_outline(id: String) -> PackedVector2Array:
	if not _buildings.has(id):
		return PackedVector2Array()
	var box: AABB = _buildings[id]["box"]
	var floor_y := box.position.y
	var pts := PackedVector2Array()
	for c: Vector3 in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]:
		var corner: Vector3 = box.position + box.size * c
		corner.y = floor_y
		pts.append(screen_of(corner))
	var centre := Vector2.ZERO
	for p in pts:
		centre += p
	centre /= pts.size()
	var list: Array = Array(pts)
	list.sort_custom(func(a: Vector2, b: Vector2) -> bool: return (a - centre).angle() < (b - centre).angle())
	return PackedVector2Array(list)

## What is under the screen point `screen` (nearest first): a building's id, "loot:<item>" for a loot pile still shown, or "" for none.
func pick(screen: Vector2) -> String:
	var boxes := {}
	for id in _buildings:
		boxes[id] = _buildings[id]["box"]
	for item in _loot_nodes:
		if (_loot_nodes[item]["node"] as Node3D).visible:
			boxes[CampLiveMath.LOOT_PREFIX + item] = _loot_nodes[item]["box"]
	return CampLiveMath.pick(_camera.project_ray_origin(screen), _camera.project_ray_normal(screen), boxes)

func _box_points(box: AABB) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 8:
		var c := Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)
		pts.append(screen_of(box.position + box.size * c))
	return pts

func _max_size() -> float:
	return CampLiveMath.max_size_within(_bounds, MAX_SIZE)

func _view_h() -> float:
	return maxf(1.0, get_viewport().get_visible_rect().size.y)

func _place_camera() -> void:
	_target = _clamped(_target)
	_size = clampf(_size, MIN_SIZE, _max_size())
	_camera.size = _size
	if _ink != null:
		# Metres per pixel of the view, times the ink's pixel width: the same thickness on screen at every zoom.
		_ink.set_shader_parameter("width", INK_PX * _size / _view_h())
	var el := deg_to_rad(ELEVATION_DEG)
	var yaw := deg_to_rad(YAW_DEG)
	var centre := Vector3(_target.x, 0.0, _target.y)
	var dir := Vector3(sin(yaw) * cos(el), sin(el), cos(yaw) * cos(el))
	_camera.look_at_from_position(centre + dir * CAMERA_BACK, centre, Vector3.UP)

func _clamped(target: Vector2) -> Vector2:
	return CampLiveMath.clamp_target(target, _bounds, CampLiveMath.reach_of(_size))

## The loot piles: a 3D model at each guide point (the layout's 3D position), hidden until shown (set_loot_shown).
func _build_loot(loot: Dictionary) -> void:
	for item in loot:
		var node := _instance(String(loot[item]["model"]))
		if node == null:
			continue
		var at: Array = loot[item]["pos"]
		node.position = Vector3(float(at[0]), float(loot[item]["y"]), float(at[1]))
		node.name = "loot_" + item
		node.visible = false
		add_child(node)
		_merge([node], node)
		_loot_nodes[item] = {"node": node, "box": _world_box(node)}

## The sandbag wall at the guide's wall point (its model stands on the point). Hidden until set_wall_shown.
func _build_wall(wall: Dictionary) -> void:
	var node := _instance(String(wall["model"]))
	if node == null:
		return
	var at: Array = wall["pos"]
	node.position = Vector3(float(at[0]), float(wall["y"]), float(at[1]))
	node.name = "sandbag_wall"
	node.visible = false
	add_child(node)
	_merge([node], node)
	_wall_node = node

## Shows the sandbag wall or hides it (the guide's wall step: the watchtower is being built or was built).
func set_wall_shown(on: bool) -> void:
	if _wall_node != null:
		_wall_node.visible = on

## The cooking fire: its model and a plume of smoke from above it (CPU particles, which every renderer runs).
func _build_fire(fire: Dictionary) -> void:
	var at: Array = fire["pos"]
	var base := Vector3(float(at[0]), float(fire["y"]), float(at[1]))
	var node := _instance(String(fire["model"]))
	if node != null:
		node.position = base
		add_child(node)
		_merge([node], node)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = CampLife.puff_texture()
	mat.albedo_color = Color(0.96, 0.95, 0.92, 0.8)
	quad.material = mat
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var smoke := CPUParticles3D.new()
	smoke.name = "smoke"
	smoke.position = base + Vector3(0.0, 1.2, 0.0)
	smoke.amount = 12
	smoke.lifetime = 4.5
	smoke.preprocess = 4.5
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 0.9
	smoke.gravity = Vector3(0.25, 0.15, 0.0)
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.1
	smoke.color_ramp = fade
	smoke.mesh = quad
	add_child(smoke)

## The walkers: soldiers (the same model, faceless) that go back and forth along the 2D camp's routes.
func _spawn_walkers(walkers: Array, routes: Dictionary) -> void:
	for i in range(walkers.size()):
		var w: Dictionary = walkers[i]
		var node := _figure(FigureModel.INFANTRY)
		if node == null:
			continue
		node.name = "walker_%d" % i
		add_child(node)
		var route: Array = []
		for p in routes[w["route"]]:
			route.append(Vector2(float(p[0]), float(p[1])))
		_soldiers.append({"kind": "walk", "node": node, "route": route, "start": float(w["start"]), "speed": float(w["speed"]), "anim": _find_player(node), "action": ""})

## The dev numbers (fps, triangles, draw calls, objects) in the corner: only in a debug build with revolt/dev/show_stats on.
func _build_stats() -> void:
	if not OS.is_debug_build() or not bool(ProjectSettings.get_setting("revolt/dev/show_stats", false)):
		return
	_stats_layer = CanvasLayer.new()
	_stats_layer.layer = 100
	add_child(_stats_layer)
	_stats = Label.new()
	_stats.position = Vector2(8, 8)
	_stats.add_theme_font_size_override("font_size", 20)
	_stats.add_theme_color_override("font_color", Color.WHITE)
	_stats.add_theme_color_override("font_shadow_color", Color.BLACK)
	_stats_layer.add_child(_stats)

func _update_stats(delta: float) -> void:
	if _stats == null:
		return
	_stats_clock += delta
	if _stats_clock < 0.5:
		return
	_stats_clock = 0.0
	# Developer numbers, not player text: fps, primitives in thousands, draw calls, objects.
	_stats.text = "%d fps  %dk tri  %d draw  %d obj" % [
		int(Performance.get_monitor(Performance.TIME_FPS)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
	]

## The sky and mountains behind the camp: one picture, scaled to cover the screen, never taking a tap.
func _build_backdrop() -> void:
	_backdrop_layer = CanvasLayer.new()
	_backdrop_layer.layer = BACKDROP_LAYER
	add_child(_backdrop_layer)
	var picture := TextureRect.new()
	picture.texture = load(BACKDROP)
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_layer.add_child(picture)

func _build_environment() -> void:
	_build_backdrop()
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP, false)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = BACKDROP_LAYER
	env.background_color = Color("e6d7bb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e9e3d6")
	env.ambient_light_energy = 0.4
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff6e8")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = SHADOW_RANGE
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_split_1 = 1.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 0.6
	sun.shadow_blur = 1.5
	sun.rotation_degrees = SUN_ROTATION
	add_child(sun)

func _build_materials() -> void:
	_ink = ShaderMaterial.new()
	_ink.shader = INK
	_toon = ShaderMaterial.new()
	_toon.shader = TOON
	_toon.next_pass = _ink
	_toon.set_shader_parameter("use_atlas", true)
	_toon.set_shader_parameter("atlas", load(ATLAS))
	_toon_flat = ShaderMaterial.new()
	_toon_flat.shader = TOON
	_toon_flat.set_shader_parameter("use_atlas", true)
	_toon_flat.set_shader_parameter("atlas", load(ATLAS))
	_earth = ShaderMaterial.new()
	_earth.shader = TOON
	_earth.set_shader_parameter("use_earth", true)
	_earth.set_shader_parameter("earth", load(EARTH))

func _build_terrain(models: Array) -> void:
	var bounds := AABB()
	var first := true
	for t in models:
		var node := _instance(String(t["model"]))
		if node == null:
			continue
		node.position = Vector3(float(t["pos"][0]), float(t["y"]), float(t["pos"][1]))
		add_child(node)
		var box := _world_box(node)
		bounds = box if first else bounds.merge(box)
		first = false
	if not first:
		_bounds = Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))

## Puts a building (or plot, or the house) on its model: a new node at its spot, its box, its anchor. The old node is freed.
func _swap(id: String, model: String, level: int) -> void:
	var old: Dictionary = _buildings.get(id, {})
	if old.has("node"):
		var gone := old["node"] as Node3D
		remove_child(gone)
		gone.queue_free()
	# A scaffold wraps the box it was built for: a new look gets a new one.
	if _scaffolds.has(id):
		(_scaffolds[id] as Node3D).queue_free()
		_scaffolds.erase(id)
	var spot: Dictionary = _camp["house"] if model == CampLiveModel.ROOT + "house/hq" else (_camp["plots"][id] if level < 1 else _camp["buildings"][id])
	var node := _instance(model)
	if node == null:
		return
	var at: Array = spot["pos"]
	var ground := Vector3(float(at[0]), float(spot["y"]), float(at[1]))
	node.position = ground
	node.name = id
	add_child(node)
	_merge([node], node)
	_buildings[id] = {"node": node, "model": model, "ground": ground, "box": _world_box(node)}

func _build_props(kinds: Dictionary) -> void:
	for kind in PROPS:
		var items: Array = kinds.get(kind, [])
		if items.is_empty():
			continue
		_place_multi(CampLiveModel.ROOT + "props/" + kind, items)

func _place_multi(model: String, items: Array) -> void:
	var scene := load(CampLiveModel.path(model)) as PackedScene
	if scene == null:
		return
	var root := scene.instantiate() as Node3D
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var local := _chain(part, root)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part.mesh
		mm.instance_count = items.size()
		for i in range(items.size()):
			var at: Array = items[i]["pos"]
			var turn := Basis(Vector3.UP, deg_to_rad(float(items[i].get("rot", 0.0))))
			var s: Array = items[i].get("scale", [1.0, 1.0, 1.0])
			var stretch := Basis.from_scale(Vector3(float(s[0]), float(s[1]), float(s[2])))
			var origin := Vector3(float(at[0]), float(items[i].get("y", 0.0)), float(at[1]))
			mm.set_instance_transform(i, Transform3D(turn * stretch, origin) * local)
		var inst := MultiMeshInstance3D.new()
		inst.name = "%s_%s" % [model, part.name]
		inst.multimesh = mm
		inst.material_override = _toon_flat
		add_child(inst)
	root.free()

## The yard loops (soldiers walking round their yards) and the blobs under every soldier, the walkers' included (`walkers`).
func _spawn_loops(loops: Array, walkers: int) -> void:
	var total := walkers
	for loop in loops:
		total += int(loop["soldiers"])
	_blobs = MultiMesh.new()
	_blobs.transform_format = MultiMesh.TRANSFORM_3D
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_blobs.mesh = quad
	_blobs.instance_count = total
	var blob_mat := ShaderMaterial.new()
	blob_mat.shader = BLOB
	var blob_node := MultiMeshInstance3D.new()
	blob_node.name = "soldier_blobs"
	blob_node.multimesh = _blobs
	blob_node.material_override = blob_mat
	add_child(blob_node)
	for loop in loops:
		var at: Array = loop["centre"]
		var count := int(loop["soldiers"])
		for i in range(count):
			var node := _figure(FigureModel.INFANTRY)
			if node == null:
				continue
			node.name = "%s_%d" % [loop["id"], i]
			add_child(node)
			_soldiers.append({
				"anim": _find_player(node),
				"action": "",
				"kind": "loop",
				"y": float(loop["y"]),
				"node": node,
				"centre": Vector2(float(at[0]), float(at[1])),
				"radius": float(loop["radius"]),
				"speed": float(loop["speed"]),
				"clockwise": bool(loop["clockwise"]),
				"phase": TAU * float(i) / float(count),
			})

## A person of a role (FigureModel): one skinned mesh on the shared skeleton, faceless, scaled to the camp's people. It casts no
## shadow (its blob does the work). Its cyclic actions loop, as FigureModel.LOOPING says.
func _figure(role: String) -> Node3D:
	var scene := load(FigureModel.path_of(role)) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	node.scale = Vector3.ONE * PEOPLE_SCALE
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var m := mesh as MeshInstance3D
		m.material_override = _figure_material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var player := _find_player(node)
	if player != null:
		for action in FigureModel.LOOPING:
			if player.has_animation(action):
				player.get_animation(action).loop_mode = Animation.LOOP_LINEAR
	return node

## The camp's people for these levels (CampLifeModel.plan): a figure or the cart at each entry, and a blob under each person (the
## cart has none). Rebuilt only when the plan changes, so the upgrades that do not change it cost nothing.
func _build_people(levels: Dictionary) -> void:
	var plan := CampLifeModel.plan(levels)
	var key := JSON.stringify(plan)
	if key == _people_key:
		return
	_people_key = key
	for p in _people:
		(p["node"] as Node3D).queue_free()
	_people.clear()
	if _people_blob_node != null:
		_people_blob_node.queue_free()
		_people_blob_node = null
	var life: Dictionary = _camp["life"]
	var blobs := 0
	for entry in plan:
		var node: Node3D
		if String(entry["role"]) == "cart":
			node = _instance(CART_MODEL)
			if node != null:
				node.scale = Vector3.ONE * PEOPLE_SCALE
		else:
			node = _figure(String(entry["role"]))
		if node == null:
			continue
		var person := {"entry": entry, "node": node, "anim": _find_player(node), "action": "", "blob": String(entry["role"]) != "cart"}
		if entry["motion"] == "stand":
			person["point"] = _vec3(life["points"][entry["key"]])
		else:
			var path: Dictionary = life["paths"][entry["key"]]
			var points: Array[Vector3] = []
			for p in path["points"]:
				points.append(_vec3(p))
			person["points"] = points
			person["closed"] = bool(path["closed"])
			person["speed"] = float(path["speed"])
			person["halt"] = float(path["halt"])
		if bool(person["blob"]):
			person["blob_index"] = blobs
			blobs += 1
		node.name = "person_%d" % _people.size()
		add_child(node)
		_people.append(person)
	if blobs > 0:
		_people_blobs = MultiMesh.new()
		_people_blobs.transform_format = MultiMesh.TRANSFORM_3D
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE
		_people_blobs.mesh = quad
		_people_blobs.instance_count = blobs
		var blob_mat := ShaderMaterial.new()
		blob_mat.shader = BLOB
		_people_blob_node = MultiMeshInstance3D.new()
		_people_blob_node.name = "people_blobs"
		_people_blob_node.multimesh = _people_blobs
		_people_blob_node.material_override = blob_mat
		add_child(_people_blob_node)

## Places each person from its stand point or its walk (the path at the clock), plays its action and sets its blob.
func _move_people(grow: float) -> void:
	for p in _people:
		var entry: Dictionary = p["entry"]
		var node := p["node"] as Node3D
		var at: Vector3
		var heading := Vector2.ZERO
		var moving := false
		if entry["motion"] == "stand":
			at = p["point"]
		else:
			var pose := CampLifeModel.march_at(p["points"], bool(p["closed"]), float(p["speed"]), float(p["halt"]), float(entry["offset"]), _clock)
			at = pose["at"]
			heading = pose["heading"]
			moving = bool(pose["moving"])
		_play(p, CampLifeModel.action_at(entry, moving, _clock))
		node.position = at
		if heading.length_squared() > 1e-8:
			node.rotation.y = IsoPathMath.yaw_for_direction(heading.normalized())
		var clear := _clear_of_raid(at)
		node.visible = clear
		if bool(p["blob"]):
			_people_blobs.set_instance_transform(int(p["blob_index"]), Transform3D(Basis.from_scale(Vector3(BLOB_SIZE * grow * float(clear), 1.0, BLOB_SIZE * grow * float(clear))), Vector3(at.x, at.y + 0.02, at.z)))

## The first raid (phase 3c): the raiders come in from the raid entry and the home soldiers fight at the wall (CampRaidView). The
## view eases to the wall, and the camp's people near it step aside, until `end_raid`. A raid already playing is replaced.
func play_raid(raid: Dictionary, home: int) -> void:
	if _raid != null:
		_raid.clear()
	else:
		_raid_rest = _target
		_raid_rest_size = _size
	_raid = CampRaidView.new()
	add_child(_raid)
	var points := _raid_points()
	_raid_area = CampRaidModel.raid_area(_raid_xz(points))
	_raid.setup(points, Callable(self, "_figure"))
	_raid.played.connect(raid_played.emit)
	_ease_view(_wall, CampRaidModel.RAID_SIZE, CampRaidModel.EASE_S)
	_raid.play(raid, home)

## The outcome of the raid: the figures cheer or fall back, and the figures leave, and the camp's people return, after the aftermath.
func raid_outcome(held: bool) -> void:
	if _raid == null:
		return
	_raid.outcome(held)
	var raid := _raid
	var tw := create_tween()
	tw.tween_interval(CampRaidModel.AFTERMATH_S)
	tw.tween_callback(func() -> void:
		if raid == _raid:
			end_raid())

## Frees the raid's figures and eases the camera back to where it was before the raid. Does nothing when no raid is on.
func end_raid() -> void:
	if _raid == null:
		return
	_raid.clear()
	_raid = null
	_raid_area = Rect2()
	_ease_view(_raid_rest, _raid_rest_size, CampRaidModel.EASE_S)

## Eases the view to a ground point (metres, x and z) and a size over `seconds`, from where it is now.
func _ease_view(to_target: Vector2, to_size: float, seconds: float) -> void:
	if _ease != null:
		_ease.kill()
	var from_target := _target
	var from_size := _size
	_ease = create_tween()
	_ease.tween_method(func(k: float) -> void:
		_target = from_target.lerp(to_target, k)
		_size = lerpf(from_size, to_size, k)
		_place_camera(), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)

## The raid's points in metres: the wall, the entries, the stops, the home soldiers' points and the barracks, from the layout.
func _raid_points() -> Dictionary:
	var barracks: Dictionary = _camp["buildings"]["barracks"]
	var at: Array = barracks["pos"]
	return {
		"wall": Vector3(_wall.x, _guide_y("wall_wall"), _wall.y),
		"entries": _ring_of("entry"),
		"stops": _ring_of("stops"),
		"defenders": _ring_of("defenders"),
		"barracks": Vector3(float(at[0]), float(barracks["y"]), float(at[1])),
	}

## The ground (x, z) of every point of the raid, for its yard: the wall, the entries, the stops and the home soldiers' points.
static func _raid_xz(points: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var wall: Vector3 = points["wall"]
	out.append(Vector2(wall.x, wall.z))
	for key in ["entries", "stops", "defenders"]:
		for p: Vector3 in points[key]:
			out.append(Vector2(p.x, p.z))
	return out

## The guide points `prefix_0`, `prefix_1`, ... of the layout, in order, as metres.
func _ring_of(prefix: String) -> Array:
	var out: Array = []
	var i := 0
	while _camp["guide"]["points"].has("%s_%d" % [prefix, i]):
		var key := "%s_%d" % [prefix, i]
		var xz := _guide_xz(key)
		out.append(Vector3(xz.x, _guide_y(key), xz.y))
		i += 1
	return out

## A guide point's ground (x, z) in metres.
func _guide_xz(key: String) -> Vector2:
	var at: Array = _camp["guide"]["points"][key]["pos"]
	return Vector2(float(at[0]), float(at[1]))

func _guide_y(key: String) -> float:
	return float(_camp["guide"]["points"][key]["y"])

## Whether a figure at `at` may stand: false while the raid plays and it is inside the raid's yard.
func _clear_of_raid(at: Vector3) -> bool:
	return _raid == null or not CampRaidModel.in_raid_area(Vector2(at.x, at.z), _raid_area)

## A layout point ([x, y, z] in metres) as a vector.
static func _vec3(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

## The material of a figure now: the toon with its ink while the view is close, the toon alone when zoomed out.
func _figure_material() -> ShaderMaterial:
	return _toon if _figure_ink else _toon_flat

## Plays a figure's action when it changes (walk while it moves, idle when it stops).
func _play(s: Dictionary, action: String) -> void:
	if s["action"] == action or s["anim"] == null:
		return
	s["action"] = action
	(s["anim"] as AnimationPlayer).play(action)

## A model's scene with its materials set: the ground gets the earth texture, everything else the toon atlas and ink.
func _instance(model: String) -> Node3D:
	var path := CampLiveModel.path(model)
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var is_rock := "rocks" in String(mesh.name)
		var terrain := model.begins_with(CampLiveModel.ROOT + "terrain/")
		mesh.material_override = _toon_flat if terrain and is_rock else (_earth if terrain else _toon)
		# The eave tiles cast no shadow: their steps would show as a saw-tooth on the sunlit walls.
		if "_tiles" in String(mesh.name):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Merges the meshes of static models into one mesh per material group, with each part's transform baked in: every mesh costs a
## draw call (and the toon's ink pass a second), so a building or a stretch of terrain becomes a few draws. Groups are the body, the
## eave tiles (no shadow), the earth and the rock of the ground, split again by `bucket` (a key per root, so the terrain keeps its
## culling). The merged meshes are children of `target`; the roots are freed unless they are the target. Look is unchanged.
func _merge(roots: Array, target: Node3D, bucket: Callable = Callable()) -> void:
	var groups := {}
	for root in roots:
		var model_root := root as Node3D
		var key_root := "" if not bucket.is_valid() else str(bucket.call(model_root))
		for child in model_root.find_children("*", "MeshInstance3D", true, false):
			var part := child as MeshInstance3D
			if part.mesh == null:
				continue
			var key := "%s|%d|%s" % [key_root, part.material_override.get_instance_id(), str("_tiles" in String(part.name))]
			if not groups.has(key):
				groups[key] = {"tool": SurfaceTool.new(), "material": part.material_override, "shadow": part.cast_shadow}
				(groups[key]["tool"] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			var tool := groups[key]["tool"] as SurfaceTool
			var xf := _chain(part, target)
			for surface in range(part.mesh.get_surface_count()):
				tool.append_from(part.mesh, surface, xf)
			part.get_parent().remove_child(part)
			part.queue_free()
	for root in roots:
		if root != target and root.get_parent() == target:
			target.remove_child(root)
			(root as Node).queue_free()
	for key in groups:
		var group: Dictionary = groups[key]
		var merged := MeshInstance3D.new()
		merged.name = "merged_%d" % groups.keys().find(key)
		merged.mesh = (group["tool"] as SurfaceTool).commit()
		merged.material_override = group["material"]
		merged.cast_shadow = group["shadow"]
		target.add_child(merged)

## The world box of every mesh under `node` (it must be in the tree).
func _world_box(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

# The transform of a node relative to the model's root (the glb nodes are usually identity; the walk keeps it exact).
func _chain(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node3D = node
	while n != null and n != root:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf

func _find_player(node: Node) -> AnimationPlayer:
	var found := node.find_children("*", "AnimationPlayer", true, false)
	return found[0] as AnimationPlayer if not found.is_empty() else null
