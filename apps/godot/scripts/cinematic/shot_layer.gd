class_name ShotLayer
extends Control
## One shot of the opening movie (CinematicModel) drawn full screen: the painted plate framed by the camera (`apply`), with the lights
## and particles of its `fx` riding on points of the picture, so they follow the camera. The launch screen uses the camp shot of it
## too (TitleBackdrop). It only shows; the time and the camera come from the owner.

var _index := -1
var _viewport := Vector2.ZERO
var _picture := TextureRect.new()
## One entry per effect: {spec, node, seed}.
var _effects: Array = []
var _built := false

static var _soft_texture: GradientTexture2D = null

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)

## Shows shot `index` (a CinematicModel.SHOTS entry) with its plate `texture`.
func setup(index: int, texture: Texture2D) -> void:
	_index = index
	_picture.texture = texture
	_built = false

## How many lights and particle emitters the shot has built (after the first `apply`).
func effect_count() -> int:
	return _effects.size()

func shot_index() -> int:
	return _index

## A soft round blob (white, clear at the edge): the light of a flame, a puff of smoke, a speck of dust.
static func soft() -> GradientTexture2D:
	if _soft_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		_soft_texture = GradientTexture2D.new()
		_soft_texture.gradient = gradient
		_soft_texture.fill = GradientTexture2D.FILL_RADIAL
		_soft_texture.fill_from = Vector2(0.5, 0.5)
		_soft_texture.fill_to = Vector2(1.0, 0.5)
		_soft_texture.width = 128
		_soft_texture.height = 128
	return _soft_texture

## Frames the plate for `view` ({zoom, at}) and moves the effects with it. `t` is the movie's time, for the flames.
func apply(view: Dictionary, t: float) -> void:
	if _index < 0:
		return
	# Before the first layout pass the node has no size yet: the screen's own is the same thing.
	_viewport = size if size.x >= 1.0 else get_viewport_rect().size
	if _viewport.x < 1.0:
		return
	var zoom := float(view["zoom"])
	var s := CinematicModel.scale_for(_viewport, zoom)
	var rect := CinematicModel.view_rect(_viewport, zoom, view["at"])
	_picture.size = CinematicModel.PLATE_SIZE * s
	_picture.position = -rect.position * s
	if not _built:
		_build_effects(CinematicModel.scale_for(_viewport, 1.0))
	for e: Dictionary in _effects:
		var spec: Dictionary = e["spec"]
		var node: Node = e["node"]
		if not spec.has("anchor"):
			continue
		var at := CinematicModel.to_screen(_viewport, view, CinematicModel.anchor(CinematicModel.shot_id(_index), String(spec["anchor"])))
		if node is TextureRect:
			var r := float(spec["radius"]) * s
			var glow: TextureRect = node
			glow.size = Vector2(r, r) * 2.0
			glow.position = at - glow.size * 0.5
			var color: Color = spec["color"]
			var flick := 1.0 - float(spec["flicker"]) * (1.0 - CinematicModel.flicker(t, float(e["seed"])))
			glow.modulate = Color(color.r, color.g, color.b, float(spec["strength"]) * flick)
		elif node is CPUParticles2D:
			(node as CPUParticles2D).position = at

func _build_effects(s0: float) -> void:
	_built = true
	for e: Dictionary in _effects:
		(e["node"] as Node).queue_free()
	_effects.clear()
	var id := CinematicModel.shot_id(_index)
	var seed_ := 0.0
	for spec: Dictionary in CinematicModel.fx(_index):
		seed_ += 1.7
		if spec.has("anchor") and CinematicModel.anchor(id, String(spec["anchor"])).x < 0.0:
			continue
		var node: Node = null
		match String(spec["kind"]):
			"glow":
				node = _glow()
			"embers":
				node = _embers(s0, float(spec["radius"]))
			"smoke":
				node = _smoke(s0, float(spec["radius"]))
			"motes":
				node = _motes(s0)
		if node != null:
			add_child(node)
			_effects.append({"spec": spec, "node": node, "seed": seed_})

static func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

func _glow() -> TextureRect:
	var g := TextureRect.new()
	g.texture = soft()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.material = _additive()
	return g

static func _ramp(stops: Array) -> Gradient:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for st: Array in stops:
		offsets.append(float(st[0]))
		colors.append(st[1])
	g.offsets = offsets
	g.colors = colors
	return g

## Sparks lifting off the fire.
func _embers(s0: float, radius: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = soft()
	p.material = _additive()
	p.amount = 22
	p.lifetime = 2.6
	p.preprocess = 2.6
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * s0
	p.direction = Vector2(0.12, -1.0)
	p.spread = 30.0
	p.initial_velocity_min = 70.0 * s0
	p.initial_velocity_max = 170.0 * s0
	p.gravity = Vector2(0, -20.0 * s0)
	p.damping_min = 15.0
	p.damping_max = 35.0
	p.scale_amount_min = 0.05 * s0 * 1.6
	p.scale_amount_max = 0.14 * s0 * 1.6
	p.color_ramp = _ramp([[0.0, Color(1.0, 0.86, 0.5, 0.95)], [0.5, Color(1.0, 0.45, 0.12, 0.8)], [1.0, Color(0.9, 0.2, 0.05, 0.0)]])
	return p

## A thin plume that grows as it rises and fades.
func _smoke(s0: float, radius: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = soft()
	p.amount = 16
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * s0
	p.direction = Vector2(0.3, -1.0)
	p.spread = 8.0
	p.initial_velocity_min = 24.0 * s0
	p.initial_velocity_max = 42.0 * s0
	p.scale_amount_min = 0.35 * s0 * 1.6
	p.scale_amount_max = 0.55 * s0 * 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 2.6))
	p.scale_amount_curve = grow
	p.color_ramp = _ramp([[0.0, Color(0.96, 0.86, 0.76, 0.0)], [0.2, Color(0.96, 0.86, 0.76, 0.2)], [1.0, Color(0.8, 0.7, 0.66, 0.0)]])
	return p

## Specks of dust drifting in the light, over the whole picture.
func _motes(s0: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = soft()
	p.material = _additive()
	p.amount = 38
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.position = _viewport * 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = _viewport * 0.5
	p.direction = Vector2(0.5, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = 4.0 * s0
	p.initial_velocity_max = 16.0 * s0
	p.scale_amount_min = 0.04 * s0 * 1.6
	p.scale_amount_max = 0.1 * s0 * 1.6
	p.color_ramp = _ramp([[0.0, Color(1.0, 0.9, 0.7, 0.0)], [0.3, Color(1.0, 0.9, 0.7, 0.55)], [1.0, Color(1.0, 0.9, 0.7, 0.0)]])
	return p
