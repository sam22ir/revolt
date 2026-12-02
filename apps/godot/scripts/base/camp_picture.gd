class_name CampPicture
extends Node2D
## The camp, drawn back to front: the ground tiles, the shade the buildings throw, whoever is behind a building, the buildings
## (with scaffolding on the one being upgraded), then everyone else. The ground draws once; the rest redraws when told the time.

var draw_count := 0
## How much of the town stands, 0 to 1: the buildings appear one after another as it grows (the era jump's build-up).
var reveal := 1.0:
	set(v):
		reveal = clampf(v, 0.0, 1.0)
		queue_redraw()

var _ground := Node2D.new()
var _levels: Dictionary = {}
var _upgrading := ""
var _summary: Dictionary = {}
var _now_ms := 0
var _tiles: Array[Texture2D] = []
var _bodies := {}
var _scaffold: Texture2D
var _scaffold_of := ""
var _puff: GradientTexture2D
var _plot: Texture2D
var _house: Texture2D

## Loads the ground and the figures. Called once.
func build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for row in CampArt.rows():
		for col in CampArt.cols():
			_tiles.append(CampArt.ground_tile(col, row))
	_puff = CampLife.puff_texture()
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)

## What to draw: building levels, the building being upgraded ("" for none), the time, and what the camp shows of the
## player's game (CampSummary; empty for none).
func set_state(levels: Dictionary, upgrading: String, now_ms: int, summary: Dictionary = {}) -> void:
	_levels = levels
	_upgrading = upgrading
	_summary = summary
	_now_ms = now_ms
	queue_redraw()

func look(id: String) -> int:
	return CampArt.look_for(int(_levels.get(id, 1)))

## Whether the building stands (level 1 and up); at level 0 it is an empty plot, or the plain house for the HQ.
func built(id: String) -> bool:
	return CampLayout.built(_levels, id)

## The picture of an unbuilt building's plot or house, and where it stands in world units.
func _unbuilt_rect(id: String) -> Rect2:
	if CampLayout.unbuilt_picture(id) == "house":
		return GuideArt.piece_rect("hq_house", CampLayout.house_point(id))
	return CampLayout.plot_rect(id)

func _unbuilt_texture(id: String) -> Texture2D:
	if CampLayout.unbuilt_picture(id) == "house":
		if _house == null:
			_house = GuideArt.texture("hq_house")
		return _house
	if _plot == null:
		_plot = CampArt.plot()
	return _plot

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
	var size := CampLayout.world() / Vector2(CampArt.cols(), CampArt.rows())
	for i in _tiles.size():
		_ground.draw_texture_rect(_tiles[i], Rect2(Vector2(i % CampArt.cols(), i / CampArt.cols()) * size, size), false)

## The pictures of the look a building shows now; another look's are let go.
func _pictures(id: String) -> Dictionary:
	var n := look(id)
	if not _bodies.has(id) or _bodies[id]["look"] != n:
		_bodies[id] = {
			"look": n,
			"body": CampArt.body(id, n),
			"body_rect": CampArt.body_rect(id, n),
			"shade": CampArt.shade(id, n),
			"shade_rect": CampArt.shade_rect(id, n),
		}
	return _bodies[id]

func _draw() -> void:
	draw_count += 1
	var ids := CampLayout.buildings()
	for i in ids.size():
		if not built(ids[i]):
			continue
		var p := _pictures(ids[i])
		var a := EraTransformModel.piece_alpha(reveal, i, ids.size())
		if a > 0.0:
			draw_texture_rect(p["shade"], p["shade_rect"], false, Color(1, 1, 1, a))
	var figures := sorted_figures()
	_draw_figures(figures[0])
	for i in ids.size():
		var id := ids[i]
		var a := EraTransformModel.piece_alpha(reveal, i, ids.size())
		if a <= 0.0:
			continue
		if built(id):
			var p := _pictures(id)
			draw_texture_rect(p["body"], p["body_rect"], false, Color(1, 1, 1, a))
		else:
			draw_texture_rect(_unbuilt_texture(id), _unbuilt_rect(id), false, Color(1, 1, 1, a))
		if id == _upgrading:
			if _scaffold_of != id:
				_scaffold_of = id
				_scaffold = CampArt.scaffold(id)
			# An unbuilt HQ is the plain house: its scaffold covers the house's footprint, not the building body's.
			var scaffold_at := CampArt.scaffold_rect(id) if built(id) else _unbuilt_rect(id)
			draw_texture_rect(_scaffold, scaffold_at, false)
	_draw_figures(figures[1])

func _draw_figures(list: Array) -> void:
	for f: Dictionary in list:
		var kind: String = f["kind"]
		if f.get("vehicle", false):
			_draw_vehicle(f)
			continue
		var sheet := CampLife.sheet_kind(kind)
		var picture: Texture2D = CampLife.still(kind) if sheet == "" else null
		if sheet == "" and picture == null:
			continue
		# A still thing's picture has its shade in it.
		var width := CampLife.width_of(kind)
		if sheet != "":
			draw_texture_rect(_puff, Rect2(f["at"] - Vector2(width, width * 0.5) * 0.5, Vector2(width, width * 0.5)), false, CampLife.GROUND_SHADOW)
		if sheet != "":
			var cell := CampLife.cell(sheet, f["dir"], f["frame"])
			draw_texture_rect_region(CampLife.sheet(sheet), Rect2(f["at"] - CampLife.FOOT * CampLife.FIGURE_SCALE, CampLife.CELL * CampLife.FIGURE_SCALE), cell)
		else:
			var size := picture.get_size() * CampLife.FIGURE_SCALE
			draw_texture_rect(picture, Rect2(f["at"] - Vector2(size.x * 0.5, size.y * CampLife.STILL_FOOT), size), false)

## A tank or truck on the road: its shade, then its picture (mirrored when it heads down and left), faded at the ends of its route.
func _draw_vehicle(f: Dictionary) -> void:
	var kind: String = f["kind"]
	var at: Vector2 = f["at"]
	var tint := Color(1, 1, 1, float(f["alpha"]))
	var width := ModernTraffic.picture(kind).get_width() * ModernTraffic.SCALE * 0.9
	draw_texture_rect(_puff, Rect2(at - Vector2(width, width * 0.5) * 0.5, Vector2(width, width * 0.5)), false, Color(CampLife.GROUND_SHADOW, CampLife.GROUND_SHADOW.a * tint.a))
	draw_texture_rect(ModernTraffic.picture(kind), ModernTraffic.rect(kind, at, f["flip"]), false, tint)
