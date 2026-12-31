class_name PropLayer
extends Node2D
## Everything that grows and stands on the land (LandPlan's props) as one batch, in painter's order: each picture's foot lands on its place,
## raised by its terrace's height; drawing order follows the place on the grid, ties by plan order. Tiles in `occupied` (the ring around
## bases, NPCs and HQs) show no props: every prop is built once and those are hidden, so a new base or target only changes a few sprites (a
## full rebuild takes a quarter of a second on a 192-tile map).

var _batch: SpriteBatch
## The sprites of the last build in drawing order (kept for tests; a headless renderer stores no MultiMesh data).
var sorted_sprites: Array = []
## Sprite indices per tile index (the prop's own tile), and the tiles hidden now.
var _by_tile := {}
var _hidden := {}

## Milliseconds a frame spent merging and placing a window's sprites while its batch fills in the background.
const FILL_BUDGET_MS := 5

## The batch being filled for the next window (shown when full), its sprites, how far it is, and the tiles of each sprite.
var _next: SpriteBatch
var _next_sprites: Array = []
var _next_tiles := PackedInt32Array()
var _next_at := 0
var _next_total := 0
## The window's sorted chunk lists and how far the merge has read each one.
var _next_lists: Array = []
var _next_heads := PackedInt32Array()
var _occupied := {}

## Draw items for `props` (LandPlan props, or a chunk of them): {key, order, tile, sprite}, sorted in painter's order. `order` breaks
## ties by tile and by the prop's place in its tile, so items from different chunks merge into the same order a whole-map build has.
static func items_for(_size: int, props: Array, art: WorldArt) -> Array:
	var items: Array = []
	var seen := {}
	for p: Dictionary in props:
		var i: int = p["i"]
		var nth: int = seen.get(i, 0)
		seen[i] = nth + 1
		var at: Vector2 = p["at"]
		items.append({
			"key": at.x + at.y,
			"order": i * 16 + nth,
			"tile": i,
			"sprite": {
				"frame": art.frame_of(p["group"], p["pick"], p.get("land", LandLook.FIRST)),
				"pos": Iso.tile_to_world(at.x, at.y) - Vector2(0.0, p["lift"]),
				"scale": art.scale * float(p["scale"]),
				"flip": p["flip"],
				"alpha": 1.0,
			},
		})
	items.sort_custom(_before)
	return items

static func _before(a: Dictionary, b: Dictionary) -> bool:
	if a["key"] != b["key"]:
		return a["key"] < b["key"]
	return a["order"] < b["order"]

## Sorted item lists merged into one sorted list (each list already in painter's order): linear in the items, no sort.
static func merge(lists: Array) -> Array:
	var out: Array = []
	var at := PackedInt32Array()
	at.resize(lists.size())
	var item: Variant = _merge_next(lists, at)
	while item != null:
		out.append(item)
		item = _merge_next(lists, at)
	return out

## The next item of the merge of `lists` (each sorted), advancing `at` (how far each list is read); null when all are read.
static func _merge_next(lists: Array, at: PackedInt32Array) -> Variant:
	var best := -1
	for k in lists.size():
		if at[k] < (lists[k] as Array).size() and (best < 0 or _before(lists[k][at[k]], lists[best][at[best]])):
			best = k
	if best < 0:
		return null
	at[best] += 1
	return lists[best][at[best] - 1]

## `props`: LandPlan's; `occupied`: {tile index: true}. Everything at once (tests, map shots, the frontier).
func build(size: int, props: Array, art: WorldArt, occupied: Dictionary) -> void:
	_cancel_next()
	var items := items_for(size, props, art)
	var sprites: Array = []
	var tiles := PackedInt32Array()
	for it: Dictionary in items:
		sprites.append(it["sprite"])
		tiles.append(it["tile"])
	var batch := SpriteBatch.new(art.atlas)
	batch.begin(sprites.size())
	batch.fill(sprites, 0, sprites.size())
	_swap(batch, sprites, tiles, occupied)

## Shows these sorted item lists (the loaded chunks): they are merged into painter's order and placed in a new batch FILL_BUDGET_MS a
## frame in the background, and it replaces the shown one when full, so moving the window never stalls a frame. A newer call starts
## the fill again.
func show_items(lists: Array, art: WorldArt, occupied: Dictionary) -> void:
	_cancel_next()
	_occupied = occupied
	_next_lists = lists
	_next_heads = PackedInt32Array()
	_next_heads.resize(lists.size())
	_next_total = 0
	for l: Array in lists:
		_next_total += l.size()
	_next_sprites = []
	_next_tiles = PackedInt32Array()
	_next = SpriteBatch.new(art.atlas)
	_next.begin(_next_total)
	_next_at = 0
	set_process(true)

## Everything a window's batch needs, worked out from sorted chunk lists without touching anything shown, so another thread can do it:
## {sprites, by_tile, hidden, buffer}. The buffer is a MultiMesh's own: 16 numbers a sprite (its place, colour and part of the atlas).
static func packed(lists: Array, atlas: Dictionary, occupied: Dictionary) -> Dictionary:
	# Two lists into one, until one is left.
	while lists.size() > 1:
		var next: Array = []
		for i in range(0, lists.size(), 2):
			next.append(merge([lists[i], lists[i + 1]]) if i + 1 < lists.size() else lists[i])
		lists = next
	var items: Array = lists[0] if not lists.is_empty() else []
	var sprites: Array = []
	var by_tile := {}
	var hidden := {}
	var buffer := PackedFloat32Array()
	buffer.resize(items.size() * 16)
	var frames: Array = atlas["frames"]
	for k in items.size():
		var s: Dictionary = items[k]["sprite"]
		var tile: int = items[k]["tile"]
		sprites.append(s)
		var at: PackedInt32Array = by_tile.get(tile, PackedInt32Array())
		at.append(k)
		by_tile[tile] = at
		if occupied.has(tile):
			hidden[tile] = true
		var p := SpriteBatch.placement(frames[clampi(int(s["frame"]), 0, frames.size() - 1)], s, atlas["size"])
		var t: Transform2D = p["transform"]
		var c: Color = p["custom"]
		var o := k * 16
		buffer[o] = t.x.x
		buffer[o + 1] = t.y.x
		buffer[o + 3] = t.origin.x
		buffer[o + 4] = t.x.y
		buffer[o + 5] = t.y.y
		buffer[o + 7] = t.origin.y
		buffer[o + 8] = 1.0
		buffer[o + 9] = 1.0
		buffer[o + 10] = 1.0
		buffer[o + 11] = 0.0 if hidden.has(tile) else float(s["alpha"])
		buffer[o + 12] = c.r
		buffer[o + 13] = c.g
		buffer[o + 14] = c.b
		buffer[o + 15] = c.a
	return {"sprites": sprites, "by_tile": by_tile, "hidden": hidden, "buffer": buffer, "occupied": occupied}

## Shows what `packed` worked out.
func show_packed(p: Dictionary, art: WorldArt, occupied: Dictionary) -> void:
	_cancel_next()
	var batch := SpriteBatch.new(art.atlas)
	batch.begin((p["sprites"] as Array).size())
	if not (p["sprites"] as Array).is_empty():
		batch.multimesh.buffer = p["buffer"]
	if _batch != null:
		_batch.queue_free()
	_batch = batch
	add_child(_batch)
	sorted_sprites = p["sprites"]
	_by_tile = p["by_tile"]
	_hidden = p["hidden"]
	if is_same(occupied, p["occupied"]):
		_occupied = occupied
	else:
		set_occupied(occupied)

## True while a window's batch is still filling.
func is_filling() -> bool:
	return _next != null

func _process(_delta: float) -> void:
	if _next == null:
		set_process(false)
		return
	var until := Time.get_ticks_msec() + FILL_BUDGET_MS
	while _next_at < _next_total:
		# A slice at a time between clock reads.
		var to := mini(_next_at + 32, _next_total)
		for k in range(_next_at, to):
			var it: Dictionary = _merge_next(_next_lists, _next_heads)
			_next_sprites.append(it["sprite"])
			_next_tiles.append(it["tile"])
		_next.fill(_next_sprites, _next_at, to)
		_next_at = to
		if Time.get_ticks_msec() >= until:
			break
	if _next_at >= _next_total:
		_next_lists = []
		var batch := _next
		_next = null
		_swap(batch, _next_sprites, _next_tiles, _occupied)
		set_process(false)

func _cancel_next() -> void:
	if _next != null:
		_next.free()
		_next = null

func _swap(batch: SpriteBatch, sprites: Array, tiles: PackedInt32Array, occupied: Dictionary) -> void:
	if _batch != null:
		_batch.queue_free()
	_batch = batch
	add_child(_batch)
	sorted_sprites = sprites
	_by_tile = {}
	for k in tiles.size():
		# A packed array read from a dictionary is a copy: append to it, then put it back.
		var at: PackedInt32Array = _by_tile.get(tiles[k], PackedInt32Array())
		at.append(k)
		_by_tile[tiles[k]] = at
	_hidden = {}
	set_occupied(occupied)

## Hides the props on `occupied` tiles and shows the rest again, touching only the tiles that changed.
func set_occupied(occupied: Dictionary) -> void:
	_occupied = occupied
	if _batch == null or _batch.multimesh == null:
		return
	for tile: int in _hidden.keys():
		if not occupied.has(tile):
			_show_tile(tile, true)
			_hidden.erase(tile)
	for tile: int in occupied.keys():
		if not _hidden.has(tile) and _by_tile.has(tile):
			_show_tile(tile, false)
			_hidden[tile] = true

func _show_tile(tile: int, shown: bool) -> void:
	for k: int in _by_tile.get(tile, PackedInt32Array()):
		_batch.set_alpha(k, float(sorted_sprites[k]["alpha"]) if shown else 0.0)

## Props shown (hidden ones are not counted).
func sprite_count() -> int:
	if _batch == null or _batch.multimesh == null:
		return 0
	var hidden := 0
	for tile: int in _hidden.keys():
		hidden += (_by_tile.get(tile, PackedInt32Array()) as PackedInt32Array).size()
	return _batch.multimesh.instance_count - hidden
