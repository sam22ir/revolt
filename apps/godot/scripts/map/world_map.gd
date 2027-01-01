class_name WorldMap
extends Node2D
## The world map (docs/world-map.md): GroundLayer (the painted land with its mountains, rivers, roads, region borders, and the sea and
## desert round it), what grows and stands on it (LandPlan, ShoreView), then bases, NPCs, HQs and marches. Terrain, regions, geography
## and decoration are all computed from `terrainSeed` (MapGrid, Geography, LandPlan), never sent by the server.
## Map text is limited to short ASCII (NPC levels, HQ tags); names and menus live in the HUD controls.

## Behind everything, until the land is drawn.
const BACKGROUND := Color("1d120a")
## Props are hidden below this view zoom: farther out the ground alone reads fine (ground-layer.ts PROP_ZOOM).
const PROP_ZOOM := 0.4
## Props are worked out and drawn per chunk of CHUNK x CHUNK tiles, only for the chunks near the camera (windowed).
const CHUNK := 32
## World px round the view where chunks must be loaded (props stand up to about 250 px above their tile), and the wider margin a new
## window is cut with, so a small pan does not load again.
const NEED_MARGIN := 300.0
const LOAD_MARGIN := 900.0

var size: int = 0
var terrain_seed: int = 0
var snapshot: Dictionary = {}
## The ids of the villages the player has helped today (their need badge is not drawn). Set with `set_helped_villages`.
var helped_villages: Dictionary = {}
var liberated: Dictionary = {}
## Tile indices of liberated regions (for the gold wash).
var liberated_tiles := PackedInt32Array()
## Segment endpoints (pairs) of region borders, in world coordinates. `seam_liberated[i]` is true when the
## segment borders a liberated region.
var seam_points := PackedVector2Array()
var seam_liberated: Array[bool] = []

var _terrain := PackedInt32Array()
## The search grid columns walk on (RoutePath), built with the map.
var _route_grid: AStarGrid2D
var _regions := PackedInt32Array()
var _ground := GroundLayer.new()
var _seams := MapOverlay.new()
var _props := PropLayer.new()
var _shores := ShoreView.new()
var _objects := MapOverlay.new()
var _badges := MapOverlay.new()
var _lights := MapLights.new()
var _markers := MarchMarkers.new()
var _dread := FortressAura.new()
var _crowns := FortressAura.new()
var _selection := MapSelection.new()
var _life := MapLife.new()
var _sky := SkyLife.new()
var _war := WarMap.new()
## The sights of the country for this map (Sights.plan), and those shown now that places have come and gone.
var _sights: Array = []
var _sights_shown: Array = []
## Where the server says the sights inland are, or null.
var _sights_sent: Variant = null
## How far the player's own camp has come (MapArt.look_of), from their own base; others' looks come with the snapshot.
var own_look := 1
var _art: WorldArt
## What LandPlan reads: the map's fields, kept to work out the chunks' props from.
var _land := LandPlan.Ground.new()
var _picture: Image
## True while `build` is running (it yields); a live snapshot that arrives meanwhile waits in `_pending`.
var _building := false
## How many full builds ran (tests use it to prove a live snapshot did not rebuild the ground).
var build_count := 0
var _pending: Dictionary = {}
## Windowed: props only for the chunks round the view (set_view); otherwise the whole map's at once (tests, map shots).
var windowed := false
var _flags := PackedByteArray()
## Per chunk id (cy * chunks + cx): its draw items (PropLayer.items_for), worked out on first need.
var _chunk_items := {}
## The chunk ids loaded now (the window), those still to work out (nearest the view first), and the last view asked for (applied
## again after a rebuild). A chunk's props are worked out a slice of rows a frame, so moving the window never stalls a frame.
var _loaded := {}
var _queue: Array[int] = []
var _working := -1
var _working_row := 0
var _working_props: Array = []
const ROWS_PER_FRAME := 8
var _last_view := Rect2()
var _last_zoom := 0.0
## Windowed maps draw the roads and riverbeds round the player's base first, then the rest a few ms a frame (GroundField.FeatureFill).
const FILL_RADIUS := 24.0
const FILL_BUDGET_MS := 6.0
const FILL_UPLOAD_MS := 250
var _fill: GroundField.FeatureFill
var _fill_uploaded_at := 0
## How long each stage of the last build took, in ms, in order (a debug aid: `?debug=fps` prints it).
var build_times: Array = []

## Draws in the rest of the roads and riverbeds, a few ms a frame, showing the picture now and then and when it is whole.
func _process(_delta: float) -> void:
	# Off the main thread where there are threads; else one job a frame: a slice of a chunk's props while any are waiting, or a slice of the
	# roads and riverbeds.
	if threaded():
		_dress_in_background()
	elif _working >= 0 or not _queue.is_empty():
		_work_chunks()
		return
	if _fill == null:
		set_process(not _dress.is_empty())
		return
	var whole := _fill.step(FILL_BUDGET_MS)
	if whole or Time.get_ticks_msec() - _fill_uploaded_at >= FILL_UPLOAD_MS:
		_ground.update_features(_fill.image())
		_fill_uploaded_at = Time.get_ticks_msec()
	if whole:
		_fill = null

## Whether there are threads to work on beside the game's own (an app has them, the web page does not).
static func threaded() -> bool:
	return OS.has_feature("threads")

## The window's props being worked out on another thread ({} for none), and whether a newer window waits for its turn.
var _dress := {}
var _dress_again := false
## Counts the builds: props worked out for an older land are thrown away.
var _land_id := 0

## Hands the window's props to another thread, all of them in one go: the chunks not worked out yet, the merge into painter's order, and
## the numbers the graphics card wants. The main thread only swaps the finished batch in.
func _dress_in_background() -> void:
	if not _dress.is_empty():
		if not WorkerThreadPool.is_task_completed(_dress["id"]):
			return
		WorkerThreadPool.wait_for_task_completion(_dress["id"])
		var done := _dress
		_dress = {}
		if int(done["land"]) == _land_id:
			var result: Dictionary = done["result"]
			_chunk_items.merge(result["items"])
			if not _dress_again:
				_props.show_packed(result["packed"], _art, occupied_tiles())
	if not _dress_again:
		return
	_dress_again = false
	var todo := PackedInt32Array(_queue)
	_queue = []
	var have := {}
	for c: int in _loaded.keys():
		if _chunk_items.has(c):
			have[c] = _chunk_items[c]
		elif not todo.has(c):
			todo.append(c)
	_dress = _background(_dressed.bind(_land, _art, size, todo, have, occupied_tiles()))
	_dress["land"] = _land_id

## Runs on another thread: it reads the land and the pictures' places, and touches nothing that is shown.
static func _dressed(land: LandPlan.Ground, art: WorldArt, n: int, todo: PackedInt32Array, have: Dictionary, occupied: Dictionary) -> Dictionary:
	var across := ceili(float(n) / CHUNK)
	var items := {}
	for c in todo:
		var x0 := (c % across) * CHUNK
		var y0 := (c / across) * CHUNK
		items[c] = PropLayer.items_for(n, LandPlan.props_in(land, x0, y0, x0 + CHUNK, y0 + CHUNK), art)
	return {"items": items, "packed": PropLayer.packed(have.values() + items.values(), art.atlas, occupied)}

func _exit_tree() -> void:
	if not _dress.is_empty():
		WorkerThreadPool.wait_for_task_completion(_dress["id"])
		_dress = {}

## True while the roads and riverbeds, or chunks of props, are still being worked out (tests).
func is_filling_ground() -> bool:
	return _fill != null or _working >= 0 or not _queue.is_empty() or _dress_again or not _dress.is_empty()

func _ready() -> void:
	_seams.mode = MapOverlay.Mode.SEAMS
	_objects.mode = MapOverlay.Mode.OBJECTS
	_badges.mode = MapOverlay.Mode.BADGES
	add_child(_ground)
	add_child(_seams)
	add_child(_shores)
	add_child(_props)
	_dread.setup(self, true)
	add_child(_dread)
	add_child(_objects)
	_crowns.setup(self, false)
	add_child(_crowns)
	_life.setup(self)
	add_child(_life)
	_lights.setup(self)
	add_child(_lights)
	_selection.setup(self)
	add_child(_selection)
	add_child(_badges)
	_war.setup(self)
	_war.visible = false
	add_child(_war)
	_markers.setup(self)
	add_child(_markers)
	add_child(_sky)

## The overlay that draws bases, NPCs, HQs and marches.
func overlay() -> MapOverlay:
	return _objects

## The tiles a pending alliance building may take, lit on the map (see MapOverlay.set_spot_tiles). Empty clears them.
func set_spot_tiles(tiles: Array[Vector2i]) -> void:
	_objects.set_spot_tiles(tiles)

## The ghost of the alliance building being placed, and whether its spot is valid (see MapOverlay.set_ghost).
func set_ghost(tile: Vector2i, ok: bool, building := "") -> void:
	_objects.set_ghost(tile, ok, building)

## The viewer's alliance territory (see MapOverlay.set_zone) and the buildings of its village.
func set_alliance_zone(tiles: Array[Vector2i], buildings: Array, raid := {}) -> void:
	_objects.set_zone(tiles)
	lantern_raid = raid
	if buildings == _ally:
		return
	_ally = buildings
	if not snapshot.is_empty() and not _building:
		apply_snapshot(snapshot)

var _ally: Array = []
## The army on its way to one of the alliance's lanterns (LanternModel.raid), or {}.
var lantern_raid := {}
var _places: Array = []
var _places_of := {}
var _places_look := -1
var _places_sights: Array = []
var _standing_places: Array = []
var _standing_of := {}
var _standing_look := -1
## {a target's id and level: its danger} for the strength at home now.
var _dangers := {}
var _villages: Array = []
var _villages_of := {}

## The snapshot with the buildings of the player's own alliance in it, so they stand on the map like every other place (MapPlaces).
func _with_ally(snap: Dictionary) -> Dictionary:
	var out := ExpeditionModel.with_tents(snap).duplicate()
	out["ally"] = _ally.filter(func(b: Variant) -> bool: return b is Dictionary)
	return out

## Takes the villages helped today; the objects are drawn again only when the set changed.
func set_helped_villages(ids: Dictionary) -> void:
	if ids == helped_villages:
		return
	helped_villages = ids
	_badges.queue_redraw()

## The fortresses' light on the land and the fire over them, for the same moment.
func tick_fortresses(now_ms: float, view: Rect2, view_zoom: float) -> void:
	for a: FortressAura in [_dread, _crowns]:
		a.tick(now_ms, view, view_zoom)

func fortress_aura() -> FortressAura:
	return _crowns

func selection() -> MapSelection:
	return _selection

## The landmark flags per tile (Geography), shared: do not change them.
func flags() -> PackedByteArray:
	return _flags

func markers() -> MarchMarkers:
	return _markers

## The pictures of what grows and stands on this land, or null before the first build.
func world_art() -> WorldArt:
	return _art

## The people on the roads, the sentries and the flags of the freed regions.
func life() -> MapLife:
	return _life

## The birds, and the chart of the whole country (it shows only far out).
func sky() -> SkyLife:
	return _sky

func war_map() -> WarMap:
	return _war

## The sights to draw: those nothing stands on (Sights).
func sights() -> Array:
	return _sights_shown

## Every place on the map (MapPlaces.all), worked out once for each snapshot.
func places() -> Array:
	if not is_same(_places_of, snapshot) or _places_look != own_look or not is_same(_places_sights, _sights_shown):
		_places_of = snapshot
		_places_look = own_look
		_places_sights = _sights_shown
		_places = MapPlaces.sorted(_standing() + MapPlaces.of_sights(sights()))
	return _places

## The places of the snapshot but the sights.
func _standing() -> Array:
	if not is_same(_standing_of, snapshot) or _standing_look != own_look:
		_standing_of = snapshot
		_standing_look = own_look
		_standing_places = MapPlaces.all(snapshot, [], own_look)
	return _standing_places

## The snapshot's villages (VillageModel.villages), checked and sorted once for each snapshot.
func villages() -> Array:
	if not is_same(_villages_of, snapshot):
		_villages_of = snapshot
		_villages = VillageModel.villages(snapshot)
	return _villages

func sight_at(x: int, y: int) -> Dictionary:
	return Sights.at(_sights_shown, x, y, size)

## True when a camp's own tile is `tile`.
func base_at(tile: Vector2i) -> bool:
	return (snapshot.get("bases", []) as Array).any(func(b: Dictionary) -> bool: return int(b["x"]) == tile.x and int(b["y"]) == tile.y)

## How far a camp of the snapshot has come, 1 to 4.
func look_of(b: Dictionary) -> int:
	return own_look if b["mine"] else int(b.get("look", 1))

## How dangerous target `n` is for the player's fighters at home (DangerModel), or "" when nothing says so.
func danger_of(n: Dictionary) -> String:
	if _home == null:
		return ""
	var key := "%s %d" % [n["id"], int(n["level"])]
	if not _dangers.has(key):
		_dangers[key] = String(DangerModel.of(n, _home, _worth).get("tone", ""))
	return _dangers[key]

var _home: Variant = null
var _worth := {}

## The fighters at home and what their heroes are worth: the rings round the targets follow them.
func set_strength(home: Dictionary, worth: Dictionary) -> void:
	if home == _home and worth == _worth:
		return
	_home = home
	_worth = worth
	_dangers = {}
	_objects.queue_redraw()
	_badges.queue_redraw()

func set_own_look(look: int) -> void:
	if look != own_look:
		own_look = look
		_objects.queue_redraw()

## The land the player's own camp looks like.
func own_home() -> String:
	for b: Dictionary in snapshot.get("bases", []):
		if b["mine"]:
			return LandLook.of_camp(b)
	return LandLook.FIRST

## The alliance tag of the player's own camp, or null.
func own_alliance() -> Variant:
	for b: Dictionary in snapshot.get("bases", []):
		if b["mine"]:
			return b.get("alliance")
	return null

## The time of day over the map: `tint` falls on the land and all that stands on it; the lamps and the levels and names keep their own light.
func set_light(tint: Color) -> void:
	modulate = tint
	var own := Color(1.0 / maxf(tint.r, 0.1), 1.0 / maxf(tint.g, 0.1), 1.0 / maxf(tint.b, 0.1))
	_badges.modulate = Color(own, _badges.modulate.a)
	_war.modulate = own
	_markers.modulate = Color.WHITE.lerp(own, 0.45)
	_lights.modulate = own
	_crowns.modulate = Color(Color.WHITE.lerp(own, 0.8), _crowns.modulate.a)
	_dread.modulate = Color(Color.WHITE.lerp(own, 0.6), _dread.modulate.a)
	_selection.modulate = Color(own, _selection.modulate.a)

## The lamps lit after dark.
func lights() -> MapLights:
	return _lights

func prop_layer() -> PropLayer:
	return _props

func ground_layer() -> GroundLayer:
	return _ground

## The grid columns are routed on, made on first use (a fifth of a second at 192, so not while the map loads).
func route_grid() -> AStarGrid2D:
	if _route_grid == null and size > 0 and _terrain.size() == size * size and _flags.size() == size * size:
		_route_grid = RoutePath.grid_for(size, _terrain, _flags)
		_walked_round = {}
		_walked_for = []
	if _route_grid != null and not is_same(_walked_for, places()):
		_walked_for = places()
		RoutePath.go_round(_route_grid, _walked_round, _walked_for)
	return _route_grid

## The squares columns go round because something stands there, with what the land under them costs; and the places they were taken from.
var _walked_round := {}
var _walked_for: Array = []

## The squares of what the tile `at` names, or that one square when nothing stands there.
func ground_at(at: Vector2i) -> Rect2i:
	if not is_same(_ground_of, places()):
		_ground_of = places()
		_grounds = {}
		for p: Dictionary in _ground_of:
			if p["kind"] != "sight":
				_grounds[p["tile"]] = MapPlaces.ground(p)
	return _grounds.get(at, Rect2i(at, Vector2i.ONE))

var _grounds := {}
var _ground_of: Array = []

## The whole land as a small picture, one px a tile, for the minimap (null until the map is built).
func land_picture() -> Image:
	return _picture

## Region id per tile, row-major (shared, not copied: do not change it).
func region_grid() -> PackedInt32Array:
	return _regions

func region_at_tile(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= size or y >= size:
		return -1
	return _regions[y * size + x]

func terrain_at_tile(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= size or y >= size:
		return ""
	if (_flags[y * size + x] & Geography.GEO_LAGOON) != 0:
		return "lagoon"
	return MapGrid.TERRAIN_IDS[_terrain[y * size + x]]

## Shows or hides one layer ("ground", "props", "objects"). Debug aid: the page URL parameter `?hide=props` uses it (see main.gd).
func set_layer_visible(layer: String, visible_now: bool) -> void:
	match layer:
		"ground":
			_ground.visible = visible_now
		"seams":
			_seams.visible = visible_now
		"props":
			_props.visible = visible_now
		"objects":
			_objects.visible = visible_now
			_badges.visible = visible_now
			_markers.visible = visible_now
		_:
			_ground.set_part_visible(layer, visible_now)

## Props show from PROP_ZOOM up. Called when the camera zoom changes.
func set_view_zoom(view_zoom: float) -> void:
	_props.visible = view_zoom >= PROP_ZOOM
	# Places fade out as the chart comes in.
	var near := 1.0 - WarMap.share(view_zoom)
	_objects.modulate.a = near
	_badges.modulate.a = near
	for part: CanvasItem in [_dread, _crowns, _selection]:
		part.modulate.a = near
		part.visible = near > 0.01
	_objects.visible = near > 0.01
	_badges.visible = near > 0.01
	_shores.set_props_visible(_props.visible)
	_ground.set_view_zoom(view_zoom)

## Starts a pure computation on a worker thread. Returns {id, call, result}; read it with _background_result.
func _background(work: Callable) -> Dictionary:
	var slot := {"call": work, "result": null}
	slot["id"] = WorkerThreadPool.add_task(func() -> void: slot["result"] = work.call())
	return slot

## Waits (one frame at a time, so the loading screen keeps moving) for a _background computation and returns its value.
func _background_result(slot: Dictionary) -> Variant:
	while not WorkerThreadPool.is_task_completed(slot["id"]):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(slot["id"])
	return slot["result"]

## Builds the map from a `GET /v1/map` reply. Yields between the heavy stages so the page stays alive.
func build(snap: Dictionary) -> void:
	_building = true
	build_count += 1
	build_times = []
	var t := [Time.get_ticks_msec()]
	var lap := func(stage: String) -> void:
		build_times.append([stage, Time.get_ticks_msec() - t[0]])
		t[0] = Time.get_ticks_msec()
	snapshot = _with_ally(snap)
	size = int(snap["size"])
	terrain_seed = int(snap["terrainSeed"])
	liberated = Balance.liberated_regions(snap["liberations"], int(snap["now"]))
	var region_cell := int(Balance.data()["map"]["regionCell"])
	# One frame so the loading text is drawn before the blocking work below.
	await get_tree().process_frame
	t[0] = Time.get_ticks_msec()
	Coast.size = size
	if _art == null:
		_art = WorldArt.load_art()
	var grid := MapGrid.compute(terrain_seed, size, region_cell)
	_terrain = grid["terrain"]
	_regions = grid["regions"]
	LandLook.set_map(size, _regions)
	lap.call("grid")
	await get_tree().process_frame
	t[0] = Time.get_ticks_msec()
	# The server sends the landmarks with the first map; without them (an old server, a test) they are computed here.
	var sent: Variant = Geography.from_wire(size, snap.get("geography"))
	_sights_sent = (snap["geography"] as Dictionary).get("sights") if snap.get("geography") is Dictionary else null
	var geo: Dictionary = sent if sent != null else Geography.build(terrain_seed, size, region_cell, _terrain, _regions)
	var flags := Geography.with_oasis_front(geo["flags"], geo["oases"], size)
	lap.call("geography")
	_flags = flags
	_life.set_roads(geo["roads"])
	_route_grid = null
	# The three fields are independent pure functions of the seed: run them side by side off the main thread.
	var fertility_task := _background(GroundMath.fertility_grid.bind(terrain_seed, size))
	var rocks_task := _background(GroundMath.cluster_mask.bind(terrain_seed, size, "rocks"))
	var grove_task := _background(GroundMath.cluster_mask.bind(terrain_seed, size, "grove"))
	var fertility: PackedFloat32Array = await _background_result(fertility_task)
	var rocks: PackedByteArray = await _background_result(rocks_task)
	var grove: PackedByteArray = await _background_result(grove_task)
	lap.call("fields")
	await get_tree().process_frame
	t[0] = Time.get_ticks_msec()
	var lands := LandLook.grid(size, _regions)
	var lands_field: Dictionary = await _background_result(_background(LandField.build.bind(size, lands, geo["lagoon"])))
	var rain: PackedFloat32Array = lands_field["lanrei"]
	var palms: PackedFloat32Array = lands_field["cimarela"]
	for i in rain.size():
		rain[i] += palms[i]
	fertility = GroundField.with_weather(fertility, size, rain)
	_chunk_items = {}
	_loaded = {}
	_queue = []
	_working = -1
	_land_id += 1
	_dress_again = false
	var field: Image = await _background_result(_background(GroundField.land.bind(size, grid["height"], _terrain, fertility, rocks, grove, _levelled(flags, snap))))
	_land = LandPlan.Ground.new()
	_land.size = size
	_land.lands = lands
	_land.islets = LandField.islets(size, geo["lagoon"])
	_land.terrain = _terrain
	_land.flags = flags
	_land.fertility = fertility
	_land.rocks = rocks
	_land.grove = grove
	_land.relief = LandRelief.Sampler.new(field, size)
	lap.call("land field")
	_picture = await _background_result(_background(MapPicture.of.bind(_land)))
	lap.call("picture")
	var features: Image
	_fill = null
	if windowed:
		# The base's surroundings now, the rest in the background (_process).
		var own := own_base_tile()
		var focus := Vector2(own) + Vector2(0.5, 0.5) if own.x >= 0 else Vector2(size, size) * 0.5
		_fill = GroundField.FeatureFill.new(size, FeatureShape.wadi_paths(geo["wadis"]), FeatureShape.road_paths(geo["roads"]), geo["oases"], focus)
		_fill.stamp_near(FILL_RADIUS)
		features = _fill.image()
		_fill_uploaded_at = Time.get_ticks_msec()
		set_process(true)
	else:
		features = GroundField.features(size, FeatureShape.wadi_paths(geo["wadis"]), FeatureShape.road_paths(geo["roads"]), geo["oases"])
	lap.call("feature field")
	_ground.build(size, field, features, lands_field["image"])
	var phases := Coast.phases(terrain_seed)
	var region_sites := Country.sites(terrain_seed, size, region_cell)
	_ground.set_country(terrain_seed, region_sites, region_cell)
	_war.set_centres(Country.centres(_regions, size, region_sites.size()))
	_sights = Sights.plan(size, region_cell, _regions, _terrain, flags, phases, _held_tiles(), _sights_sent) if not CampArt.modern else []
	_sights_shown = Sights.shown(_sights, _held_tiles(), size)
	_build_seams()
	lap.call("ground + seams")
	if not windowed:
		_props.build(size, LandPlan.props_in(_land, 0, 0, size, size), _art, occupied_tiles())
		lap.call("props")
	_shores.setup(size, _art, phases, _sights)
	lap.call("shores")
	_seams.setup(self)
	_objects.setup(self)
	_badges.setup(self)
	lap.call("overlays")
	_building = false
	if windowed and _last_zoom > 0.0:
		set_view(_last_view, _last_zoom)
	if _pending.is_empty() and snapshot["ally"].size() != _ally.size():
		_pending = snap
	if not _pending.is_empty():
		var next := _pending
		_pending = {}
		await apply_snapshot(next)

## The landmarks with the ground round every village and resource site marked clear, so the land lies level there: no hill's bank runs through
## a village and no mountain rises in front of it. Those places never move, unlike camps and posts.
static func _levelled(flags: PackedByteArray, snap: Dictionary) -> PackedByteArray:
	var out := flags.duplicate()
	var n := int(snap["size"])
	# The lagoon lies level, and so does its beach.
	for i in flags.size():
		if (flags[i] & Geography.GEO_LAGOON) != 0:
			for step: int in [0, 1, -1, n, -n]:
				if i + step >= 0 and i + step < out.size():
					out[i + step] |= Geography.GEO_ROAD
	for places: Array in [VillageModel.villages(snap), SitesModel.sites(snap)]:
		for t: Dictionary in places:
			for y in range(maxi(int(t["y"]) - 1, 0), mini(int(t["y"]) + 2, n)):
				for x in range(maxi(int(t["x"]) - 1, 0), mini(int(t["x"]) + 2, n)):
					out[y * n + x] |= Geography.GEO_ROAD
	return out

## Windowed maps: the camera shows `view` (world px) at `view_zoom`. Loads the chunks round it when it has moved past those loaded, and
## draws their props (filled in the background). Nothing loads while props are hidden (zoomed far out).
func set_view(view: Rect2, view_zoom: float) -> void:
	_last_view = view
	_last_zoom = view_zoom
	_shores.set_view(view)
	if windowed:
		_objects.set_window(view)
		_badges.set_window(view)
	if not windowed or _art == null or size == 0 or view_zoom < PROP_ZOOM or _building:
		return
	var need := chunks_in(view.grow(NEED_MARGIN))
	var missing := false
	for c: int in need:
		if not _loaded.has(c):
			missing = true
			break
	if not missing and not _loaded.is_empty():
		return
	_loaded = {}
	var centre := view.get_center()
	var order := chunks_in(view.grow(LOAD_MARGIN))
	order.sort_custom(func(a: int, b: int) -> bool: return _chunk_centre(a).distance_squared_to(centre) < _chunk_centre(b).distance_squared_to(centre))
	_queue = []
	for c: int in order:
		_loaded[c] = true
		if not _chunk_items.has(c) and c != _working:
			_queue.append(c)
	if threaded():
		_dress_again = true
	elif _queue.is_empty() and _working < 0:
		_show_window()
	set_process(true)

## Draws the props of the loaded chunks that are worked out (all of them once the queue is empty).
func _show_window() -> void:
	var lists: Array = []
	for c: int in _loaded.keys():
		if _chunk_items.has(c):
			lists.append(_chunk_items[c])
	_props.show_items(lists, _art, occupied_tiles())

## Works out ROWS_PER_FRAME rows of the chunk at the head of the queue; true when the queue is empty.
func _work_chunks() -> bool:
	if _working < 0:
		if _queue.is_empty():
			return true
		_working = _queue.pop_front()
		_working_row = 0
		_working_props = []
	# A frame of its own for sorting the chunk's props once all its rows are worked out.
	if _working_row < CHUNK:
		var n := ceili(float(size) / CHUNK)
		var x0 := (_working % n) * CHUNK
		var y0 := (_working / n) * CHUNK + _working_row
		var rows := mini(ROWS_PER_FRAME, CHUNK - _working_row)
		_working_props.append_array(LandPlan.props_in(_land, x0, y0, x0 + CHUNK, y0 + rows))
		_working_row += rows
	else:
		_chunk_items[_working] = PropLayer.items_for(size, _working_props, _art)
		_working = -1
		# The chunks in view first: show them as soon as they are all ready, then the rest of the window.
		if _queue.is_empty():
			_show_window()
	return _queue.is_empty() and _working < 0

func _chunk_centre(c: int) -> Vector2:
	var n := ceili(float(size) / CHUNK)
	return Iso.tile_to_world((c % n) * CHUNK + CHUNK * 0.5, (c / n) * CHUNK + CHUNK * 0.5)

## Chunk ids whose tiles meet `rect` (world px). A chunk is a diamond on screen: its bounding box is tested.
func chunks_in(rect: Rect2) -> Array[int]:
	var n := ceili(float(size) / CHUNK)
	var out: Array[int] = []
	for cy in n:
		for cx in n:
			var x0 := cx * CHUNK
			var y0 := cy * CHUNK
			var x1 := mini(x0 + CHUNK, size)
			var y1 := mini(y0 + CHUNK, size)
			var top := Iso.tile_to_world(x0, y0)
			var right := Iso.tile_to_world(x1, y0)
			var bottom := Iso.tile_to_world(x1, y1)
			var left := Iso.tile_to_world(x0, y1)
			var box := Rect2(Vector2(left.x, top.y), Vector2(right.x - left.x, bottom.y - top.y))
			if box.intersects(rect):
				out.append(cy * n + cx)
	return out

## How many chunks are loaded (tests and debug).
func loaded_chunks() -> int:
	return _loaded.size()

## Takes a live snapshot (map socket). The ground depends only on the terrain seed, so it is never rebuilt for the same
## seed and size: bases, NPCs, HQs and marches are swapped and redrawn, the seams are rebuilt when the liberated regions
## changed, and the props when the occupied tiles did. During a build only the latest snapshot is kept, and applied after.
func apply_snapshot(snap: Dictionary) -> void:
	if _building:
		_pending = snap
		return
	if int(snap["size"]) != size or int(snap["terrainSeed"]) != terrain_seed:
		await build(snap)
		return
	var occupied_before := occupied_tiles()
	snapshot = _with_ally(snap)
	var now_liberated := Balance.liberated_regions(snap["liberations"], int(snap["now"]))
	if now_liberated != liberated:
		liberated = now_liberated
		_build_seams()
		_seams.setup(self)
	if occupied_tiles() != occupied_before:
		_sights_shown = Sights.shown(_sights, _held_tiles(), size)
		refresh_props()
	_objects.setup(self)
	_badges.setup(self)

## The tile indices kept free of props: the ring of tiles around every base (which stands on two by two), NPC, HQ, village and resource
## site, since their pictures are wider than their tile. It comes from the snapshot, so props are hidden again when it changes.
func occupied_tiles() -> Dictionary:
	if is_same(_occupied_of, snapshot) and is_same(_occupied_sights, _sights_shown):
		return _occupied
	_occupied_of = snapshot
	_occupied_sights = _sights_shown
	_occupied = _occupied_now()
	return _occupied

## What occupied_tiles worked out last, and for what. Read by another thread too: replaced, never changed.
var _occupied := {}
var _occupied_of := {}
var _occupied_sights: Array = []

func _occupied_now() -> Dictionary:
	var out := _held_tiles()
	for s: Dictionary in _sights_shown:
		for i in Sights.tiles(s, size):
			out[i] = true
	return out

## The tiles a base, target, hall, village or site stands on, with the ring round it.
func _held_tiles() -> Dictionary:
	var out := {}
	for p: Dictionary in _standing():
		var ground := MapPlaces.ground(p).grow(1)
		for y in range(maxi(ground.position.y, 0), mini(ground.end.y, size)):
			for x in range(maxi(ground.position.x, 0), mini(ground.end.x, size)):
				out[y * size + x] = true
	return out

## Hides the props on the snapshot's occupied tiles (and shows those freed) after it changed.
func refresh_props() -> void:
	if _art != null:
		_props.set_occupied(occupied_tiles())

## A seam is the shared edge between two tiles of different regions: right neighbour (x+1, y) and
## lower neighbour (x, y+1) are checked once per tile.
func _build_seams() -> void:
	_ground.set_regions(size, _regions, liberated)
	_life.set_free(_regions, size, liberated)
	seam_points = PackedVector2Array()
	seam_liberated = []
	liberated_tiles = PackedInt32Array()
	for y in size:
		for x in size:
			var own := _regions[y * size + x]
			if liberated.has(own):
				liberated_tiles.append(y * size + x)
			if x + 1 < size and _regions[y * size + x + 1] != own:
				seam_points.append(Iso.tile_to_world(x + 1, y))
				seam_points.append(Iso.tile_to_world(x + 1, y + 1))
				seam_liberated.append(liberated.has(own) or liberated.has(_regions[y * size + x + 1]))
			if y + 1 < size and _regions[(y + 1) * size + x] != own:
				seam_points.append(Iso.tile_to_world(x, y + 1))
				seam_points.append(Iso.tile_to_world(x + 1, y + 1))
				seam_liberated.append(liberated.has(own) or liberated.has(_regions[(y + 1) * size + x]))

## The tile of the player's own base (top corner tile), or Vector2i(-1, -1) if the map has none for them.
func own_base_tile() -> Vector2i:
	for b: Dictionary in snapshot.get("bases", []):
		if b["mine"]:
			return Vector2i(int(b["x"]), int(b["y"]))
	return Vector2i(-1, -1)
