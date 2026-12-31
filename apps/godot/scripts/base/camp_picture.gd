class_name CampPicture
extends Node2D
## The camp, back to front: the ground tiles, the shade the buildings throw, whoever is behind a building, the buildings (each one its
## own scene with moving parts, BuildingVisual; with scaffolding on the one being upgraded), then everyone else. The ground draws once,
## a building is made again only when its look changes, and the people and the moving parts follow the time they are told.

var draw_count := 0
## How much of the town stands, 0 to 1: the buildings appear one after another as it grows (the era jump's build-up).
var reveal := 1.0:
	set(v):
		reveal = clampf(v, 0.0, 1.0)
		_show_reveal()

## The layers, back to front: the ground, the shade the buildings throw, whoever is behind a building, the buildings, everyone else.
var _ground := Node2D.new()
var _water: ShaderMaterial
## How the water moves by land: a mountain stream runs, the wide river drifts, the sea's waves come in to the beach.
const FLOW := {"vietnam": 0.45, "island": -0.22}
var _shades := Node2D.new()
var _behind := Node2D.new()
var _houses := Node2D.new()
var _front := Node2D.new()
## The evening, the night and the lamps, over all of it.
var _light := CampLight.new()
## The boats and the mill, on the ground; the birds and the rain, over everyone.
var _scenery := CampSceneryLayer.new()
var _sky: CampSky
var _levels: Dictionary = {}
var _sites: Array = []
var _summary: Dictionary = {}
var _now_ms := 0
var _tiles: Array[Texture2D] = []
## Whose camp was laid out (CampArt.home).
var _land := LandLook.FIRST
## What stands on each building's place, by id: {key, node, shade, shade_rect}; `key` says what it was made for.
var _standing := {}
var _puff: GradientTexture2D
var _people := [[], []]

## Loads the ground and the figures. Called once.
func build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_puff = CampLife.puff_texture()
	_ground.draw.connect(_draw_ground)
	_shades.draw.connect(_draw_shades)
	_behind.draw.connect(func() -> void: _draw_figures(_behind, _people[0]))
	_front.draw.connect(func() -> void: _draw_figures(_front, _people[1]))
	_sky = CampSky.new(_puff)
	for part: Node2D in [_ground, _scenery, _shades, _behind, _houses, _front, _sky, _light]:
		add_child(part)
	_lay_ground()
	# One place per building, farthest first, so a nearer one is always over the one behind it.
	for id in CampLayout.buildings():
		var place := Node2D.new()
		place.name = id
		_houses.add_child(place)

## The ground of the camp's own land, and its water. Again when the player's land becomes known.
func _lay_ground() -> void:
	_land = CampArt.home
	_tiles.clear()
	for row in CampArt.rows():
		for col in CampArt.cols():
			_tiles.append(CampArt.ground_tile(col, row))
	for old in _ground.get_children():
		_ground.remove_child(old)
		old.queue_free()
	_water = null
	var mask := CampArt.water()
	if mask != null:
		var stream := _picture(mask, Rect2(Vector2.ZERO, CampLayout.world()))
		stream.name = "Water"
		_water = ShaderMaterial.new()
		_water.shader = preload("res://visuals/parts/water.gdshader")
		_water.set_shader_parameter("flow", FLOW.get(CampArt.home, 1.0))
		stream.material = _water
		_ground.add_child(stream)
	_scenery.lay()
	_ground.queue_redraw()

## What to draw: building levels, the buildings being upgraded, the time, and what the camp shows of the
## player's game (CampSummary; empty for none).
func set_state(levels: Dictionary, sites: Array, now_ms: int, summary: Dictionary = {}) -> void:
	_levels = levels
	_sites = sites
	_summary = summary
	_now_ms = now_ms
	if _land != CampArt.home:
		_lay_ground()
		_standing.clear()
	_people = sorted_figures()
	for id: String in CampLayout.buildings():
		_stand(id)
		var visual := _standing[id]["node"] as BuildingVisual
		if visual != null:
			visual.tick(now_ms, not summary.get("food_low", false))
	if _water != null:
		_water.set_shader_parameter("seconds", fposmod(now_ms / 1000.0, 600.0))
	var living := bool(summary.get("people", false)) and not CampArt.modern
	var rain := CampWeather.rain(now_ms, _land) if living else 0.0
	_scenery.show_time(now_ms)
	if living:
		_sky.show_time(now_ms, _land, rain, float(CampDay.light(now_ms)["night"]))
	_sky.visible = living
	_light.show_time(now_ms if summary.get("people", false) else -1, levels, summary, rain)
	_behind.queue_redraw()
	_front.queue_redraw()
	draw_count += 1

func look(id: String) -> int:
	return CampArt.look_for(int(_levels.get(id, 1)))

## Whether the building stands (level 1 and up); at level 0 its place is there, without it.
func built(id: String) -> bool:
	return CampLayout.built(_levels, id)

## Everyone at the time set, as [those behind a building, those in front of all]. A building at level 0 has no walls to hide behind.
func sorted_figures() -> Array:
	var behind := []
	var front := []
	for f: Dictionary in CampLife.figures(_now_ms, _summary):
		var hidden := false
		for id: String in CampLayout.buildings():
			hidden = hidden or (built(id) and CampArt.is_behind(id, look(id), f["at"]))
		(behind if hidden else front).append(f)
	return [behind, front]

func _draw_ground() -> void:
	# The land above the camp's edge, behind what hangs from the top bar: the first row of tiles seen in a mirror.
	_ground.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, -1.0))
	for i in mini(CampArt.cols(), _tiles.size()):
		var tile := CampLayout.world() / Vector2(CampArt.cols(), ceili(float(_tiles.size()) / CampArt.cols()))
		_ground.draw_texture_rect(_tiles[i], Rect2(Vector2(i * tile.x, 0.0), tile), false)
	_ground.draw_set_transform(Vector2.ZERO)
	var size := CampLayout.world() / Vector2(CampArt.cols(), CampArt.rows())
	for i in _tiles.size():
		_ground.draw_texture_rect(_tiles[i], Rect2(Vector2(i % CampArt.cols(), i / CampArt.cols()) * size, size), false)

## The scene of a building's look (visuals/buildings/<id>/look_<n>.tscn), standing on its front corner; a building without one (the
## modern town's) is its plain picture.
static func _building(id: String, n: int) -> Node2D:
	var path := "res://visuals/buildings/%s/look_%d.tscn" % [id, n]
	if not CampArt.modern and ResourceLoader.exists(path):
		var visual := (load(path) as PackedScene).instantiate() as Node2D
		visual.position = CampArt.base(id, n)[1]
		if CampArt.home != LandLook.FIRST:
			# The same building as another land builds it: the moving parts are at the same places, the picture is that land's.
			var body := (visual as BuildingVisual).body()
			var box := CampArt.body_rect(id, n)
			body.texture = CampArt.body(id, n)
			body.position = box.position - visual.position
			body.scale = box.size / body.texture.get_size()
			for part in visual.get_children():
				if part is FlagPart:
					(part as FlagPart).fly(CampArt.home)
		return visual
	return _picture(CampArt.body(id, n), CampArt.body_rect(id, n))

static func _picture(tex: Texture2D, rect: Rect2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = rect.position
	s.scale = rect.size / tex.get_size()
	return s

## Puts on a building's place what it shows now: its look (or its place before it), and scaffolding while it is upgraded. Only when that changed.
func _stand(id: String) -> void:
	var up := built(id)
	var n := look(id)
	var level := int(_levels.get(id, 1))
	var key := "%s|%d|%s" % [up, level, _sites.has(id)]
	if _standing.has(id) and _standing[id]["key"] == key:
		return
	var place := _houses.get_node(id) as Node2D
	for old in place.get_children():
		place.remove_child(old)
		old.queue_free()
	var node := _building(id, n) if up else _picture(CampArt.place(id), CampLayout.plot_rect(id))
	place.add_child(node)
	if up:
		var gains := Node2D.new()
		gains.name = "Gains"
		for piece: Dictionary in CampArt.grown(id, level)["pieces"]:
			gains.add_child(_picture(load(piece["picture"]), piece["rect"]))
		place.add_child(gains)
	if _sites.has(id):
		place.add_child(_picture(CampArt.scaffold(id), CampArt.scaffold_rect(id)))
	_standing[id] = {"key": key, "node": node, "shade": CampArt.shade(id, n) if up else null, "shade_rect": CampArt.shade_rect(id, n) if up else Rect2()}
	_show_reveal()

## Lets a building stand over the dark that falls on the camp (CampSpotlight), or puts it back among the others.
func lift(id: String, up: bool) -> void:
	var place := _houses.get_node_or_null(id) as Node2D
	if place == null:
		return
	place.z_as_relative = not up
	place.z_index = CampSpotlight.Z + 2 if up else 0
	if not up:
		place.scale = Vector2.ONE
		place.position = Vector2.ZERO

## Draws a building `size` times as big, standing where it stood.
func jump(id: String, size: float, foot: Vector2) -> void:
	var place := _houses.get_node_or_null(id) as Node2D
	if place != null:
		place.scale = Vector2.ONE * size
		place.position = foot * (1.0 - size)

## How much of each building shows while the town builds up.
func _show_reveal() -> void:
	var ids := CampLayout.buildings()
	for i in ids.size():
		var place := _houses.get_node_or_null(ids[i]) as Node2D
		if place != null:
			place.modulate.a = EraTransformModel.piece_alpha(reveal, i, ids.size())
	_shades.queue_redraw()

func _draw_shades() -> void:
	var ids := CampLayout.buildings()
	for i in ids.size():
		if not _standing.has(ids[i]) or _standing[ids[i]]["shade"] == null:
			continue
		var a := EraTransformModel.piece_alpha(reveal, i, ids.size())
		if a > 0.0:
			_shades.draw_texture_rect(_standing[ids[i]]["shade"], _standing[ids[i]]["shade_rect"], false, Color(1, 1, 1, a))

func _draw_figures(on: Node2D, list: Array) -> void:
	for f: Dictionary in list:
		var kind: String = f["kind"]
		if f.get("vehicle", false):
			_draw_vehicle(on, f)
			continue
		if FigureLibrary.has(kind):
			var shown := Color(1, 1, 1, float(f.get("alpha", 1.0)))
			var width := FigureLibrary.shadow_of(kind)
			on.draw_texture_rect(_puff, Rect2(f["at"] - Vector2(width, width * 0.5) * 0.5, Vector2(width, width * 0.5)), false, CampLife.GROUND_SHADOW * shown)
			on.draw_texture_rect_region(FigureLibrary.texture(kind, f["clip"]), FigureLibrary.rect(kind, f["clip"], f["at"]), FigureLibrary.region(kind, f["clip"], f["dir"], f["frame"]), shown)
			continue
		# A still thing's picture has its shade in it.
		var picture := CampLife.still(kind)
		if picture != null:
			var size := picture.get_size() * FigureLibrary.SCALE
			on.draw_texture_rect(picture, Rect2(f["at"] - Vector2(size.x * 0.5, size.y * CampLife.STILL_FOOT), size), false)

## A tank or truck on the road: its shade, then its picture (mirrored when it heads down and left), faded at the ends of its route.
func _draw_vehicle(on: Node2D, f: Dictionary) -> void:
	var kind: String = f["kind"]
	var at: Vector2 = f["at"]
	var tint := Color(1, 1, 1, float(f["alpha"]))
	var width := ModernTraffic.picture(kind).get_width() * ModernTraffic.SCALE * 0.9
	on.draw_texture_rect(_puff, Rect2(at - Vector2(width, width * 0.5) * 0.5, Vector2(width, width * 0.5)), false, Color(CampLife.GROUND_SHADOW, CampLife.GROUND_SHADOW.a * tint.a))
	on.draw_texture_rect(ModernTraffic.picture(kind), ModernTraffic.rect(kind, at, f["flip"]), false, tint)
