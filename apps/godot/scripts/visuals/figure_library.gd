class_name FigureLibrary
extends RefCounted
## Every figure the game can draw, read from the folders in visuals/figures (visuals/README.md): a folder is a figure, its figure.json
## says what it is, and sheets.json (written by tools/blender/figure_render.py) how to read its sheets. Adding a figure is adding a
## folder: no list here or anywhere else names them. Pure lookups: the caller gives the time or the distance walked.

const ROOT := "res://visuals/figures/"
const WAYS := 8
## World units per sheet px (the sheets have 1.5 px per painting px, the world half).
const SCALE := 1.0 / 3.0
## What all the figures may take in the phone's memory, in MB (mipmaps not counted), and one figure alone. A test holds them. Raised from 48 when
## the camp got its own people (27 Dec 2026) and to 84 with the animals of the far lands (31 Dec 2026), which are never loaded together; those marked `lazy` (the battle's, a homecoming's) load only when they are first drawn.
const BUDGET_MB := 84.0
const BUDGET_ONE_MB := 11.0
## And those of the battle picture together, which it loads when it opens and lets go of when it closes (release).
const BUDGET_BATTLE_MB := 58.0

static var _figures: Dictionary = {}
## The land whose people are drawn: those it dresses its own way have their sheets in visuals/figures_<land>/ (visuals/README.md).
static var _land := LandLook.FIRST

static func use_land(land: String) -> void:
	if land != _land:
		_land = land
		_figures = {}
		_cards = {}

static func _dressed(id: String) -> String:
	var own := "res://visuals/figures_%s/%s/" % [_land, id]
	return own if _land != LandLook.FIRST and FileAccess.file_exists(own + "sheets.json") else ROOT + id + "/"
static var _textures := {}
static var _cards := {}

## All that drawing one figure of a crowd needs, looked up once: {texture, cell, foot, fps, frames, columns (by way)}.
static func card(id: String, wanted: String) -> Dictionary:
	var key := id + "/" + wanted
	if not _cards.has(key):
		var c := clip(id, wanted)
		var columns := PackedInt32Array()
		for way in WAYS:
			columns.append(column(c["ways"], way))
		_cards[key] = {"texture": texture(id, wanted), "cell": c["cell"], "foot": c["foot"], "fps": float(c["fps"]), "frames": int(c["frames"]), "columns": columns}
	return _cards[key]

static func _all() -> Dictionary:
	if _figures.is_empty():
		for entry in ResourceLoader.list_directory(ROOT):
			if entry.ends_with("/"):
				var id := entry.trim_suffix("/")
				var figure := _read(id)
				if not figure.is_empty():
					_figures[id] = figure
	return _figures

static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

## A figure's two files as one: its settings, with every clip's sheet facts merged in and its gaps filled. {} when it has not been
## rendered yet, so a half-made folder is left out instead of breaking the camp.
static func _read(id: String) -> Dictionary:
	var figure := _json(ROOT + id + "/figure.json")
	var dir := _dressed(id)
	var sheets := _json(dir + "sheets.json")
	var clips := {}
	for name: String in figure.get("clips", {}):
		if not sheets.has(name):
			continue
		var clip: Dictionary = figure["clips"][name].duplicate()
		clip.merge(sheets[name], true)
		var ways: Array[int] = []
		for w: Variant in clip.get("ways", range(WAYS)):
			ways.append(int(w))
		clips[name] = {
			"path": String(clip.get("sheet", dir + name + ".webp")),
			"frames": int(clip["frames"]),
			"fps": float(clip.get("fps", 12.0)),
			"stride": float(clip.get("stride", 0.0)),
			"ways": ways,
			"cell": Vector2(clip["cell"][0], clip["cell"][1]),
			"foot": Vector2(clip["foot"][0], clip["foot"][1]),
		}
	if clips.is_empty():
		return {}
	return {
		"clips": clips, "first": clips.keys()[0], "shadow": float(figure.get("shadow", 17.0)),
		"talk": String(figure.get("talk", "")), "tap_width": float(figure.get("tap_width", 1.0)), "lazy": bool(figure.get("lazy", false)), "detail": float(figure.get("detail", 1.0)),
	}

static func ids() -> Array:
	return _all().keys()

static func has(id: String) -> bool:
	return _all().has(id)

## The names of a figure's clips.
static func clips_of(id: String) -> Array:
	return _all()[id]["clips"].keys() if has(id) else []

## The clip to play when `wanted` is asked for: that one, or the figure's first when it has no such clip.
static func clip_name(id: String, wanted: String) -> String:
	var figure: Dictionary = _all()[id]
	return wanted if figure["clips"].has(wanted) else String(figure["first"])

static func clip(id: String, wanted: String) -> Dictionary:
	return _all()[id]["clips"][clip_name(id, wanted)]

## The frame of a clip at a time.
static func frame_at(id: String, wanted: String, now_ms: float, offset := 0) -> int:
	var c := clip(id, wanted)
	return posmod(floori(now_ms / 1000.0 * float(c["fps"])) + offset, int(c["frames"]))

## The frame of a walk after `distance` world units over the ground (CampLife.ground_along): the feet keep to the ground at any speed.
static func frame_walked(id: String, distance: float) -> int:
	var c := clip(id, "walk")
	if float(c["stride"]) <= 0.0:
		return 0
	return posmod(floori(distance / float(c["stride"]) * float(c["frames"])), int(c["frames"]))

static func texture(id: String, wanted: String) -> Texture2D:
	var path := String(clip(id, wanted)["path"])
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]

## The sheets of one figure.
static func paths_of(id: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in clips_of(id):
		out.append(String(clip(id, name)["path"]))
	return out

## Lets go of a figure's pictures, for those only one picture uses (the battle's): they come back when they are next drawn.
static func release(id: String) -> void:
	for name: String in clips_of(id):
		_textures.erase(String(clip(id, name)["path"]))
		_cards.erase(id + "/" + name)

## Sheet px per painting px ("detail" in figure.json draws it finer than the 1.5 of the camp's people).
static func px_of(id: String) -> float:
	return 1.5 * float(_all()[id]["detail"])

## How far a cycle of its run carries, in painting px.
static func stride_of(id: String) -> float:
	return float(clip(id, "walk")["stride"]) * 2.0

## The column of a sheet for a direction: its own, or the nearest one the clip was rendered for.
static func column(ways: Array, dir: int) -> int:
	var best := 0
	var gap := WAYS
	for i in ways.size():
		var d := absi(posmod(int(ways[i]) - dir + WAYS / 2, WAYS) - WAYS / 2)
		if d < gap:
			gap = d
			best = i
	return best

## The part of the sheet that shows a direction and frame.
static func region(id: String, wanted: String, dir: int, frame: int) -> Rect2:
	var c := clip(id, wanted)
	var cell: Vector2 = c["cell"]
	return Rect2(Vector2(column(c["ways"], dir), posmod(frame, int(c["frames"]))) * cell, cell)

## Where the picture goes so the feet stand on `at`, at `scale` units per sheet px.
static func rect(id: String, wanted: String, at: Vector2, scale := SCALE) -> Rect2:
	var c := clip(id, wanted)
	return Rect2(at - Vector2(c["foot"]) * scale, Vector2(c["cell"]) * scale)

## How wide its shadow is, in world units.
static func shadow_of(id: String) -> float:
	return float(_all()[id]["shadow"])

## Which lines it says when tapped (CampTalk), or "" when it says nothing.
static func talk_of(id: String) -> String:
	return String(_all()[id]["talk"]) if has(id) else ""

## How wide it is to a finger, against a person.
static func tap_width_of(id: String) -> float:
	return float(_all()[id]["tap_width"]) if has(id) else 1.0

## What a figure's sheets take in memory, in MB.
static func megabytes(id: String) -> float:
	var total := 0.0
	for name: String in clips_of(id):
		var c := clip(id, name)
		var cell: Vector2 = c["cell"]
		total += cell.x * cell.y * int(c["frames"]) * (c["ways"] as Array).size() * 4.0 / 1e6
	return total

## The paths of the sheets that are in visuals/ itself (the camp's own), for loading ahead of time (ArtPrewarm).
static func sheet_paths() -> Array[String]:
	var out: Array[String] = []
	for id: String in _all():
		if _all()[id]["lazy"]:
			continue
		for name: String in clips_of(id):
			var path := String(clip(id, name)["path"])
			if path.begins_with("res://visuals/"):
				out.append(path)
	return out
