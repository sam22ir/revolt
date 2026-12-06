extends Node3D
## The isometric test scene: dev only, reached from the main scene with `?scene=iso_test` (web) or `--iso-test`. Models are placed
## from data/iso_test_layout.json; the camera looks down at 30 degrees, round at 45; soldiers walk a loop; a frame-rate number sits in
## the corner. Not part of the game: nothing here is user-facing text.

const LAYOUT_PATH := "res://data/iso_test_layout.json"
const ART := "res://art/iso_test/"
const ATLAS := "res://art/iso_test/materials/iso_atlas.webp"
const TOON := preload("res://shaders/iso_toon.gdshader")
const INK := preload("res://shaders/camp_3d_outline.gdshader")
const ELEVATION_DEG := 30.0
const YAW_DEG := 45.0
const DEFAULT_SIZE := 30.0
const MIN_SIZE := 7.0
const MAX_SIZE := 46.0
const WHEEL_STEP := 1.12
const INK_PX := 2.4  # the ink's thickness in screen pixels, at any zoom
const PEOPLE_SCALE := 1.5  # the soldiers read better at 1.5x the metre-true size
const SUN_ROTATION := Vector3(-52.0, -35.0, 0.0)
const BLOB := preload("res://shaders/iso_blob.gdshader")
const SHADOW_MAP := 3072  # the sun's shadow map: the smallest size that keeps the wall edges clean at the default view
const SHADOW_RANGE := 70.0  # metres from the camera: the view reaches at most MAX_SIZE and the camera sits 60 m back
const MULTI := ["iso_pine", "iso_crate", "iso_sandbags"]  # repeated props: one MultiMeshInstance3D per mesh
const BLOB_SIZE := 1.8  # the soldier's disc, in metres across (1.3 m was too faint on the phone; the shader keeps it soft)

var _camera := Camera3D.new()
var _target := Vector3.ZERO
var _size := DEFAULT_SIZE
var _earth_tex: Texture2D
var _toon: ShaderMaterial
var _earth: ShaderMaterial
var _ink: ShaderMaterial
var _soldiers: Array[Dictionary] = []
var _touches: Dictionary = {}
var _touch_gap := 0.0
var _fps := Label.new()
var _blobs: MultiMesh
var _fps_time := 0.0
var _clock := 0.0

func _ready() -> void:
	_build_environment()
	_earth_tex = load(ART + "ground_earth.webp")
	_build_materials()
	_build_camera()
	var layout := _read_layout()
	_place_objects(layout.get("objects", []))
	_spawn_loops(layout.get("loops", []))
	_build_fps()

func _process(delta: float) -> void:
	_clock += delta
	for idx in range(_soldiers.size()):
		var s := _soldiers[idx]
		var node := s["node"] as Node3D
		var angle := IsoPathMath.angle_at(s["phase"], s["speed"], s["radius"], _clock, s["clockwise"])
		var p := IsoPathMath.point_on_loop(s["centre"], s["radius"], angle)
		node.position = Vector3(p.x, 0.0, p.y)
		node.rotation.y = IsoPathMath.yaw_for_direction(IsoPathMath.heading(angle, s["clockwise"]))
		_blobs.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(BLOB_SIZE, 1.0, BLOB_SIZE)), Vector3(p.x, 0.02, p.y)))
	_fps_time += delta
	if _fps_time >= 0.25:
		_fps_time = 0.0
		_fps.text = "%d  %dk  %d  %d" % [Engine.get_frames_per_second(), _counter(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, _counter(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _counter(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)]

func _counter(id: Performance.Monitor) -> int:
	return int(Performance.get_monitor(id))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.0 / WHEEL_STEP)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(WHEEL_STEP)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and _touches.is_empty():
		_pan(event.relative)
	elif event is InputEventMagnifyGesture:
		_zoom(1.0 / event.factor)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_touch_gap = _pinch_gap()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_pan(event.relative)
		elif _touches.size() == 2:
			var gap := _pinch_gap()
			if _touch_gap > 0.0 and gap > 0.0:
				_zoom(_touch_gap / gap)
			_touch_gap = gap

func _pinch_gap() -> float:
	if _touches.size() != 2:
		return 0.0
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2)

func _pan(delta_px: Vector2) -> void:
	# Screen px to metres on the ground: the view is _size metres high; the ground is foreshortened by the elevation.
	var k := _size / get_viewport().get_visible_rect().size.y
	var xform := _camera.global_transform.basis
	var right := Vector3(xform.x.x, 0.0, xform.x.z).normalized()
	var forward := Vector3(-xform.z.x, 0.0, -xform.z.z).normalized()
	_target -= right * delta_px.x * k - forward * delta_px.y * k / sin(deg_to_rad(ELEVATION_DEG))
	_place_camera()

## How far the view can zoom out, in metres of height.
func _max_size() -> float:
	return MAX_SIZE

func _zoom(factor: float) -> void:
	_size = clampf(_size * factor, MIN_SIZE, _max_size())
	_place_camera()

func _build_environment() -> void:
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP, false)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("e6d7bb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f4e4c6")
	env.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff1d6")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	# The view is at most MAX_SIZE metres high and the camera sits 60 m back, so 90 m covers every visible shadow with room to spare.
	sun.directional_shadow_max_distance = SHADOW_RANGE
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_split_1 = 1.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 0.6
	sun.shadow_blur = 3.5
	sun.rotation_degrees = SUN_ROTATION
	add_child(sun)

func _build_camera() -> void:
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.1
	_camera.far = 400.0
	add_child(_camera)
	_place_camera()

func _place_camera() -> void:
	_camera.size = _size
	if _ink != null:
		# Metres per pixel of the view, times the ink's pixel width: the same thickness on screen at every zoom.
		_ink.set_shader_parameter("width", INK_PX * _size / get_viewport().get_visible_rect().size.y)
	var el := deg_to_rad(ELEVATION_DEG)
	var yaw := deg_to_rad(YAW_DEG)
	var dir := Vector3(sin(yaw) * cos(el), sin(el), cos(yaw) * cos(el))
	_camera.look_at_from_position(_target + dir * 60.0, _target, Vector3.UP)

func _read_layout() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	return parsed if parsed is Dictionary else {}

func _place_objects(items: Array) -> void:
	var repeated := {}
	for item in items:
		var model := String(item["model"])
		if _is_multi(model):
			if not repeated.has(model):
				repeated[model] = []
			repeated[model].append(item)
			continue
		var node := _instance(model)
		if node == null:
			continue
		node.name = String(item["id"])
		var at: Array = item["pos"]
		node.position = Vector3(float(at[0]), float(item.get("y", 0.0)), float(at[1]))
		node.rotation_degrees.y = float(item.get("rot", 0.0))
		add_child(node)
	for model in repeated:
		_place_multi(String(model), repeated[model])

func _place_multi(model: String, items: Array) -> void:
	var scene := load(_model_path(model)) as PackedScene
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
			var stretch := Basis.from_scale(_scale_of(items[i]))
			var origin := Vector3(float(at[0]), float(items[i].get("y", 0.0)), float(at[1]))
			mm.set_instance_transform(i, Transform3D(turn * stretch, origin) * local)
		var inst := MultiMeshInstance3D.new()
		inst.name = "%s_%s" % [model, part.name]
		inst.multimesh = mm
		inst.material_override = _toon
		add_child(inst)
	root.free()

# The transform of a node relative to the model's root (the glb nodes are usually identity, but the walk keeps it exact).
func _chain(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node3D = node
	while n != null and n != root:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf

func _spawn_loops(loops: Array) -> void:
	var total := 0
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
			var node := _instance("iso_soldier")
			if node == null:
				continue
			node.name = "%s_%d" % [loop["id"], i]
			add_child(node)
			for mesh in node.find_children("*", "MeshInstance3D", true, false):
				(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var anim := _find_player(node)
			if anim != null:
				anim.play("walk")
			_soldiers.append({
				"node": node,
				"centre": Vector2(float(at[0]), float(at[1])),
				"radius": float(loop["radius"]),
				"speed": float(loop["speed"]),
				"clockwise": bool(loop["clockwise"]),
				"phase": TAU * i / count,
			})

func _instance(model: String) -> Node3D:
	var scene := load(_model_path(model)) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	if model == "iso_soldier":
		node.scale = Vector3.ONE * PEOPLE_SCALE
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		# The ground is the earth texture (no ink: it is flat); the boulders on it are toon, with ink.
		var is_rock := "rocks" in String(mesh.name)
		mesh.material_override = _earth if _is_earth(model) and not is_rock else _toon
		# The eave tiles (a separate mesh from the export) cast no shadow: their steps would show as a saw-tooth on the sunlit walls.
		if "_tiles" in String(mesh.name):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## The file a model's name stands for. A subclass can point other names elsewhere.
func _model_path(model: String) -> String:
	return ART + model + ".glb"

## Whether a model is a repeated prop (one MultiMeshInstance3D per mesh).
func _is_multi(model: String) -> bool:
	return model in MULTI

## Whether a model is ground drawn with the earth texture (no ink).
func _is_earth(model: String) -> bool:
	return model == "iso_ground"

## A repeated prop's own size and stretch (1 on every axis when the layout gives none).
func _scale_of(item: Dictionary) -> Vector3:
	var s: Array = item.get("scale", [1.0, 1.0, 1.0])
	return Vector3(float(s[0]), float(s[1]), float(s[2]))

func _find_player(node: Node) -> AnimationPlayer:
	var found := node.find_children("*", "AnimationPlayer", true, false)
	return found[0] as AnimationPlayer if not found.is_empty() else null

func _build_materials() -> void:
	_ink = ShaderMaterial.new()
	_ink.shader = INK
	_toon = ShaderMaterial.new()
	_toon.shader = TOON
	_toon.next_pass = _ink
	_toon.set_shader_parameter("use_atlas", true)
	_toon.set_shader_parameter("atlas", load(ATLAS))
	_earth = ShaderMaterial.new()
	_earth.shader = TOON
	_earth.set_shader_parameter("use_earth", true)
	_earth.set_shader_parameter("earth", _earth_tex)

func _build_fps() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_fps.position = Vector2(8, 8)
	_fps.add_theme_color_override("font_color", Color.BLACK)
	_fps.add_theme_font_size_override("font_size", 18)
	layer.add_child(_fps)
