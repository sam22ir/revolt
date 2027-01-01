class_name BattleGround
extends Control
## The land a battle is fought on: its picture, what a blast changes of it (the gate blown in, the truck burnt), the craters, its water
## running and the shade of the clouds that pass over. Under everything that stands on it (BattleStage), and it follows the same view.

const CRATERS: Array[String] = ["crater", "crater_b", "crater_big"]
const WATER := preload("res://visuals/parts/water.gdshader")
## Seconds a blast's fire hides the land before what it did is there to see.
const CHANGE_S := 0.07
## The earth a bundle throws up, by what is in the air of the ground; `LAND` for the lands with their own.
const SOIL := {"dust": Color(1.0, 0.98, 0.94), "embers": Color(0.60, 0.56, 0.62), "leaves": Color(0.86, 0.84, 0.74), "sand": Color(1.14, 1.08, 1.0)}
const SOIL_OF := {"vietnam": Color(1.0, 0.86, 0.74), "island": Color(1.04, 0.86, 0.74)}

var _ground: Dictionary = {}
var _world := Vector2.ONE
var _soil := Color.WHITE
var _plan: Dictionary = {}
var _seconds := 0.0
var _view := Transform2D.IDENTITY
var _light := Color.WHITE
var _land: Texture2D
var _after: Texture2D
var _mask: Texture2D
var _water := Control.new()
var _puff := CampLife.puff_texture()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water.set_anchors_preset(Control.PRESET_FULL_RECT)
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("across", true)
	_water.material = m
	_water.draw.connect(_draw_water)
	add_child(_water)

## The pictures a ground is made of.
static func pictures(ground: String) -> Array[String]:
	var out: Array[String] = [BattlePlaces.path(ground)]
	var facts := BattlePlaces.facts(ground)
	if facts.has("after"):
		out.append(BattlePlaces.path(ground, "_after"))
	if facts.get("water", false):
		out.append(BattlePlaces.path(ground, "_water"))
	return out

func show_plan(plan: Dictionary) -> void:
	_plan = plan
	var id := String(plan["ground"])
	_ground = BattlePlaces.facts(id)
	_world = BattlePlaces.world(id)
	_soil = SOIL_OF.get(BattlePlaces.land_of(id), SOIL.get(_ground["air"], Color.WHITE))
	_land = load(BattlePlaces.path(id))
	_after = load(BattlePlaces.path(id, "_after")) if _ground.has("after") else null
	_mask = load(BattlePlaces.path(id, "_water")) if _ground.get("water", false) else null
	_water.visible = _mask != null

func clear() -> void:
	_plan = {}
	_land = null
	_after = null
	_mask = null

func redraw(seconds: float, view: Transform2D, light: Color) -> void:
	_seconds = seconds
	_view = view
	_light = light
	queue_redraw()
	if _mask != null:
		var m: ShaderMaterial = _water.material
		m.set_shader_parameter("seconds", seconds)
		m.set_shader_parameter("light", Color(0.93, 0.98, 0.95) * light)
		_water.queue_redraw()

## The blast that changed the land for good, if it has gone off by now: seconds since, or -1.
static func broken(plan: Dictionary, t: float) -> float:
	for b: Dictionary in plan["blasts"]:
		if (b["gate"] or b.get("big", false)) and t >= float(b["at"]):
			return t - float(b["at"])
	return -1.0

## Whether a blast has torn up what grew at a spot.
static func torn(plan: Dictionary, at: Vector2, t: float) -> bool:
	for b: Dictionary in plan["blasts"]:
		if t >= float(b["at"]) and ((at - (b["pos"] as Vector2)) * Vector2(1.0, 2.0)).length() < 74.0:
			return true
	return false

func _draw() -> void:
	if _plan.is_empty():
		return
	draw_set_transform_matrix(_view)
	draw_texture_rect(_land, Rect2(Vector2.ZERO, _world), false, _light)
	var since := broken(_plan, _seconds)
	if _after != null and since > CHANGE_S:
		draw_texture_rect(_after, _ground["after"], false, _light)
	for i in (_plan["blasts"] as Array).size():
		var b: Dictionary = _plan["blasts"][i]
		if not b["gate"] and not b.get("big", false):
			_crater(i, b["pos"], _seconds - float(b["at"]))
	_clouds()

## The hole a bundle leaves, thrown open in a moment.
func _crater(i: int, at: Vector2, since: float) -> void:
	if since < CHANGE_S * 0.5:
		return
	var k := BattlePlaces.depth(_plan["ground"], at.y) * (0.94 + 0.12 * GroundMath.hash01(i, 5, 71)) * (0.6 + 0.4 * minf(1.0, since / 0.12))
	BattleStage.piece(self, CRATERS[i % CRATERS.size()], at, k * (0.8 if i % CRATERS.size() == 2 else 1.0), _soil * _light)

## The shade of two clouds, going slowly over.
func _clouds() -> void:
	if _plan["tactic"] == "night" or _ground["air"] in ["embers", "leaves"]:
		return
	for i in 2:
		var f := fposmod(_seconds * 0.021 + 0.55 * i + 0.1, 1.0)
		var at := Vector2(_world.x * (2.0 * f - 0.5), _world.y * (0.34 + 0.42 * i - 0.12 * f))
		for part: Array in [[Vector2.ZERO, 1.0], [Vector2(150, 30), 0.8], [Vector2(-140, 46), 0.72]]:
			BattleFx.soft(self, _puff, at + part[0], Vector2(560, 300) * float(part[1]), Color(0.12, 0.10, 0.16, 0.17))

func _draw_water() -> void:
	if _mask != null and not _plan.is_empty():
		_water.draw_set_transform_matrix(_view)
		_water.draw_texture_rect(_mask, Rect2(Vector2.ZERO, _world), false)
