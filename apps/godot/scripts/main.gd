extends Node
## The shell: guest session, the two screens (the base, and the world map with its camera), a small HUD and a bottom nav bar.
## The map (a Node2D tree) is never mirrored in Arabic; only the HUD controls follow the locale direction.

const FONT_SIZE := 34
## Room kept free at the bottom for the round buttons and the Base/Map switch, in viewport px; the base screen and the sheets keep clear of it.
const NAV_HEIGHT := HudBottom.HEIGHT
## How far past the map's bounds the camera may look, in world px.
const MAP_MARGIN := 480.0
## The screens that are pages opened from the bottom row (or Settings from the player chip); Base and Map are the two homes.
## Gap between the top box and the report toast, in viewport px.
const TOAST_GAP := 8
## How far the medallion and the signs may stand over the camp's top, in viewport px.
const HANGING := 36.0
## The building card's gap to the screen's sides, in viewport px.
const CARD_SIDE := 24

## The player's language. First of all the members, because finding it also sets the game to read from the left while the rest of them, and the
## HUD, are made; _ready turns it to this language once everything stands in the tree. What is placed by hand in Arabic before it is in the
## tree lands a screen's width away: the top bar was empty on every start in Arabic (1 Jan 2027).
var _language := _made_from_the_left()

static func _made_from_the_left() -> String:
	TranslationServer.set_locale("en")
	return LanguageSetting.load_locale()

## Everything that is heard (GameSound): made first, so every button that joins after it knocks.
var _sound := GameSound.new()
var _talk := TalkCard.new()
var _battle := BattleScene.new()
## How many chapters Kaddour has told on this device ("" for none yet), and what he has to say now.
var _chapters_told := 0
var _api := Api.new()
var _clock := Clock.new()
var _session := Session.new(_api, _clock)
var _map_socket := LiveSocket.new()
var _alliance_socket := LiveSocket.new()
var _world := Node2D.new()
var _map := WorldMap.new()
var _camera := MapCamera.new()
var _hud_root := Control.new()
var _status := StatusCard.new()
var _coords := Label.new()
var _top := HudTop.new()
var _bottom := HudBottom.new()
var _settings := SettingsPage.new()
var _billing := Billing.new()
var _google := GoogleSignIn.new()
var _google_ready := false
var _onboarding: OnboardingScreen
var _launch_layer: CanvasLayer
## The opening movie (CinematicScene), over the launch screen, while a new player's camp loads under it. Null when not playing.
var _movie_layer: CanvasLayer
var _movie: CinematicScene
## What the onboarding screen waits for: ("guest", ""), ("token", id_token) or ("failed", code or "cancelled").
signal _onboard_event(kind: String, value: String)
signal _movie_done
var _offline_badge := OfflineBadge.new()
## The liberation countdown over the tab bar (day 11 to 14) and its story card.
var _era_banner := EraBanner.new()
var _era_notice := EraNotice.new()
var _era_jump := EraJumpScene.new()
var _era_sky := EraSky.new()
var _era_transform := EraTransform.new()
var _era_seen := ""
var _era_welcomed := ""
## The era the texts were last drawn in: when the server makes the jump, every label is redrawn with the modern names.
var _drawn_era := ""
var _loading_layer := CanvasLayer.new()
var _loaded := false
var _base := BaseScreen.new()
## The guided opening (first ~5 minutes) over the base; hidden once the player finishes or skips it.
var _guide := GuideOverlay.new()
var _reports_screen := ReportsScreen.new()
var _alliance_screen := AllianceScreen.new()
var _heroes_screen := HeroesScreen.new()
var _missions_screen := MissionsScreen.new()
## The base's corner button that opens Missions; its dot says a reward waits.
var _story_screen := StoryScreen.new()
## The base's Story button, above Missions; its dot says a chapter reward waits.
var _story_button := RoundButton.new("book", 44.0)
## Events and the season's pass, above Store; its dot says a reward waits.
var _live := LiveService.new(_session)
var _live_screen := LiveScreen.new()
var _live_button := RoundButton.new("banner", 44.0)
## The army sweep: its warning over the tab bar and the page with the three orders.
var _sweep_sheet := SweepSheet.new()
## The camp story that waits: the line under the top bar.
var _news := NewsDesk.new()
## The newspaper's front page, after a big win; the report it is to be about once the fight has been watched.
var _paper := PaperScene.new()
var _paper_due := {}
## What the player's heroes are worth in a fight, by plan (DangerModel), and the state it was worked out from.
var _worth := {}
var _worth_key := ""
## The last day (chapter ten), played once per device and again from the album.
var _finale := FinaleScene.new()
var _finale_seen := ""
var _store_screen := StoreScreen.new()
var _bag_screen := BagScreen.new()
## The gifts: the day's, the villages' crate, the parcels; its button on the camp has a dot while one waits.
var _gifts_screen := GiftsScreen.new()
var _gifts_button := RoundButton.new("gift", 44.0)
var _speed_sheet := SpeedSheet.new()
## The computer-run camps: the one that calls for help, and the sheet of their alliances.
var _neighbours_sheet := NeighboursSheet.new()
var _store_button := RoundButton.new("funds", 44.0)
var _ranks_screen := RanksScreen.new()
var _ranks_button := RoundButton.new("trophy", 44.0)
## A reward being collected (missions and quests; any reward can use it), and the sheet a tapped resource counter opens.
var _reward_popup := RewardPopup.new()
## Choosing the player's name: opened once at start while they still have the random handle, and from Settings.
var _name_dialog := NameDialog.new()
var _resource_sheet := ResourceSheet.new()
## When missions were last fetched because the base changed (ticks ms), so a burst of state replies fetches once.
var _missions_fetched_ms := -100000
const MISSIONS_REFETCH_MS := 20000
var _tile_panel := TilePanel.new()
## Frames until the newly opened tile sheet has its height (see _uncover_tile); 0 for nothing to do.
var _uncover := 0
## The panel shown while the leader places an alliance building's ghost on the map, and the building being placed ("" for none).
var _spot_bar := SpotPickBar.new()
var _spot_building := ""
## The screen to return to after a placement, the tiles the building may take (lit on the map), the territory and blocked tiles it is
## checked against, and the ghost's tile (AllianceGhostModel.NO_TILE for none).
var _spot_home := ""
var _spot_valid: Array[Vector2i] = []
var _spot_territory := {}
var _spot_blocked := {}
var _ghost_tile := AllianceGhostModel.NO_TILE
## A press that began on the ghost: the held pointer moves the ghost and does not pan the map.
var _ghost_drag := false
## The leader's question before an HQ move that would lose alliance buildings, and the tile it is about (-1, -1 for none).
var _hq_warning := KitDialog.new()
## "Do you want to leave the game?", over everything, when the phone's back button has nothing left to close.
var _quit_dialog := KitDialog.new()
var _hq_move_tile := Vector2i(-1, -1)
var _march_sheet := MarchSheet.new()
var _march_tokens := MarchTokens.new()
var _map_tools := MapTools.new()
var _find_sheet := FindSheet.new()
## The chart of the whole world, and the other land shown on the map now ("" for the camp's own) with the own land's last snapshot kept aside.
var _move_sheet := MoveSheet.new()
## The phone's notifications while the game is closed.
var _notices := Notices.new()
## When the minimap last took the snapshot (it rebakes only when the liberated regions change).
var _helped_ms := -1000
var _minimap_ms := -100000
var _top_box: Control
var _screen := "base"
## The last of Base and Map: where a page's back button and a second tap on its bottom button return.
var _home := "base"
## A report arrived while the Reports page was not open: the one-dot mark on its button.
var _reports_unseen := false
var _failed := false

## The era this device last drew picks the kit and the names before the screens are built: they are built in this script's member
## initializers, before _ready. EraModel.redraw_needed reloads the scene when the server's era changes the look.
static func _static_init() -> void:
	var drawn := EraSeen.load_seen("drawn")
	Loc.era_id = drawn
	HudTheme.use_era(drawn)
	CampArt.use_era(drawn)
	var home := EraSeen.load_seen("camp_home")
	if home != "":
		CampArt.use_land(home)

func _ready() -> void:
	# The isometric test scene (dev only): `?scene=iso_test` on the web, `--iso-test`, or the revolt/dev/iso_test_on_start setting
	# (for a phone build, which cannot pass arguments). Normal play is untouched while the setting is off.
	if UrlParam.value("scene") == "iso_test" or OS.get_cmdline_args().has("--iso-test") \
			or bool(ProjectSettings.get_setting("revolt/dev/iso_test_on_start", false)):
		get_tree().change_scene_to_file.call_deferred("res://scenes/dev/camp_live.tscn")
		return
	add_child(_sound)
	_chapters_told = int(EraSeen.load_seen("told"))
	_drawn_era = EraSeen.load_seen("drawn")
	_finale_seen = EraSeen.load_seen("finale")
	RenderingServer.set_default_clear_color(WorldMap.BACKGROUND)
	# Under everything until the map is built, so loading is not an empty screen.
	_loading_layer.layer = -10
	_loading_layer.add_child(PageBackdrop.new())
	add_child(_loading_layer)
	_api.base_url = Api.resolve_base_url()
	add_child(_api)
	ArtPrewarm.start()
	# Crash reports only when the player turned them on in Settings (off by default).
	CrashReporting.apply(Privacy.crash_reports_on())
	_build_quit_dialog()
	_setup_sockets()
	_setup_fps_debug()
	add_child(_world)
	_world.add_child(_map)
	_world.add_child(_camera)
	_camera.moved.connect(_update_coords)
	_camera.tapped.connect(_on_map_tapped)
	_camera.press_started.connect(_on_map_pressed)
	_camera.dragged.connect(_on_map_dragged)
	_camera.released.connect(func(_p: Vector2) -> void: _end_ghost_drag())
	_camera.moved.connect(_on_camera_moved)
	_base.setup(_session)
	# Members or help requests changed on the alliance socket: the view is fetched again (see Session.refresh_alliance).
	_session.alliance_changed.connect(func() -> void: _session.refresh_alliance())
	# The alliance feed follows the membership, not the map build: it starts when the player is in an alliance (joined, founded or
	# found at start-up), restarts for another one, and stops for none (left, kicked, disbanded).
	_session.alliance_id_changed.connect(_on_alliance_id_changed)
	_session.help_changed.connect(func() -> void: _session.refresh())
	_session.chat_changed.connect(_update_dots)
	_session.alliance_refreshed.connect(_update_dots)
	_session.alliance_refreshed.connect(_update_alliance_zone)
	_session.help_changed.connect(_update_dots)
	_top.sign_pressed.connect(_on_sign)
	_top.chip.tooltip_text = Loc.t("nav.settings")
	add_child(_base)
	add_child(_era_sky)
	_build_hud()
	_apply_language(_language)
	_show_screen("base")
	_start()

func _prompt_name_if_needed() -> void:
	# The opening's card is on the base: the name prompt comes after it (_after_opening).
	if not GuideModel.is_active(_session.guide) and PlayerNameModel.should_prompt(_session.account):
		_name_dialog.open("")

## The opening is over, played or skipped: the rest of the game comes back, the player says who they are, and Kaddour points at what is next.
func _after_opening() -> void:
	_set_opening(false)
	if PlayerNameModel.should_prompt(_session.account):
		_name_dialog.open("")
		await _name_dialog.finished
	_talk.finished.connect(func() -> void: _show_screen("missions"), CONNECT_ONE_SHOT)
	_talk.open([{"who": GuideOverlay.WHO, "text": Loc.t("guide.after.line"), "button": Loc.t("guide.after.button")}])

## While the guided opening runs the camp has the screen to itself: no tab bar, no round buttons, no name but the one it is about.
func _set_opening(on: bool) -> void:
	_base.opening = on
	_top.bare = on
	_show_home_buttons()
	_refit()

func _show_home_buttons() -> void:
	# They step aside for the board of a tapped building, and with them their part of the screen.
	var shown := _screen == "base" and not _base.opening and not _base.dock.visible
	for b: RoundButton in [_story_button, _store_button, _ranks_button, _live_button]:
		b.visible = shown
	_gifts_button.visible = shown and not _session.gifts.is_empty()
	# No shop window while nothing is sold, unless there are looks to put on.
	_store_button.visible = shown and StoreModel.has_use(_session.store, _billing.available())
	_bottom.visible = not (_screen == "base" and _base.opening)

func _start() -> void:
	var started_ms := Time.get_ticks_msec()
	_refresh_status()
	var screen := _open_launch()
	_sound_the_launch()
	var known := _api.has_saved_token()
	if known:
		screen.open_loading()
	elif not await _onboard():
		return
	screen.set_stage("server")
	var session := {}
	while true:
		session = await _retry_start(_api.resume_session if known else _api.ensure_session.bind(_new_land))
		if session["ok"]:
			break
		_end_movie()
		if known and int(session["status"]) == 401:
			# The server no longer knows this phone's session. A new camp is never made without asking: the one they had may come back with Google.
			known = false
			_api.forget_token()
			_failed = false
			screen.clear_trouble()
			if not await _onboard(Loc.t("launch.signedOut")):
				return
			continue
		# A refusal does not change by itself: it is said, and asked again when the player wants.
		_failed = true
		_refresh_status()
		await screen.retry_pressed
	_failed = false
	screen.clear_trouble()
	screen.set_stage("camp")
	# The bar shows the new stage before the camp's building holds the frame.
	await get_tree().process_frame
	_session.apply(session["data"])
	_show_account()
	_set_opening(GuideModel.is_active(_session.guide))
	# The base needs only the state, so it is ready (and the default screen) before the heavy map build.
	_base.build()
	_debug_time("base ready", started_ms)
	_refit()
	_refresh_status()
	# The title screen holds until the camp stands (and the opening movie, for a new player, has ended), then dissolves into it while
	# the map builds on.
	if _movie_layer != null:
		await _movie_done
	await StudioIdent.over(get_tree())
	_dissolve_launch()
	_play_era_reveal()
	_session.load_reports()
	# The alliance (and the help buttons that depend on it) does not wait for the map build.
	_session.refresh_alliance()
	_session.load_wallet()
	_session.load_missions()
	_live.load_events()
	_live.load_pass()
	_live.load_war()
	_setup_push()
	# Play purchases need a session: bought-but-unredeemed ones are sent again once billing connects (Billing.reconcile).
	_setup_billing()
	_setup_google()
	var reply := await _retry_start(_api.get_json.bind("/v1/map"))
	if not reply["ok"]:
		_show_error()
		return
	_session.apply({"now": reply["data"]["now"]})
	_session.set_liberations(reply["data"]["liberations"], int(reply["data"]["now"]))
	var map_started_ms := Time.get_ticks_msec()
	# Props only round the camera: the map is too big to dress all at once on a phone.
	_map.windowed = true
	await _map.build(reply["data"])
	_debug_time("map build", map_started_ms)
	if _fps_timer != null:
		_debug_log("[fps] map stages %s" % [_map.build_times])
	if is_instance_valid(_loading_layer):
		_loading_layer.queue_free()
	# Room past the edge, so the frontier shows all round.
	_camera.bounds = Iso.world_bounds(_map.size).grow(MAP_MARGIN)
	_camera.map_size = _map.size
	var own := _map.own_base_tile()
	if own.x >= 0:
		_camera.focus_world(Iso.tile_to_world(own.x + 1.0, own.y + 1.0))
	else:
		_camera.focus_world(Iso.tile_to_world(_map.size * 0.5, _map.size * 0.5))
	_apply_hidden_layers()
	_update_map_view()
	_loaded = true
	_refresh_status()
	_update_coords()
	_prompt_name_if_needed()
	# The live feeds start once the first build is done, so no snapshot arrives while the map is being built.
	_map_socket.start(Time.get_ticks_msec())

## Runs a start-up request, trying again with the client's backoff (1, 2, 5, 10 s) while the failure is transient, so a phone on
## a flaky network recovers by itself. Only a refusal ends it. "Unreachable" shows while it waits.
func _retry_start(request: Callable) -> Dictionary:
	var attempt := 0
	while true:
		var result: Dictionary = await request.call()
		if result["ok"]:
			_failed = false
			_refresh_status()
			return result
		if not SessionPolicy.is_transient(int(result["status"])):
			return result
		_failed = true
		_refresh_status()
		if _fps_timer != null:
			_debug_log("[start] attempt %d failed, status=%d, retrying in %d ms" % [attempt, int(result["status"]), SessionPolicy.start_backoff_ms(attempt)])
		await _wait_to_retry(attempt)
		attempt += 1
	return {}

## The wait before the next try, which "Try now" on the launch screen ends.
func _wait_to_retry(attempt: int) -> void:
	var until := Time.get_ticks_msec() + SessionPolicy.start_backoff_ms(attempt)
	_try_now = false
	while Time.get_ticks_msec() < until and not _try_now:
		await get_tree().process_frame

var _try_now := false

## Behind the launch screen: the mountain before anyone is up, once the studio's film has had its say.
func _sound_the_launch() -> void:
	await StudioIdent.over(get_tree())
	if _launch_layer != null and _movie_layer == null:
		GameSound.scene({"wind": 0.5, "birds": 0.35}, "camp_day")

## Web only: `?debug=net` prints the live feeds' connection changes and frame types to the browser console (debug aid).
func _debug_net() -> bool:
	if not OS.has_feature("web"):
		return false
	return JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('debug')") == "net"

## With `?debug=fps` on the web, prints how long a step took since `since_ms` (debug aid).
func _debug_time(what: String, since_ms: int) -> void:
	if _fps_timer != null:
		_debug_log("[fps] %s ms=%d at=%d" % [what, Time.get_ticks_msec() - since_ms, Time.get_ticks_msec()])

## Prints to the console and keeps the line in `window.revoltLog`, which tooling can read (debug aid).
func _debug_log(text: String) -> void:
	print(text)
	JavaScriptBridge.eval("(window.revoltLog = window.revoltLog || []).push(%s)" % JSON.stringify(text))

## Web only: `?debug=fps` prints frame rate, draw calls and object counts to the console every 3 s, and gives the page
## `window.revoltShow("base" | "map" | "reports")`, `window.revoltLang("en" | "ar" | "fr")`, `window.revoltRefresh()`,
## `window.revoltReport(json)` (a battle report as the server sends it, pushed as the map socket would), `window.revoltSheet(id)` (opens a building's sheet on the base), `window.revoltPost(path, json)` (a POST as the player, for the alliance checks) and `window.revoltHide(layer, hidden)`
## to hide a map layer at runtime ("ground", "props", "objects"), to see what each costs (debug aid).
var _js_hide: JavaScriptObject
var _js_show: JavaScriptObject
var _js_lang: JavaScriptObject
var _js_refresh: JavaScriptObject
var _js_report: JavaScriptObject
var _js_sheet: JavaScriptObject
var _js_post: JavaScriptObject
var _js_tile: JavaScriptObject
var _fps_timer: Timer

func _setup_fps_debug() -> void:
	if not OS.has_feature("web"):
		return
	if JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('debug')") != "fps":
		return
	_js_hide = JavaScriptBridge.create_callback(func(args: Array) -> void: _map.set_layer_visible(str(args[0]), not bool(args[1])))
	JavaScriptBridge.get_interface("window").revoltHide = _js_hide
	_js_show = JavaScriptBridge.create_callback(func(args: Array) -> void: _show_screen(str(args[0])))
	JavaScriptBridge.get_interface("window").revoltShow = _js_show
	_js_lang = JavaScriptBridge.create_callback(func(args: Array) -> void: _apply_language(str(args[0])))
	JavaScriptBridge.get_interface("window").revoltLang = _js_lang
	_js_refresh = JavaScriptBridge.create_callback(func(_args: Array) -> void: _session.refresh())
	JavaScriptBridge.get_interface("window").revoltRefresh = _js_refresh
	_js_report = JavaScriptBridge.create_callback(func(args: Array) -> void: _inject_report(str(args[0])))
	JavaScriptBridge.get_interface("window").revoltReport = _js_report
	_js_sheet = JavaScriptBridge.create_callback(func(args: Array) -> void: _base.open_card(str(args[0])))
	JavaScriptBridge.get_interface("window").revoltSheet = _js_sheet
	_js_tile = JavaScriptBridge.create_callback(func(args: Array) -> void: _select_tile(Vector2i(int(args[0]), int(args[1]))))
	JavaScriptBridge.get_interface("window").revoltTile = _js_tile
	_js_post = JavaScriptBridge.create_callback(func(args: Array) -> void: _debug_post(str(args[0]), str(args[1])))
	JavaScriptBridge.get_interface("window").revoltPost = _js_post
	_fps_timer = Timer.new()
	_fps_timer.wait_time = 3.0
	_fps_timer.timeout.connect(func() -> void:
		_debug_log("[fps] screen=%s fps=%d process_ms=%.1f draw_calls=%d objects=%d primitives=%d" % [
			_screen, Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]))
	add_child(_fps_timer)
	_fps_timer.start()

func _setup_sockets() -> void:
	if _debug_net():
		_map_socket.connection_changed.connect(func(open: bool) -> void: print("[net] map socket open=", open))
		_map_socket.message.connect(func(msg: Dictionary) -> void: print("[net] map frame ", msg["type"]))
		_alliance_socket.connection_changed.connect(func(open: bool) -> void: print("[net] alliance socket open=", open))
		_alliance_socket.message.connect(func(msg: Dictionary) -> void: print("[net] alliance frame ", msg["type"]))
	_map_socket.url = LiveSocket.ws_url(_api.base_url, "/v1/map/ws")
	_map_socket.token_source = func() -> String: return _api.token
	_map_socket.parser = MapMessages.parse
	_map_socket.message.connect(_on_map_message)
	# A closed feed (while it should be running) is the first sign of a lost connection: ask the server once. If it answers,
	# the quick reconnect changes nothing; if not, the session goes offline by the usual rule.
	_map_socket.connection_changed.connect(func(open: bool) -> void:
		if not open and _map_socket.is_running():
			_session.refresh())
	add_child(_map_socket)
	_alliance_socket.url = LiveSocket.ws_url(_api.base_url, "/v1/alliance/ws")
	_alliance_socket.token_source = func() -> String: return _api.token
	_alliance_socket.parser = AllianceMessages.parse
	_alliance_socket.message.connect(_on_alliance_message)
	_alliance_socket.connection_changed.connect(func(open: bool) -> void: _alliance_screen.set_connected(open))
	add_child(_alliance_socket)
	# The server no longer knows this token: stop retrying (nothing else is done, see Session).
	_session.auth_lost.connect(func() -> void:
		_map_socket.stop()
		_alliance_socket.stop())

## Debug aid (`?debug=fps`): a POST to the server as the player's own session (`revoltPost(path, json)`), then the alliance and the
## base are fetched again. The token is never printed. Used to make an alliance on the pane's guest for the help check.
func _debug_post(path: String, text: String) -> void:
	var parser := JSON.new()
	var body: Variant = parser.data if parser.parse(text) == OK else {}
	var reply := await _api.post_json(path, body)
	_debug_log("[post] %s status=%d" % [path, int(reply["status"])])
	_session.refresh_alliance()
	_session.refresh()

## Debug aid (`?debug=fps`): one report as the server sends it, taken as if pushed on the map socket.
func _inject_report(text: String) -> void:
	var parser := JSON.new()
	if parser.parse(text) == OK and parser.data is Dictionary:
		_session.add_report(parser.data)

## The alliance feed runs only while the player is in an alliance (the server checks the membership when it connects, so another
## alliance means a new connection).
func _on_alliance_id_changed(id: String) -> void:
	_alliance_socket.stop()
	if id != "":
		_alliance_socket.start(Time.get_ticks_msec())

## A tap on the map (the camera says it was a real tap, not a drag, and no HUD control took it): selects the tile or target under it.
func _on_map_tapped(screen: Vector2) -> void:
	if _screen == "map" and _loaded and not _map.snapshot.is_empty() and WarMap.is_far(_camera.view_zoom):
		# On the chart of the country a tap goes there.
		_fly_to(_camera.world_at(screen), GO_NEAR_ZOOM)
		return
	if _screen != "map" or not _loaded or _map.snapshot.is_empty():
		return
	if _spot_building != "":
		var spot := _spot_at(screen)
		if spot != AllianceGhostModel.NO_TILE:
			_move_ghost(spot)
		return
	# The sign over a fight is over everything.
	var fight := _map.markers().pick_fight(_camera.world_at(screen))
	if fight != "" and _watch(fight):
		return
	# A column on the road is over the ground: it is asked first.
	var march := _map.markers().pick(_camera.world_at(screen))
	if march != "":
		_select_tile(Vector2i(-1, -1))
		_march_tokens.choose(march)
		return
	_march_tokens.dismiss()
	var tile := _tile_at(screen)
	var site := _alliance_building_at(tile)
	if site != "":
		_show_screen("alliance")
		_alliance_screen.open_building(site)
		return
	_select_tile(tile)

## The tile that names what is under the finger (MapPicker).
func _tile_at(screen: Vector2) -> Vector2i:
	return MapPicker.pick(_map.snapshot, _map.size, _camera.world_at(screen), _map.sights())

## A press on the ghost while placing takes the drag: the held pointer moves the ghost tile by tile and the map does not pan.
func _on_map_pressed(screen: Vector2) -> void:
	if _spot_building == "" or _screen != "map" or _spot_bar.get_global_rect().has_point(screen):
		return
	if _ghost_tile != AllianceGhostModel.NO_TILE and AllianceBuildingsModel.ground_of(_spot_building, _ghost_tile).has_point(MapPicker.tile_under(_map.size, _camera.world_at(screen))):
		_ghost_drag = true
		_camera.pan_blocked = true

## Where the ghost goes for a finger there: its squares lie round the finger. NO_TILE off the map.
func _spot_at(screen: Vector2) -> Vector2i:
	var at := _camera.world_at(screen)
	return AllianceGhostModel.NO_TILE if MapPicker.tile_under(_map.size, at).x < 0 else AllianceGhostModel.corner_at(at, AllianceBuildingsModel.span_of(_spot_building))

## The held pointer over the ghost's drag: the ghost follows the tile under it; the tint and Build here update at each step.
func _on_map_dragged(screen: Vector2) -> void:
	if not _ghost_drag:
		return
	var tile := _spot_at(screen)
	if tile != AllianceGhostModel.NO_TILE and tile != _ghost_tile:
		_move_ghost(tile)

## The drag ends (the ghost stays where it was dropped, valid or not); the map pans again.
func _end_ghost_drag() -> void:
	_ghost_drag = false
	_camera.pan_blocked = false

## The id of the viewer's own alliance building on `tile`, or "" when there is none.
func _alliance_building_at(tile: Vector2i) -> String:
	var a: Variant = _session.alliance if _session != null else null
	if not a is Dictionary or not a.get("buildings") is Array:
		return ""
	for b: Variant in a["buildings"]:
		if b is Dictionary and AllianceBuildingsModel.ground_of(String(b.get("building", "")), Vector2i(int(b.get("x", -9)), int(b.get("y", -9)))).has_point(tile):
			return String(b.get("building", ""))
	return ""

## The leader places an alliance building on the map: the alliance page steps aside, the tiles it may take light up, and the ghost of the
## building stands on the valid tile nearest the HQ. Taps move the ghost; "Build here" starts it (SpotPickBar).
func _start_spot_pick(building: String) -> void:
	if _session == null or not _session.alliance is Dictionary or not _loaded:
		return
	var a: Dictionary = _session.alliance
	_spot_building = building
	_spot_home = _home
	_spot_territory = AllianceSpotModel.tile_set(AllianceBuildingsModel.territory_tiles(a.get("territory")))
	var builds: Array = a["buildings"] if a.get("buildings") is Array else []
	_spot_blocked = AllianceSpotModel.blocked_set(_map.snapshot, builds, building, _map.sights())
	_spot_blocked.merge(AllianceSpotModel.rough_ground(_spot_territory, _map.size, int(_map.snapshot["terrainSeed"]), _map.flags()))
	var span := AllianceBuildingsModel.span_of(building)
	_spot_valid = AllianceSpotModel.valid_tiles(_map.size, _spot_territory, _spot_blocked, span)
	var hq: Variant = a.get("hq")
	var hq_tile := Vector2i(int(hq["x"]), int(hq["y"])) if hq is Dictionary else Vector2i(0, 0)
	_select_tile(Vector2i(-1, -1))
	_show_screen("map")
	_map.set_spot_tiles(AllianceSpotModel.lit_squares(_spot_valid, span))
	_spot_bar.show_for(AllianceBuildingsModel.name_of(building))
	var start := AllianceGhostModel.default_tile(hq_tile, _spot_valid)
	_move_ghost(start)
	# Centre the map on the ghost, so the spot is in view when placement starts.
	if start != AllianceGhostModel.NO_TILE:
		_camera.focus_world(AllianceBuildingsModel.middle_of(AllianceBuildingsModel.ground_of(building, start)))

## Puts the ghost on `tile` (any tile on the map): the map tints it green or red, and the bar says whether Build here may be pressed.
func _move_ghost(tile: Vector2i) -> void:
	_ghost_tile = tile
	var reason := AllianceGhostModel.reason(tile, _map.size, _spot_territory, _spot_blocked, AllianceBuildingsModel.span_of(_spot_building))
	_map.set_ghost(tile, reason == AllianceSpotModel.REASON_OK, _spot_building)
	_spot_bar.set_spot(tile, reason)

## "Build here": starts the building at the ghost's tile. A refusal's reason shows on the bar; a success ends the placement.
func _on_build_requested(tile: Vector2i) -> void:
	var building := _spot_building
	var verdict: Dictionary = await _session.start_build(building, tile.x, tile.y)
	if verdict["ok"]:
		_end_spot_pick()
	elif verdict["reason"] != "":
		_spot_bar.show_note("reason." + String(verdict["reason"]))

## Ends a placement (built or cancelled): the map clears its ghost and lights, and the alliance page comes back on the Buildings tab.
func _end_spot_pick() -> void:
	var none: Array[Vector2i] = []
	var built := _spot_building
	_spot_building = ""
	_spot_valid = none
	_ghost_tile = AllianceGhostModel.NO_TILE
	_end_ghost_drag()
	_map.set_spot_tiles(none)
	_map.set_ghost(AllianceGhostModel.NO_TILE, true)
	_spot_bar.hide_bar()
	_show_screen("alliance")
	_home = _spot_home
	_alliance_screen.show_buildings(built)

## Selects a tile (the outline on the map and the sheet), or clears the selection with (-1, -1).
func _select_tile(tile: Vector2i) -> void:
	if tile.x >= 0:
		_find_sheet.close()
		_neighbours_sheet.close()
	_other_front = false
	_session.from_tents = false
	_move_sheet.close()
	_map.overlay().set_selected(tile)
	_tile_panel.show_tile(tile)
	_uncover = 3 if tile.x >= 0 else 0
	_update_coords()

## The leader's Place or Move HQ on the shown tile: the server decides; a refusal's reason shows under the button, and on success the map
## socket turns the tile into the HQ.
func _place_hq(tile: Vector2i) -> void:
	var verdict: Dictionary = await _session.place_hq(tile.x, tile.y)
	if verdict["reason"] == "buildings_will_be_lost":
		_ask_hq_move(tile, AllianceBuildingsModel.lost_ids(verdict))
		return
	_show_hq_verdict(tile, verdict)

## The move would destroy these alliance buildings: the leader confirms or cancels (the server refuses without the confirmation).
func _ask_hq_move(tile: Vector2i, lost: Array[String]) -> void:
	_hq_move_tile = tile
	var names := PackedStringArray()
	for id: String in lost:
		names.append(AllianceBuildingsModel.name_of(id))
	_hq_warning.message.text = Loc.t("alliance.hqMoveTitle") + "\n\n" + Loc.t("alliance.hqMoveWarning", {"buildings": ", ".join(names)})
	_hq_warning.yes.text = Loc.t("alliance.confirmYes")
	_hq_warning.no.text = Loc.t("alliance.confirmNo")
	_hq_warning.visible = true

func _on_hq_warning_answered(yes: bool) -> void:
	_hq_warning.visible = false
	var tile := _hq_move_tile
	_hq_move_tile = Vector2i(-1, -1)
	if not yes or tile.x < 0:
		return
	var verdict: Dictionary = await _session.place_hq(tile.x, tile.y, true)
	_show_hq_verdict(tile, verdict)

## A refused placement shows its reason under the tile's button, while the sheet still shows that tile.
func _show_hq_verdict(tile: Vector2i, verdict: Dictionary) -> void:
	if verdict["ok"] or verdict["reason"] == "":
		return
	if _tile_panel.tile() != tile:
		return
	_tile_panel.show_notice("unreachable" if verdict["reason"] == "error" else String(verdict["reason"]))

## The viewer's alliance territory and buildings go on the map (none without an alliance).
func _update_alliance_zone() -> void:
	var a: Variant = _session.alliance
	if a is Dictionary:
		var buildings: Array = a["buildings"] if a.get("buildings") is Array else []
		_map.set_alliance_zone(AllianceBuildingsModel.territory_tiles(a.get("territory")), buildings, LanternModel.raid(a, _session.clock.now_ms(Time.get_ticks_msec())))
	else:
		_map.set_alliance_zone(AllianceBuildingsModel.territory_tiles([]), [])

## Opens the march sheet for a target the tile sheet showed, from the player's own camp.
func _open_march_sheet(npc: Dictionary, mode := "march", rally := {}) -> void:
	# Only a march of one's own may leave from the tents: a rally gathers at the camps.
	if mode != "march":
		_session.from_tents = false
	var from := _front_tile()
	if from.x < 0 or _session.state.is_empty():
		return
	_march_sheet.open(npc, from, mode, rally)

## Opens the harvest sheet for a free resource site the tile sheet showed, from the player's own camp.
func _open_harvest_sheet(site: Dictionary) -> void:
	_session.from_tents = false
	var from := _map.own_base_tile()
	if from.x < 0 or _session.state.is_empty():
		return
	_march_sheet.open(site, from, "harvest")

## Calls a march home (the button on the tile sheet, `from_tile`, or on the march's card), then fetches the base again.
## "not_found" means there was nothing to recall (it came home already): no message. Any other refusal shows its reason on the sheet
## that sent it, and only there (the tile sheet only while it still shows that tile).
func _recall_harvest(march_id: String, from_tile: bool) -> void:
	var tile := _tile_panel.tile()
	var verdict: Dictionary = await _session.recall_march(march_id)
	_tile_panel.refresh()
	var reason := ""
	if not (verdict["ok"] or verdict["reason"] in ["", "not_found"]):
		reason = "unreachable" if verdict["reason"] == "error" else String(verdict["reason"])
	if from_tile:
		if _tile_panel.tile() == tile:
			_tile_panel.show_notice(reason)
	else:
		_march_tokens.show_notice(reason)

## Spends one of the rare march speed-ups on a march that is out.
func _hasten_march(march_id: String) -> void:
	var verdict: Dictionary = await _session.hasten_march(march_id)
	if verdict["ok"]:
		GameSound.play("march")
	_march_tokens.show_notice("" if verdict["ok"] or verdict["reason"] in ["", "not_found"] else _said(verdict))

## A speed-up tapped in the bag: most open the sheet of what runs now; the one for marches goes to a march on the map.
func _use_item(id: String) -> void:
	if id != ItemModel.march_item():
		_speed_sheet.open("", id)
		return
	for r: Dictionary in MarchesModel.rows(_own_marches(), _clock.now_ms(Time.get_ticks_msec())):
		if r["can_hasten"]:
			_show_screen("map")
			_look_at_march(String(r["id"]))
			_march_tokens.choose.call_deferred(String(r["id"]))
			return
	_news.say(Loc.t("orders.noneOut"))

## One chat line from the player, as a frame on the alliance socket; false when the socket is not open.
func _send_chat(text: String) -> bool:
	return _alliance_socket.send_text(AllianceMessages.chat_frame(text))

func _on_map_message(msg: Dictionary) -> void:
	_session.mark_reachable()
	match msg["type"]:
		"map":
			var snap: Dictionary = msg["snapshot"]
			_session.apply({"now": snap["now"]})
			_session.set_liberations(snap["liberations"], int(snap["now"]))
			await _map.apply_snapshot(snap)
		"neighbours":
			# Only what the computer-run camps did: laid over the snapshot that is held.
			_session.apply({"now": msg["now"]})
			if _loaded and not _map.snapshot.is_empty():
				await _map.apply_snapshot(NeighbourModel.merged(_map.snapshot, msg))
		"report":
			_session.add_report(msg["report"])
		"base_changed":
			_session.refresh()

## Asks the alliance for help with the running upgrade; a refusal's reason shows on the pill for a moment.
func _ask_help(kind: String) -> void:
	var verdict := await _session.request_help(kind)
	if not verdict["ok"] and verdict["reason"] != "":
		_news.say(Loc.t("reason." + String(verdict["reason"])))

func _on_alliance_message(msg: Dictionary) -> void:
	_session.mark_reachable()
	if msg["type"] == "error":
		_alliance_screen.show_note(String(msg["reason"]))
	elif _session.apply_alliance_message(msg):
		_alliance_socket.stop()

func _build_quit_dialog() -> void:
	# Over the launch screen and the opening movie too.
	var over := CanvasLayer.new()
	over.layer = 120
	add_child(over)
	_quit_dialog.theme = HudTheme.build()
	_quit_dialog.layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	over.add_child(_quit_dialog)
	_quit_dialog.answered.connect(func(yes: bool) -> void:
		_quit_dialog.visible = false
		if yes:
			if _loaded:
				_notices.leave(_planned_notices(), _session.background)
			quit_game.call())

## What "Quit" does (tests put something else here).
var quit_game: Callable = func() -> void: get_tree().quit()

## The phone's back button: it closes what is on top, one thing a press, and when only the camp or the map is left it asks before leaving.
func _go_back() -> void:
	if _quit_dialog.visible:
		_quit_dialog.visible = false
	elif not _step_back():
		_quit_dialog.message.text = Loc.t("leave.ask")
		_quit_dialog.no.text = Loc.t("leave.stay")
		_quit_dialog.yes.text = Loc.t("leave.quit")
		_quit_dialog.visible = true

## Closes the topmost thing that is open; false when there is none.
func _step_back() -> bool:
	# The studio's film hears the button itself.
	if StudioIdent.is_up(get_tree()):
		return true
	if _movie != null:
		_movie.skip()
		return true
	if _launch_layer != null:
		if _land_choice != null:
			_land_choice.back_pressed.emit()
			return true
		return false
	# Any question on the screen is answered with no.
	for d: KitDialog in _hud_root.find_children("*", "KitDialog", true, false):
		if d.is_visible_in_tree():
			d.answered.emit(false)
			return true
	if _name_dialog.visible:
		_name_dialog._dismiss()
	elif _paper.is_open():
		_paper.close()
	elif _news.sheet.is_open():
		_news.sheet.close()
	elif _finale.is_open():
		_finale.close()
	elif _reward_popup.is_open():
		# While it is being collected it closes by itself.
		if _reward_popup.state in ["open", "failed"]:
			_reward_popup.close()
	elif _speed_sheet.is_open():
		_speed_sheet.close()
	elif _battle.is_open():
		_battle.step_back()
	elif _talk.is_open():
		# Reads on, as a tap does; a question waits for another day.
		if _talk.asks():
			_talk.close()
		else:
			_talk.advance()
	elif _era_notice.visible:
		_era_notice.close()
	elif _resource_sheet.visible:
		_resource_sheet.close()
	elif _march_sheet.is_open():
		_march_sheet.step_back()
	elif _sweep_sheet.is_open():
		_sweep_sheet.close()
	elif _spot_building != "":
		_end_spot_pick()
	elif _screen != "base" and _screen != "map":
		_page_back()
	elif _base.card_layer.visible or _base.dock.visible:
		_base.deselect()
	elif _move_sheet.visible:
		_move_sheet.close()
	elif _tile_panel.visible:
		_select_tile(Vector2i(-1, -1))
	elif _find_sheet.visible:
		_close_find()
	elif _neighbours_sheet.visible:
		_neighbours_sheet.close()
		_update_coords()
	else:
		return false
	return true

## Back on a page does what the page's own back button does.
func _page_back() -> void:
	if _screen == "alliance" and _alliance_screen.step_back():
		return
	var pages := {"reports": _reports_screen, "alliance": _alliance_screen, "heroes": _heroes_screen, "missions": _missions_screen, "story": _story_screen, "store": _store_screen,
		"ranks": _ranks_screen, "live": _live_screen, "bag": _bag_screen, "gifts": _gifts_screen, "settings": _settings}
	if pages.has(_screen):
		(pages[_screen] as PageFrame).back_pressed.emit()
	else:
		_show_screen(_home)

func _show_notices_setting() -> void:
	_settings.set_notices(_notices.available(), _notices.is_on(), _notices.available() and not _notices.is_allowed())

## What the phone is to tell while the game is away: everything that runs now.
func _planned_notices() -> Array:
	if not _clock.is_synced() or _session.state.is_empty():
		return []
	var now := _clock.now_ms(Time.get_ticks_msec())
	var amounts := ResourceDisplay.amounts(_session.resources, _session.levels, _session.last_updated, now, _session.liberations)
	var here := Time.get_time_dict_from_system()
	return NoticeModel.plan(_session.state, now, _session.sweep_notice, amounts, HudModel.rates(_session.levels, _session.liberations, now), int(here["hour"]) * 60 + int(here["minute"]))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	if what == NOTIFICATION_APPLICATION_PAUSED and _loaded:
		_notices.leave(_planned_notices(), _session.background)
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_notices.back()
		_show_notices_setting()
	if what == NOTIFICATION_APPLICATION_RESUMED and _loaded:
		# Back from the background: the state may have moved, and a socket the OS dropped is reconnected.
		var now := Time.get_ticks_msec()
		_session.refresh()
		_session.load_reports()
		_session.refresh_alliance()
		_session.load_wallet()
		_session.load_missions()
		_live.load_events()
		_live.load_pass()
		_map_socket.ensure_open(now)
		_alliance_socket.ensure_open(now)

## Web only: `?hide=props` hides map layers, to see what each one contributes (debug aid).
func _apply_hidden_layers() -> void:
	if not OS.has_feature("web"):
		return
	var q: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('hide')")
	if q is String and q != "":
		for layer in (q as String).split(","):
			_map.set_layer_visible(layer, false)

func _show_error() -> void:
	_failed = true
	_refresh_status()

## The card in the middle: the failure, or "Loading" while the base or the map waits for its first build; nothing otherwise.
func _refresh_status() -> void:
	if _launch_layer != null:
		if _failed:
			_onboarding.show_trouble(_api.last_failure)
		else:
			_onboarding.clear_trouble()
	if _failed:
		# The failure's codes under the message, so a report from a phone says what went wrong.
		_status.show_status("offline", Loc.t("reason.unreachableStart"), Loc.t("reason.unreachableDetail", _api.last_failure))
	elif _screen == "base" and not _base.is_built():
		_status.show_status("hourglass", Loc.t("alliance.loading"))
	elif _screen == "map" and not _loaded:
		_status.show_status("hourglass", Loc.t("map.loading"))
	else:
		_status.visible = false

## Shows "base" or "map", or a page. The hidden screen is neither drawn nor given input.
func _show_screen(requested: String) -> void:
	# "hall" opens the Rankings page on the Hall of Heroes (the era scene shows it after the jump).
	var screen := "ranks" if requested == "hall" else requested
	_screen = screen
	if screen == "base" or screen == "map":
		_home = screen
	var on_map := screen == "map"
	_world.visible = on_map
	_world.process_mode = Node.PROCESS_MODE_INHERIT if on_map else Node.PROCESS_MODE_DISABLED
	_base.set_active(screen == "base")
	_guide.set_page_active(screen == "base")
	_reports_screen.visible = screen == "reports"
	_alliance_screen.visible = screen == "alliance"
	_heroes_screen.visible = screen == "heroes"
	_missions_screen.visible = screen == "missions"
	_story_screen.visible = screen == "story"
	_store_screen.visible = screen == "store"
	_ranks_screen.visible = screen == "ranks"
	_live_screen.visible = screen == "live"
	_sweep_sheet.close()
	if requested == "hall":
		_ranks_screen.show_hall()
	_bag_screen.visible = screen == "bag"
	_gifts_screen.visible = screen == "gifts"
	_speed_sheet.close()
	_neighbours_sheet.close()
	_settings.visible = screen == "settings"
	# The tab bar is on every screen; the resource bar is not on Settings.
	_top.visible = screen != "settings"
	_top.show_context(screen)
	_bottom.set_screen(screen)
	_show_home_buttons()
	if screen == "reports":
		_reports_unseen = false
		_update_dots()
	_march_sheet.close()
	_find_sheet.close()
	if screen != "map":
		_select_tile(Vector2i(-1, -1))
	if screen == "reports":
		# The list shows at once from what is held; the server's list (which may hold a report the socket missed) follows.
		_session.load_reports()
	elif screen == "alliance":
		_session.refresh_alliance()
	_refresh_status()
	_update_coords()

## A report pushed on the map socket: the notice, which opens the report when tapped.
func _on_new_report(report: Dictionary) -> void:
	_news.report(report, _clock.now_ms(Time.get_ticks_msec()))
	if _screen != "reports":
		_reports_unseen = true
		_update_dots()

func _open_report(id: String) -> void:
	_show_screen("reports")
	_reports_screen.open_report(id)

## A tapped notice shows the fight itself first; the report is one tap further.
func _watch_or_open(id: String) -> void:
	if not _watch(id):
		_open_report(id)

## What the land is like where a report was fought (BattlePlaces.of): at home, ours.
func _land_of(report: Dictionary) -> Dictionary:
	var target: Variant = report.get("target")
	if not _loaded or not target is Dictionary or not WireCheck.is_num(target.get("x")) or not WireCheck.is_num(target.get("y")):
		return {"land": CampArt.home}
	var x := int(target["x"])
	var y := int(target["y"])
	return {"land": CampArt.home if report.get("sweep") is Dictionary or bool(report.get("atCamp", false)) else LandLook.at(x, y), "terrain": _map.terrain_at_tile(x, y), "down": float(x + y) / (2.0 * maxi(_map.size, 1))}

func _watch(id: String) -> bool:
	for r: Dictionary in _session.reports:
		if String(r["id"]) == id:
			_paper_due = r if PaperModel.worth(r) != "" and not _printed.has(id) else {}
			return _battle.open(r, _land_of(r))
	return false

## The battles whose front page has been seen.
var _printed := {}

## The fight is over and it was a big one: the paper is out.
func _print_paper(report: Dictionary) -> void:
	if report.is_empty():
		return
	_printed[String(report["id"])] = true
	# A player who has not chosen a name yet is written about as their column.
	_paper.open(report, PlayerNameModel.display(_session.account) if _session.account.get("nameChosen") == true else Loc.t("paper.someone"))

func _after_battle() -> void:
	_print_paper(_paper_due)
	_paper_due = {}

## Kaddour tells the chapter, or calls the player to its reward.
func _tell_story() -> void:
	var bg := _session.background
	var ready := StoryModel.status(_session.state, bg) == "ready"
	var pages := StoryTalk.pages(_session.state, bg)
	if pages.is_empty():
		return
	_talk.finished.connect(_story_told.bind(ready), CONNECT_ONE_SHOT)
	_talk.open(pages)

func _story_told(ready: bool) -> void:
	if ready:
		var chapter := StoryModel.current(_session.state, _session.background)
		if not chapter.is_empty():
			_offer_story_reward(_story_screen.chapter_heading(StoryModel.claimed(_session.state), chapter), "", StoryModel.reward_items(chapter))
		return
	_chapters_told = StoryModel.claimed(_session.state) + 1
	EraSeen.save_seen(str(_chapters_told), "told")

## Someone has come with today's camp story: they ask, the player chooses, and what came of it is told.
func _tell_tale() -> void:
	if _session.tale.is_empty() or _talk.is_open():
		return
	_talk.open([TaleModel.ask_page(_session.tale, _amounts_now())])

func _on_tale_chosen(option: String) -> void:
	var verdict: Dictionary = await _session.answer_tale(option)
	if not verdict["ok"] or not _session.state.get("tale") is Dictionary:
		_talk.close()
		_session.refresh()
		return
	_session.tale = {}
	GameSound.play("reward")
	_talk.open([TaleModel.result_page(_session.state["tale"])])

func _amounts_now() -> Dictionary:
	return ResourceDisplay.amounts(_session.resources, _session.levels, _session.last_updated, _clock.now_ms(Time.get_ticks_msec()), _session.liberations)

func _open_sweep() -> void:
	_sweep_sheet.open(_clock.now_ms(Time.get_ticks_msec()), _amounts_now())

## What the player hears: the battle, the camp from where they look at it, or the wind over the map.
func _update_sound(now: int) -> void:
	if _movie_layer != null:
		GameSound.scene({}, "")
		return
	if _launch_layer != null:
		return
	if _battle.is_open():
		GameSound.scene({"wind": 0.5}, "" if _battle.is_over() else "battle")
		return
	var scene := _base.sound_scene(now)
	var on_base := _screen == "base"
	var beds := SoundModel.beds(_base.view.hearing() if on_base else {}, scene)
	if not on_base:
		# The camp is still there behind a page; the map has its own height and wind.
		beds = {"wind": 0.7 if _screen == "map" else 0.3, "birds": (0.35 if _screen == "map" else 0.2) * (1.0 - float(scene["night"])), "night": 0.3 * float(scene["night"]), "rain": (0.0 if _screen == "map" else 0.25) * float(scene.get("rain", 0.0))}
	GameSound.scene(beds, SoundModel.track(_screen, float(scene["night"]), CampArt.modern))

## Fits the base, and the Reports screen, between the HUD and the nav bar; called when either changes size.
func _refit() -> void:
	if _top_box == null:
		return
	var top := _top_box.get_global_rect().end.y
	_reports_screen.offset_top = top
	_reports_screen.offset_bottom = -NAV_HEIGHT
	_alliance_screen.offset_top = top
	_alliance_screen.offset_bottom = -NAV_HEIGHT
	_heroes_screen.offset_top = top
	_heroes_screen.offset_bottom = -NAV_HEIGHT
	_missions_screen.offset_top = top
	_missions_screen.offset_bottom = -NAV_HEIGHT
	_story_screen.offset_top = top
	_story_screen.offset_bottom = -NAV_HEIGHT
	_store_screen.offset_top = top
	_store_screen.offset_bottom = -NAV_HEIGHT
	_ranks_screen.offset_top = top
	_ranks_screen.offset_bottom = -NAV_HEIGHT
	_bag_screen.offset_top = top
	_bag_screen.offset_bottom = -NAV_HEIGHT
	_gifts_screen.offset_top = top
	_gifts_screen.offset_bottom = -NAV_HEIGHT
	for page: Control in [_live_screen, _sweep_sheet]:
		page.offset_top = top
		page.offset_bottom = -NAV_HEIGHT
	_news.messenger.place(_top.hanging()[1].end.y, get_viewport().get_visible_rect().size.x, TranslationServer.get_locale().begins_with("ar"))
	_place_buttons()
	_march_sheet.offset_top = top
	_march_sheet.offset_bottom = -NAV_HEIGHT
	_place_march_tokens()
	_map_tools.place(float(NAV_HEIGHT) + HudTheme.px(NavTab.RISE), TranslationServer.get_locale().begins_with("ar"))
	_update_map_tools()
	# Behind a page the bar is slim and the camp keeps its place: it is fitted again when it shows.
	if _top.is_slim():
		return
	_base.card_layer.offset_top = _top.beam_end()
	_base.card_layer.offset_bottom = 0.0 if _base.opening else -float(NAV_HEIGHT)
	if not _base.is_built():
		return
	# The land goes on behind what hangs from the beam; the camp itself starts under it.
	_base.refit(get_viewport().get_visible_rect().size, top - HANGING, 0.0 if _base.opening else float(NAV_HEIGHT))

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	# Every screen is under this root, so the stock buttons and fields take the kit's look everywhere.
	_hud_root.theme = HudTheme.build()
	layer.add_child(_hud_root)

	# The top (resource bar, player chip, context strip) and the bottom (round buttons, Base/Map switch) use the bronze HUD theme;
	# so does the building sheet. The other sheets keep their own styling until they are restyled.
	var theme := HudTheme.build()
	_base.panel.theme = theme
	_base.dock.theme = theme
	_top_box = _top
	_top.theme = theme
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top.offset_left = 0.0
	_top.offset_right = 0.0
	_top.offset_top = 0.0
	_top.chip_pressed.connect(_show_screen.bind("settings"))
	_hud_root.add_child(_top)

	_status.set_anchors_preset(Control.PRESET_CENTER)
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_root.add_child(_status)

	_coords.add_theme_font_size_override("font_size", HudTheme.font(UiKit.SMALL))
	_coords.add_theme_stylebox_override("normal", HudTheme.tag(16.0, 4.0))
	# A tap on the plate opens the Find sheet.
	_coords.mouse_filter = Control.MOUSE_FILTER_STOP
	_coords.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_open_find())
	# In a row, so the plate is as wide as its text, at the reading start.
	var coords_row := HBoxContainer.new()
	coords_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coords_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	coords_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	coords_row.offset_left = 24
	coords_row.offset_right = -24
	coords_row.offset_bottom = -16 - NAV_HEIGHT
	coords_row.add_child(_coords)
	_hud_root.add_child(coords_row)

	# The board of a tapped building over the tab bar, and the building card centred between the counters and the nav bar on a dim
	# backdrop (its band is set in _refit).
	# Under the board and the card, so an open building card's backdrop covers it.
	_hud_root.add_child(_story_button)
	_hud_root.add_child(_store_button)
	_hud_root.add_child(_ranks_button)
	_hud_root.add_child(_live_button)
	_hud_root.add_child(_gifts_button)
	_base.dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_base.dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_base.dock.offset_left = 16
	_base.dock.offset_right = -16
	_base.dock.offset_bottom = -NAV_HEIGHT - HudTheme.px(NavTab.RISE) - 4.0
	_hud_root.add_child(_base.dock)
	_base.card_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_base.card_layer.offset_bottom = -NAV_HEIGHT
	_hud_root.add_child(_base.card_layer)
	_base.panel.anchor_left = 0.0
	_base.panel.anchor_right = 1.0
	_base.panel.anchor_top = 0.5
	_base.panel.anchor_bottom = 0.5
	_base.panel.offset_left = CARD_SIDE
	_base.panel.offset_right = -CARD_SIDE
	_base.card_layer.add_child(_base.panel)

	# Above the screens, below the offline badge; hidden until its screen shows.
	_reports_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reports_screen.visible = false
	_hud_root.add_child(_reports_screen)
	_reports_screen.home_requested.connect(func() -> void: _show_screen(_home))
	_reports_screen.map_requested.connect(_show_screen.bind("map"))
	_session.reports_changed.connect(func() -> void: _reports_screen.set_reports(_session.reports))
	_reports_screen.set_reports(_session.reports)
	_alliance_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_alliance_screen.visible = false
	_alliance_screen.setup(_session)
	_alliance_screen.home_requested.connect(func() -> void: _show_screen(_home))
	_alliance_screen.send_chat = _send_chat
	_hud_root.add_child(_alliance_screen)
	_hud_root.add_child(_hq_warning)
	_hq_warning.answered.connect(_on_hq_warning_answered)
	# A tab of its own, and opened from the hero hall's card too; its back button goes home.
	_heroes_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_heroes_screen.visible = false
	_heroes_screen.setup(_session)
	_heroes_screen.closed.connect(func() -> void: _show_screen(_home))
	_base.heroes_requested.connect(func() -> void: _show_screen("heroes"))
	_hud_root.add_child(_heroes_screen)
	# Missions: the tab bar's first page; its back button goes home.
	_missions_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_missions_screen.visible = false
	_missions_screen.setup(_session)
	_missions_screen.closed.connect(func() -> void: _show_screen(_home))
	_hud_root.add_child(_missions_screen)
	_missions_screen.go_requested.connect(_go_to)
	# Story: a page opened from its round button on the base; its back button goes home (or out of a chapter being read again).
	_story_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_story_screen.visible = false
	_story_screen.setup(_session)
	_story_screen.closed.connect(func() -> void: _show_screen(_home))
	_story_screen.claim_requested.connect(_offer_story_reward)
	_hud_root.add_child(_story_screen)
	_story_button.pressed.connect(func() -> void: _show_screen("story"))
	# Store: a page opened from the round button in the base's other bottom corner; its back button goes home. Buying goes through Play (Billing).
	_store_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_store_screen.visible = false
	_store_screen.setup(_session, _billing.available)
	_store_screen.closed.connect(func() -> void: _show_screen(_home))
	_store_screen.buy_requested.connect(func(sku: String) -> void:
		_store_screen.set_note("")
		_billing.buy(sku))
	_store_screen.equip_requested.connect(func(slot: String, cosmetic: String) -> void: _session.equip(slot, cosmetic))
	_billing.redeemed.connect(func(outcome: int, _sku: String, data: Variant) -> void:
		_store_screen.set_note(StoreModel.redeemed_note(outcome, data)))
	_billing.purchase_failed.connect(func(code: int) -> void:
		_store_screen.set_note(StoreModel.failed_note(code))
		_store_screen.refresh())
	_hud_root.add_child(_store_screen)
	_store_button.pressed.connect(func() -> void: _show_screen("store"))
	# Rankings: the trophy button on the base, next to Store; a card's "View on map" jumps to an alliance's HQ.
	_ranks_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ranks_screen.visible = false
	_ranks_screen.setup(_session)
	_ranks_screen.closed.connect(func() -> void: _show_screen(_home))
	_ranks_screen.map_tile_requested.connect(func(tile: Vector2i) -> void:
		_show_screen("map")
		_look_at_tile(tile, true))
	_hud_root.add_child(_ranks_screen)
	_ranks_button.pressed.connect(func() -> void: _show_screen("ranks"))
	# Bag (modern era): the bottom bar's last slot, where Settings was; its back button goes home.
	_bag_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bag_screen.visible = false
	_bag_screen.setup(_session)
	_bag_screen.closed.connect(func() -> void: _show_screen(_home))
	_hud_root.add_child(_bag_screen)
	_bag_screen.item_requested.connect(_use_item)
	_gifts_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gifts_screen.visible = false
	_gifts_screen.setup(_session)
	_gifts_screen.closed.connect(func() -> void: _show_screen(_home))
	_gifts_screen.open_requested.connect(_offer_reward)
	_gifts_screen.item_requested.connect(_use_item)
	_hud_root.add_child(_gifts_screen)
	_gifts_button.pressed.connect(func() -> void: _show_screen("gifts"))
	_speed_sheet.setup(_session)
	_speed_sheet.gifts_requested.connect(func() -> void: _show_screen("gifts"))
	_base.speed_requested.connect(func(job: String) -> void: _speed_sheet.open(job))
	_live_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_live_screen.visible = false
	_live_screen.selling = func() -> bool: return StoreModel.can_buy(_session.store, _billing.available())
	_live_screen.setup(_live, _session)
	_live_screen.war.parade_requested.connect(func(who: String) -> void: _finale.open_parade(who, _session.state))
	_session.store_changed.connect(_show_home_buttons)
	_live_screen.closed.connect(func() -> void: _show_screen(_home))
	_live_screen.claim_requested.connect(_offer_reward)
	_live_screen.store_requested.connect(func() -> void: _show_screen("store"))
	_hud_root.add_child(_live_screen)
	_live_button.pressed.connect(func() -> void: _show_screen("live"))
	_live.changed.connect(_update_dots)
	_alliance_screen.setup_live(_live)
	_alliance_screen.fort.claim_requested.connect(_offer_reward)
	_story_screen.go_requested.connect(_go_to)
	_story_screen.finale_requested.connect(func() -> void: _finale.open(_session.state))
	_sweep_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sweep_sheet.setup(_session)
	_hud_root.add_child(_sweep_sheet)
	_session.missions_changed.connect(_update_dots)
	# Progress moves with play (an upgrade, a battle, a help): fetch again when the base changes, at most every 20 s.
	_session.state_changed.connect(func() -> void:
		if Time.get_ticks_msec() - _missions_fetched_ms >= MISSIONS_REFETCH_MS:
			_missions_fetched_ms = Time.get_ticks_msec()
			_session.load_missions())
	# The tapped tile's sheet sits above the nav bar, under the offline badge; the coordinates label hides while it shows.
	_tile_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_tile_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tile_panel.offset_left = 16
	_tile_panel.offset_right = -16
	# Clear of the raised middle tab.
	_tile_panel.offset_bottom = -NAV_HEIGHT - HudTheme.px(NavTab.RISE) - 4.0
	_tile_panel.closed.connect(func() -> void: _select_tile(Vector2i(-1, -1)))
	# The minimap, Find and My base sit in the bottom corner at the reading end, under the sheets.
	_map_tools.jump.connect(func(t: Vector2i) -> void: _look_at_tile(t, false))
	_map_tools.find_pressed.connect(_open_find)
	_map_tools.home_pressed.connect(_go_home)
	_map_tools.country_pressed.connect(_toggle_country)
	_map_tools.neighbours_pressed.connect(func() -> void:
		_select_tile(Vector2i(-1, -1))
		_find_sheet.close()
		_neighbours_sheet.open()
		_update_coords())
	_hud_root.add_child(_map_tools)
	_move_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_move_sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_move_sheet.offset_left = 16
	_move_sheet.offset_right = -16
	_move_sheet.offset_bottom = _tile_panel.offset_bottom
	_move_sheet.closed.connect(_move_sheet.close)
	_move_sheet.move_requested.connect(_move_camp)
	_move_sheet.tents_requested.connect(_send_expedition)
	_hud_root.add_child(_move_sheet)
	_tile_panel.move_requested.connect(func(t: Vector2i) -> void: _ask_to_move("camp", t))
	_tile_panel.tents_requested.connect(func(t: Vector2i) -> void: _ask_to_move("tents", t))
	_tile_panel.alliance_move_requested.connect(func() -> void: _ask_to_move("alliance", Vector2i(-1, -1)))
	_tile_panel.front_switched.connect(func() -> void: _other_front = not _other_front)
	_tile_panel.call_home_requested.connect(_call_expedition_home)
	_neighbours_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_neighbours_sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_neighbours_sheet.offset_left = 16
	_neighbours_sheet.offset_right = -16
	_neighbours_sheet.offset_bottom = _tile_panel.offset_bottom
	_neighbours_sheet.closed.connect(func() -> void:
		_neighbours_sheet.close()
		_update_coords())
	_neighbours_sheet.go.connect(func(t: Vector2i) -> void:
		_neighbours_sheet.close()
		_look_at_tile(t, true))
	_hud_root.add_child(_neighbours_sheet)
	_hud_root.add_child(_tile_panel)
	_find_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_find_sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_find_sheet.offset_left = 16
	_find_sheet.offset_right = -16
	_find_sheet.offset_bottom = _tile_panel.offset_bottom
	_find_sheet.closed.connect(_close_find)
	_find_sheet.go.connect(func(t: Vector2i) -> void: _look_at_tile(t, true))
	_hud_root.add_child(_find_sheet)
	# Send march on a target opens the sheet over the map; a march that left clears the selection with it.
	_march_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_march_sheet.setup(_session)
	_march_sheet.sent.connect(func() -> void:
		_select_tile(Vector2i(-1, -1)))
	_tile_panel.march_requested.connect(_open_march_sheet)
	_tile_panel.quick_requested.connect(_quick_march)
	_tile_panel.hq_requested.connect(_place_hq)
	_tile_panel.rally_start_requested.connect(func(npc: Dictionary) -> void: _open_march_sheet(npc, "rally_start"))
	_tile_panel.rally_join_requested.connect(func(npc: Dictionary, rally: Dictionary) -> void: _open_march_sheet(npc, "rally_join", rally))
	_tile_panel.harvest_requested.connect(_open_harvest_sheet)
	_tile_panel.aid_requested.connect(func(v: Dictionary) -> void:
		var from := _map.own_base_tile()
		if from.x >= 0 and not _session.state.is_empty():
			_session.from_tents = false
			_march_sheet.open(v, from, "aid"))
	_tile_panel.recall_requested.connect(func(march_id: String) -> void: _recall_harvest(march_id, true))
	_march_tokens.recall_requested.connect(func(march_id: String) -> void: _recall_harvest(march_id, false))
	_march_tokens.hasten_requested.connect(_hasten_march)
	_alliance_screen.rally_join_requested.connect(func(rally: Dictionary) -> void: _open_march_sheet(RallyModel.npc_of(rally), "rally_join", rally))
	_alliance_screen.pick_map_requested.connect(_start_spot_pick)
	_alliance_screen.look_requested.connect(func(tile: Vector2i) -> void:
		_show_screen("map")
		_look_at_tile(tile, true))
	_alliance_screen.chests_requested.connect(_offer_reward)
	_alliance_screen.place_hq_requested.connect(func() -> void:
		_show_screen("map")
		_news.say(Loc.t("together.noHqLeader")))
	_spot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_spot_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_spot_bar.offset_left = 16
	_spot_bar.offset_right = -16
	_spot_bar.offset_bottom = -NAV_HEIGHT - HudTheme.px(NavTab.RISE) - 4.0
	_spot_bar.build_requested.connect(_on_build_requested)
	_spot_bar.cancelled.connect(_end_spot_pick)
	_hud_root.add_child(_spot_bar)
	_hud_root.add_child(_march_sheet)
	# The player's marches float under the top box on the map only, so the base is never refitted when one starts or ends.
	_march_tokens.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_march_tokens.look_requested.connect(_look_at_march)
	_hud_root.add_child(_march_tokens)
	_build_offline_badge()
	# The messenger, a small portrait under the top bar's corner (`refit` places it), and the word about what the player just did.
	add_child(_news)
	_news.answered.connect(_on_news)
	_news.word.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_news.word.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_news.word.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_news.word.offset_bottom = -NAV_HEIGHT - HudTheme.px(NavTab.RISE + 176.0)
	_reports_screen.watch_requested.connect(_watch)
	_reports_screen.front_page_requested.connect(_print_paper)
	_session.report_received.connect(_on_new_report)
	_hud_root.add_child(_news.messenger)
	_hud_root.add_child(_news.word)

	_bottom.theme = theme
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom.offset_left = HudTheme.px(HudBottom.INSET_SIDE)
	_bottom.offset_right = -HudTheme.px(HudBottom.INSET_SIDE)
	_bottom.offset_top = -NAV_HEIGHT
	_bottom.offset_bottom = -HudTheme.px(HudBottom.INSET_BOTTOM)
	_bottom.page_requested.connect(_on_page_requested)
	_bottom.switch_requested.connect(_show_screen)
	_hud_root.add_child(_bottom)

	# Settings: a full page above everything but the offline badge's row; Back returns to Base or Map.
	_settings.theme = theme
	_settings.back_pressed.connect(func() -> void: _show_screen(_home))
	_settings.language_selected.connect(_on_language_chosen)
	_settings.opening_requested.connect(_replay_movie)
	_settings.sound_toggled.connect(GameSound.set_on)
	_settings.set_crash_reports(Privacy.crash_reports_on())
	_show_notices_setting()
	_settings.notices_toggled.connect(func(on: bool) -> void:
		_notices.set_on(on)
		# Android's question takes the player away for a moment; its answer is read when they are back.
		_show_notices_setting())
	_settings.crash_reports_toggled.connect(func(on: bool) -> void:
		Privacy.set_crash_reports(on)
		CrashReporting.apply(on)
		SentryReporter.apply(on))
	_settings.offset_bottom = -NAV_HEIGHT
	_hud_root.add_child(_settings)
	# The tab bar's raised tabs stand over every page.
	_hud_root.move_child(_bottom, -1)

	# Over everything, the tab bar included: the resource sheet, then the reward popup (its rewards fly up to the counters).
	_resource_sheet.theme = theme
	_hud_root.add_child(_resource_sheet)
	_era_notice.theme = theme
	_hud_root.add_child(_era_notice)
	_era_jump.theme = theme
	_hud_root.add_child(_era_jump)
	# The transformation card covers everything, the tab bar included, while it plays.
	var transform_layer := CanvasLayer.new()
	transform_layer.layer = 90
	add_child(transform_layer)
	_era_transform.theme = theme
	transform_layer.add_child(_era_transform)
	_era_jump.hall_requested.connect(_show_screen.bind("hall"))
	_top.resource_pressed.connect(_open_resource_sheet)
	_resource_sheet.building_requested.connect(func(building: String) -> void: _go_to_building(building))
	_reward_popup.theme = theme
	_hud_root.add_child(_reward_popup)
	_reward_popup.fly_target = func(item: Dictionary) -> Variant:
		if item["kind"] != "resource" or not _top.cells.has(item["id"]) or not _top.is_visible_in_tree():
			return null
		return (_top.cells[item["id"]] as Control).get_global_rect().get_center()
	_reward_popup.on_arrive = func(item: Dictionary) -> void:
		if item["kind"] == "resource" and _top.cells.has(item["id"]):
			_top.cells[item["id"]].pulse()
	_missions_screen.claim_requested.connect(_offer_mission_reward)
	# A person talking, and a fight being watched, are over the whole screen but under the rewards they lead to.
	_talk.theme = theme
	_battle.theme = theme
	_hud_root.add_child(_talk)
	_hud_root.add_child(_battle)
	_speed_sheet.theme = theme
	_hud_root.add_child(_speed_sheet)
	_hud_root.move_child(_reward_popup, -1)
	_battle.report_requested.connect(_open_report)
	_battle.report_requested.connect(func(_id: String) -> void: _after_battle())
	_battle.closed.connect(_after_battle)
	for over: Control in [_news.sheet, _paper]:
		over.theme = theme
		_hud_root.add_child(over)
	_hud_root.move_child(_reward_popup, -1)
	_base.view.mark_tapped.connect(_on_camp_mark)
	_base.goto_requested.connect(func(building: String) -> void: _go_to_building(building))
	_base.village_requested.connect(_show_a_village)
	_base.story_requested.connect(_tell_story)
	# What a building still lacks is won on the map: its search opens on the levels.
	_base.map_requested.connect(func() -> void:
		await _show_screen("map")
		_open_find())
	_base.tale_requested.connect(_tell_tale)
	_talk.chosen.connect(_on_tale_chosen)
	_finale.theme = theme
	_hud_root.add_child(_finale)
	# Above the reward popup too: it holds the keyboard while it is open.
	_name_dialog.theme = theme
	_hud_root.add_child(_name_dialog)
	# Last, so the opening's buttons take taps over every page above (the overlay itself passes taps through).
	_hud_root.add_child(_guide)
	_guide.setup(_session)
	_guide.finished.connect(_after_opening)
	_guide.building_pressed.connect(_base.select)
	# The first fight is watched like every other, then the opening goes on.
	_guide.raid_ready.connect(func(report: Dictionary) -> void:
		_battle.closed.connect(_guide.raid_shown, CONNECT_ONE_SHOT)
		_battle.open(report))
	_guide.attach_world(_base.view)
	# The guide's card steps aside while a building sheet is up, so the sheet's buttons (Train, Upgrade) stay in reach.
	_base.sheet_changed.connect(_guide.set_sheet_open)
	_base.dock.visibility_changed.connect(_show_home_buttons)
	_name_dialog.submitted.connect(_on_name_submitted)
	_settings.rename_pressed.connect(func() -> void:
		_name_dialog.open(_session.account.get("handle", "") if _session.account.get("nameChosen") == true else ""))
	_session.account_changed.connect(_show_account)

	_top.resized.connect(_refit)
	# The troop sheet is a page too: the player's row makes room for it.
	_march_sheet.visibility_changed.connect(func() -> void: _top.set_slim(_march_sheet.visible or (_screen != "map" and _screen != "base")))
	get_viewport().size_changed.connect(_refit)

## A bottom button for a page opens it; tapping the open page's button again goes back to Base or Map.
func _on_page_requested(page: String) -> void:
	_show_screen(_home if _screen == page else page)

## The reward popup for a done mission or quest; Collect claims it through the Session. It warns when a resource will not all fit.
func _offer_mission_reward(kind: String, id: String, title: String, subtitle: String, items: Array) -> void:
	var overflow := ""
	if not _session.resources.is_empty() and _clock.is_synced():
		var now := _clock.now_ms(Time.get_ticks_msec())
		var amounts := ResourceDisplay.amounts(_session.resources, _session.levels, _session.last_updated, now, _session.liberations)
		if RewardPopup.overflows(items, amounts, Balance.storage_cap(int(_session.levels["hq"]))):
			overflow = ResourceSheetModel.STORAGE_BUILDING
	_reward_popup.open(title, subtitle, items, _session.claim_mission.bind(kind, id), overflow)

## The reward popup for a story chapter whose objectives are met; Collect sends `story_claim` through the Session.
func _offer_story_reward(title: String, subtitle: String, items: Array) -> void:
	var overflow := ""
	if not _session.resources.is_empty() and _clock.is_synced():
		var now := _clock.now_ms(Time.get_ticks_msec())
		var amounts := ResourceDisplay.amounts(_session.resources, _session.levels, _session.last_updated, now, _session.liberations)
		if RewardPopup.overflows(items, amounts, Balance.storage_cap(int(_session.levels["hq"]))):
			overflow = ResourceSheetModel.STORAGE_BUILDING
	_reward_popup.open(title, subtitle, items, _session.claim_story, overflow)

## The reward popup for anything else that pays (an event, the pass, the great fort): `collect` is awaited on Collect.
func _offer_reward(title: String, items: Array, collect: Callable) -> void:
	var overflow := ""
	if not _session.resources.is_empty() and _clock.is_synced():
		var amounts := ResourceDisplay.amounts(_session.resources, _session.levels, _session.last_updated, _clock.now_ms(Time.get_ticks_msec()), _session.liberations)
		if RewardPopup.overflows(items, amounts, Balance.storage_cap(int(_session.levels["hq"]))):
			overflow = ResourceSheetModel.STORAGE_BUILDING
	_reward_popup.open(title, "", items, collect, overflow)

func _resource_model(id: String) -> Dictionary:
	var now := _clock.now_ms(Time.get_ticks_msec())
	var amounts := ResourceDisplay.amounts(_session.resources, _session.levels, _session.last_updated, now, _session.liberations)
	return ResourceSheetModel.build(id, amounts, _session.levels, _session.liberations, now)

func _open_resource_sheet(id: String) -> void:
	if _session.resources.is_empty() or not _clock.is_synced() or _reward_popup.is_open():
		return
	_resource_sheet.open(id, _resource_model(id))

## The base, with that building's card open on `mode`.
func _go_to_building(building: String, mode := "upgrade") -> void:
	_resource_sheet.close()
	if _screen != "base":
		_show_screen("base")
	if building == "barracks" and mode == "train":
		_news.greet_recruits()
	_base.open_card(building, mode)

## The one-dot marks: unread chat or an open help request on Alliance, a report not yet opened on Reports.
func _update_dots() -> void:
	var now := _clock.now_ms(Time.get_ticks_msec())
	_bottom.buttons["alliance"].set_dot(HudModel.alliance_dot(_session.unread(), HelpModel.open_requests(_session.help, now).size() + (AllianceHomeModel.chests_of(_session.alliance).size() if _session.alliance is Dictionary else 0)))
	_bottom.buttons["reports"].set_dot(_reports_unseen)
	_live_button.set_dot(LiveModel.waiting(_live.events, _live.season) > 0 or SeasonModel.calls(_live.war, _clock.now_ms(Time.get_ticks_msec())))
	_bottom.buttons["missions"].set_dot(MissionsModel.claimable(_session.missions) > 0)
	_gifts_button.set_dot(GiftModel.waiting(_session.gifts, now) > 0)
	_story_button.set_dot(StoryModel.claimable(_session.state, _session.background))

## The round buttons on the base: Story and Gifts in the bottom corner at the reading start, Events, Rankings and Store in the other, each
## column stacked from the tab bar up and centred (the map has its tools in the second corner).
func _place_buttons() -> void:
	var vp := get_viewport().get_visible_rect().size
	var side := HudTheme.px(MapTools.GAP)
	var rtl := TranslationServer.get_locale().begins_with("ar")
	_base.view.keep_clear = _top.hanging()
	var columns: Array = [[_story_button, _gifts_button], [_store_button, _ranks_button, _live_button]]
	for i in columns.size():
		var wide := 0.0
		for b: RoundButton in columns[i]:
			wide = maxf(wide, b.get_combined_minimum_size().x)
		var foot := vp.y - float(NAV_HEIGHT) - HudTheme.px(NavTab.RISE) - side
		var at_left := (i == 0) != rtl
		for b: RoundButton in columns[i]:
			b.size = b.get_combined_minimum_size()
			var mid := side + wide * 0.5 if at_left else vp.x - side - wide * 0.5
			b.position = Vector2(mid - b.size.x * 0.5, foot - b.size.y)
			if b != _store_button or b.visible:
				foot = b.position.y - side
			_base.view.keep_clear.append(Rect2(b.position, b.size))

## "Offline — reconnecting…", centred over the tab bar, above the map's coordinates. It is outside the top box, so it never moves the base.
func _build_offline_badge() -> void:
	# Names over the busy painting stand on dark plates (design system §3).
	for b: RoundButton in [_story_button, _gifts_button, _store_button, _ranks_button, _live_button]:
		b.use_plate()
	_offline_badge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_offline_badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_offline_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_offline_badge.offset_bottom = -NAV_HEIGHT - HudTheme.px(36.0)
	_hud_root.add_child(_offline_badge)
	_session.connection_changed.connect(_offline_badge.set_online)
	# The countdown sits a row above the offline badge, so both can show.
	_era_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_era_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_era_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_era_banner.offset_bottom = -NAV_HEIGHT - HudTheme.px(84.0)
	_era_banner.pressed.connect(func() -> void:
		if EraModel.era_of(_session.era) == "modern":
			_era_jump.open(_session.state)
		else:
			_era_notice.open(_session.era, _clock.now_ms(Time.get_ticks_msec())))
	_hud_root.add_child(_era_banner)
	_era_seen = EraSeen.load_seen()
	_era_welcomed = EraSeen.load_seen("welcomed")

## The player's marches float under the top bar.
func _place_march_tokens() -> void:
	if _top_box == null:
		return
	_march_tokens.offset_top = _top_box.get_global_rect().end.y + TOAST_GAP

## Where a march of the player's is now, on the map.
func _look_at_march(id: String) -> void:
	for m: Dictionary in _own_marches() + (_map.snapshot.get("marches", []) as Array):
		if MarchesModel.own_id(m) == id:
			if not m.has("to"):
				m = m.merged({"to": m["target"]})
			var at := MarchesModel.position(m, _clock.now_ms(Time.get_ticks_msec()))
			_select_tile(Vector2i(-1, -1))
			_look_at_tile(Vector2i(int(at["x"]), int(at["y"])), false)

## The player's marches: the camp's own, their soldiers building for the alliance (who know from it when they will be done) and the
## expedition.
func _own_marches() -> Array:
	var now := _clock.now_ms(Time.get_ticks_msec())
	return MarchesModel.own(_session.state, AllianceBuildingsModel.work_marches(_session.alliance), now)

## Whether the sheet of a tile is so tall that it reaches the marches' tokens: they step aside for it.
func _tile_panel_over_tokens() -> bool:
	return _tile_panel.visible and _tile_panel.get_global_rect().position.y < _march_tokens.global_position.y + _march_tokens.height()

## How many marches are out, how many may be, and how many of the rare march speed-ups are in the bag.
func _march_limits() -> Dictionary:
	if _session.state.is_empty():
		return {}
	return {"out": MarchModel.out_now(_session.state), "max": MarchModel.places(int(_session.levels.get("hq", 1))), "items": ItemModel.march_items(_session.state)}

## The columns the server's map does not send: the player's guards and workers, and the workers of the other members.
func _off_map_marches(own: Array) -> Array:
	var out: Array = []
	for m: Dictionary in own:
		if MarchesModel.off_the_map(m):
			out.append(m.merged({"to": m["target"], "mine": true}, true))
	for m: Dictionary in AllianceBuildingsModel.work_marches(_session.alliance):
		if not m["mine"]:
			out.append(m)
	return out

## The player's name in the top bar and in Settings (PlayerNameModel.display).
func _show_account() -> void:
	_top.chip.set_tag(PlayerNameModel.display(_session.account))
	_settings.set_account(_session.account)

func _on_name_submitted(player_name: String) -> void:
	_name_dialog.set_busy(true)
	var r := await _session.rename(player_name)
	_name_dialog.set_busy(false)
	if r["ok"]:
		_name_dialog.close()
	elif r["reason"] != "busy":
		_name_dialog.show_error(PlayerNameModel.error_text(r["reason"], r["nameChangeAt"], _session.clock.now_ms(_session.ticks.call())))

## The player picked a language in Settings: it is kept on this device for the next launch, then applied.
func _on_language_chosen(lang: String) -> void:
	LanguageSetting.save_locale(lang)
	_apply_language(lang)

func _apply_language(lang: String) -> void:
	TranslationServer.set_locale(lang)
	# The launch screen is freed once the base is up.
	if _launch_layer != null:
		_onboarding.refresh()
	_name_dialog.refresh()
	_offline_badge.refresh()
	_era_notice.close()
	_era_jump.close()
	_bottom.refresh_language()
	_guide.refresh_language()
	_talk.close()
	_bottom.set_screen(_screen)
	_settings.set_language(lang)
	_reports_screen.refresh()
	_alliance_screen.refresh()
	_heroes_screen.refresh()
	_missions_screen.refresh()
	_story_screen.refresh()
	_story_button.set_label(Loc.t("nav.story"))
	_story_button.place_dot(lang)
	_store_screen.refresh()
	_gifts_screen.refresh()
	_gifts_button.set_label(Loc.t("gifts.title"))
	_gifts_button.place_dot(lang)
	_speed_sheet.refresh()
	_neighbours_sheet.refresh()
	_live_screen.refresh()
	_live_button.set_label(Loc.t("livePage.open"))
	_live_button.place_dot(lang)
	_sweep_sheet.refresh()
	_ranks_screen.refresh()
	_ranks_button.set_label(Loc.t("ranks.title"))
	_bag_screen.refresh()
	_store_button.set_label(Loc.t("live.tab.store"))
	_place_buttons()
	_paper.refresh()
	_tile_panel.refresh()
	_find_sheet.refresh()
	_map_tools.refresh_language()
	_march_sheet.refresh_language()
	_march_tokens.refresh()
	_update_dots()
	_refresh_status()
	_update_coords()
	# The language changes the HUD's height (button and counter texts), so the base is fitted again.
	_refit.call_deferred()

func _on_camera_moved() -> void:
	_map.set_view_zoom(_camera.view_zoom)
	_update_map_view()

## Tells the map what the camera shows, so it dresses the chunks round it.
func _update_map_view() -> void:
	_map.set_view(_map_view_rect(), _camera.view_zoom)

func _map_view_rect() -> Rect2:
	var top_left := _camera.world_at(Vector2.ZERO)
	return Rect2(top_left, _camera.world_at(get_viewport().get_visible_rect().size) - top_left)

## Opens the Find sheet over the map, searching outward from the tile the camera looks at.
func _open_find() -> void:
	if _screen != "map" or not _loaded:
		return
	_select_tile(Vector2i(-1, -1))
	var t := Iso.world_to_tile(_camera.position)
	_find_sheet.open(_map.snapshot, Vector2i(int(floor(t.x)), int(floor(t.y))), _session.state)
	_update_coords()

## The phone's keyboard covers the bottom of the screen and Godot does not move the view for it: a sheet with a field to type in rises above it.
func _lift_over_keyboard(sheet: Control) -> void:
	var rest := _tile_panel.offset_bottom
	# The web's display server has no virtual keyboard (and warns on every call).
	var keyboard := DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0
	var window_h := DisplayServer.window_get_size().y
	var lift := 0.0
	if keyboard > 0 and window_h > 0:
		lift = maxf(0.0, keyboard * get_viewport().get_visible_rect().size.y / window_h + rest)
	sheet.offset_bottom = rest - lift

func _close_find() -> void:
	_find_sheet.close()
	_update_coords()

## The question before the camp or an expedition goes somewhere.
func _ask_to_move(what: String, tile: Vector2i) -> void:
	_tile_panel.visible = false
	_move_sheet.open(what, {"tile": tile, "land": LandLook.at(tile.x, tile.y), "sheltered": _alliance_ground().has(tile)}, {
		"state": _session.state, "resources": _amounts_now(), "hq": int(_session.levels.get("hq", 1)), "home": _session.background, "at": _map.own_base_tile(),
		"rest": LandModel.rest_left(_session.account.get("landMovedAt"), _clock.now_ms(Time.get_ticks_msec())),
	})

## The tiles of the player's alliance's ground.
func _alliance_ground() -> Array:
	return AllianceBuildingsModel.territory_tiles(_session.alliance.get("territory")) if _session.alliance is Dictionary else []

## The player chose to leave from the farther of camp and tents, for the tile shown.
var _other_front := false

## Where fighters leave from for the shown target, and what the tile card offers about moving.
func _update_ground(now: float) -> void:
	var tile := _tile_panel.tile()
	var e := ExpeditionModel.of(_session.state)
	var own := _map.own_base_tile()
	var two := ExpeditionModel.tile(e, now).x >= 0 and ExpeditionModel.fighters(e) > 0
	_session.from_tents = two and ExpeditionModel.leaves_from_tents(e, now, own, tile) != _other_front
	_tile_panel.two_fronts = two
	_tile_panel.from_tents = _session.from_tents
	var free := _tile_panel.sight.is_empty() and MapMath.base_site_ok(_map.terrain_seed, _map.size, tile.x, tile.y, _map.snapshot.get("zones", []), _map.flags())
	var has_ground: bool = _session.alliance is Dictionary and _session.alliance.get("hq") is Dictionary
	var abroad := own.x >= 0 and LandLook.at(own.x, own.y) != _session.background
	# The server says whether the camp loses anything (a camp from before the map had three lands does not until it moves).
	var loses := bool(_session.state.get("abroad", false))
	var on_ours := _alliance_ground().has(own)
	# Worked out when the tile or what stands on the map changes, not every frame.
	if tile != _hq_fits_at or not is_same(_hq_fits_for, _map.places()):
		_hq_fits_at = tile
		_hq_fits_for = _map.places()
		_hq_fits = MapGround.fits(AllianceBuildingsModel.hq_ground(tile), _hq_fits_for, int(Balance.data()["allianceBuildClearance"]), true)
	_tile_panel.ground = {"can_move": free, "hq_fits": _hq_fits, "can_pitch": e.is_empty(), "to_alliance": has_ground and not on_ours, "abroad": abroad and (loses or on_ours), "sheltered": not loses}

var _hq_fits := true
var _hq_fits_at := Vector2i(-1, -1)
var _hq_fits_for: Array = []

## The tile marches leave from now: the tents', or the camp's.
func _front_tile() -> Vector2i:
	return ExpeditionModel.tile(ExpeditionModel.of(_session.state), _clock.now_ms(Time.get_ticks_msec())) if _session.from_tents else _map.own_base_tile()

## Fighters leave to pitch their tents at `tile`.
func _send_expedition(tile: Vector2i, troops: Dictionary) -> void:
	var verdict: Dictionary = await _session.send_expedition(tile, troops)
	if not verdict["ok"]:
		_move_sheet.show_refusal(_said(verdict))
		return
	GameSound.play("march")
	_move_sheet.close()
	_select_tile(Vector2i(-1, -1))
	_news.say(Loc.t("world.sent", {"region": Country.name_of(_map.region_at_tile(tile.x, tile.y))}))

func _call_expedition_home() -> void:
	var verdict: Dictionary = await _session.call_expedition_home()
	if not verdict["ok"]:
		_tile_panel.show_notice(_said(verdict))
		return
	_select_tile(Vector2i(-1, -1))
	_news.say(Loc.t("world.called"))

static func _said(verdict: Dictionary) -> String:
	return "unreachable" if String(verdict["reason"]) in ["error", ""] else String(verdict["reason"])

## The whole camp goes to `tile`, or onto its alliance's ground; the camera goes with it.
func _move_camp(tile: Vector2i, to_alliance: bool) -> void:
	var verdict: Dictionary = await _session.move_camp(tile, to_alliance)
	if not verdict["ok"]:
		_move_sheet.show_refusal(_said(verdict))
		return
	GameSound.play("march")
	_move_sheet.close()
	_select_tile(Vector2i(-1, -1))
	var reply: Dictionary = await _api.get_json("/v1/map")
	if reply["ok"] and reply["data"] is Dictionary:
		await _map.apply_snapshot(reply["data"])
		_minimap_ms = -100000
	var own := _map.own_base_tile()
	if own.x >= 0:
		_look_at_tile(own, false)
		_news.say(Loc.t("world.landed", {"region": Country.name_of(_map.region_at_tile(own.x, own.y)), "land": LandLook.title(LandLook.at(own.x, own.y))}))
	_session.refresh()
	_session.refresh_alliance()

## Moves the camera to a tile; `select` also selects it (its sheet opens) and closes the Find sheet.
func _look_at_tile(tile: Vector2i, select: bool) -> void:
	if not _loaded:
		return
	if _flight != null:
		_flight.kill()
	if WarMap.share(_camera.view_zoom) > 0.0:
		_camera.view_zoom = GO_NEAR_ZOOM
	_camera.focus_world(Iso.tile_to_world(tile.x + 0.5, tile.y + 0.5))
	if select:
		_find_sheet.close()
		_select_tile(tile)
	_update_map_tools()
	_update_coords()

## The sheet that just opened may lie over the very tile it is about: once it has its height, the map slides until the tile shows in the
## middle of what is left of it.
func _uncover_tile() -> void:
	_uncover -= 1
	if _uncover > 0 or not _tile_panel.visible:
		return
	var tile := _tile_panel.tile()
	var on_screen := _map.get_global_transform_with_canvas() * Iso.tile_to_world(tile.x + 0.5, tile.y + 0.5)
	var top := _top_box.get_global_rect().end.y
	var bottom := _tile_panel.get_global_rect().position.y
	if on_screen.y > top + HudTheme.px(50) and on_screen.y < bottom - HudTheme.px(34):
		return
	var step := _camera.world_at(on_screen) - _camera.world_at(Vector2(on_screen.x, (top + bottom) * 0.5))
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_method(_camera.focus_world, _camera.position, _camera.position + step, 0.25)

## The zoom a tap on the chart lands at, and the one that shows the country.
const GO_NEAR_ZOOM := 0.62
const COUNTRY_ZOOM := 0.055
var _flight: Tween

## Moves and zooms the camera together, slowing down as it arrives.
func _fly_to(world: Vector2, view_zoom: float) -> void:
	if _flight != null:
		_flight.kill()
	var from := _camera.position
	var zoom_from := _camera.view_zoom
	_flight = create_tween()
	_flight.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_flight.tween_method(func(f: float) -> void:
		# Zoom changes by an even factor; the place moves with it, so the target grows straight out of the chart.
		var z := zoom_from * pow(view_zoom / zoom_from, f)
		var share := f if is_equal_approx(view_zoom, zoom_from) else (1.0 / z - 1.0 / zoom_from) / (1.0 / view_zoom - 1.0 / zoom_from)
		_camera.view_zoom = z
		_camera.focus_world(from.lerp(world, share)), 0.0, 1.0, 0.55)

## The country button: out to the chart, or back to the land.
func _toggle_country() -> void:
	if WarMap.is_far(_camera.view_zoom):
		var own := _map.own_base_tile()
		_fly_to(Iso.tile_to_world(own.x + 1.0, own.y + 1.0) if own.x >= 0 else _camera.position, MapCamera.START_VIEW_ZOOM)
	else:
		_fly_to(_camera.position.lerp(Iso.tile_to_world(_map.size * 0.5, _map.size * 0.5), 0.25), COUNTRY_ZOOM)

func _go_home() -> void:
	var own := _map.own_base_tile()
	if own.x >= 0:
		_close_find()
		_look_at_tile(own, false)

## The minimap's view outline and the base arrow follow the camera; the corner hides under a sheet.
func _update_map_tools() -> void:
	var on := _loaded and _screen == "map" and not _tile_panel.visible and not _find_sheet.visible and not _neighbours_sheet.visible and not _move_sheet.visible and not _march_sheet.is_open()
	_map_tools.visible = on and _spot_building == ""
	if not on or _top_box == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var top := _top_box.get_global_rect().end.y
	var band := Rect2(0.0, top, vp.x, vp.y - NAV_HEIGHT - top)
	var corners: Array = []
	for p: Vector2 in [band.position, Vector2(band.end.x, band.position.y), band.end, Vector2(band.position.x, band.end.y)]:
		corners.append(Iso.world_to_tile(_camera.world_at(p)))
	_map_tools.minimap.set_view(corners)
	var own := _map.own_base_tile()
	if own.x < 0:
		_map_tools.clear_arrow()
		return
	var world := Iso.tile_to_world(own.x + 1.0, own.y + 1.0)
	var screen := _map.get_global_transform_with_canvas() * world
	var here := Iso.world_to_tile(_camera.position)
	# The march's own measure (rules tileDistance), as the Phaser arrow showed it.
	var tiles := roundi(Vector2(own).distance_to(here))
	# The arrow stays above the corner where the place's name stands.
	_map_tools.set_arrow(screen, band.grow_individual(0.0, 0.0, 0.0, -_coords.size.y - HudTheme.px(8)), tiles)

func _update_coords() -> void:
	var t := Iso.world_to_tile(_camera.position)
	_coords.text = Loc.t("map.coords", {"x": clampi(int(floor(t.x)), 0, maxi(_map.size - 1, 0)), "y": clampi(int(floor(t.y)), 0, maxi(_map.size - 1, 0))})
	var where := Country.name_of(_map.region_at_tile(clampi(int(t.x), 0, maxi(_map.size - 1, 0)), clampi(int(t.y), 0, maxi(_map.size - 1, 0)))) if _loaded else ""
	if where != "":
		_coords.text = "%s\n%s" % [where, _coords.text]
	_coords.visible = _loaded and _screen == "map" and _spot_building == "" and not _tile_panel.visible and not _find_sheet.visible and not _neighbours_sheet.visible and not _move_sheet.visible
	_update_map_tools()

func _process(_delta: float) -> void:
	if _session.resources.is_empty() or not _clock.is_synced():
		return
	_session.tick()
	var now := _clock.now_ms(Time.get_ticks_msec())
	if _loaded and _screen == "base" and not _base.opening:
		_notices.ask_when_useful(_session.upgrades(), now)
	if _base.opening:
		var levels: Dictionary = _session.levels
		_base.opening_target = GuideModel.target(_session.guide, levels)
		_base.opening_mode = "train" if GuideModel.stage(_session.guide) == "train" else "upgrade"
		_base.view.named = [_base.opening_target]
		_base.panel.training.fixed_count = maxi(1, GuideModel.RECRUITS - GuideModel.infantry_coming(_session.state))
	else:
		_base.view.named = null
		_base.panel.training.fixed_count = 0
	_base.story = "" if _talk.is_open() else StoryTalk.state_of(_session.state, _session.background, _chapters_told)
	_update_sound(now)
	var amounts := ResourceDisplay.amounts(_session.resources, _session.levels, _session.last_updated, now, _session.liberations)
	_top.set_resources(HudModel.chips(amounts, int(_session.levels["hq"])))
	_top.chip.set_values(int(_session.levels["hq"]), HudModel.power(_session.state.get("troops", {})))
	_settings.set_player(int(_session.levels["hq"]), HudModel.power(_session.state.get("troops", {})))
	_era_banner.show_for(_session.era, now)
	_era_sky.show_for(_session.era, now)
	var busy := _talk.is_open() or _battle.is_open() or _finale.is_open() or _reward_popup.is_open() or _paper.is_open()
	_sweep_sheet.tick(now, amounts)
	_base.tale = TaleModel.who(_session.tale)
	if _finale_seen == "" and not busy and AlbumModel.finished(_session.state, _session.background):
		_finale_seen = "1"
		EraSeen.save_seen("1", "finale")
		_finale.open(_session.state)
	if _live_screen.is_visible_in_tree():
		_live_screen.tick(now)
	if _gifts_screen.is_visible_in_tree():
		_gifts_screen.tick(now)
	if _gifts_button.visible != (_screen == "base" and not _base.opening and not _base.dock.visible and not _session.gifts.is_empty()):
		_show_home_buttons()
	_update_news(now, busy)
	if _neighbours_sheet.visible:
		_neighbours_sheet.update_view(_map.snapshot, _map.own_base_tile(), _session.state, now, _neighbours_sheet.get_parent_control().size.y + _neighbours_sheet.offset_bottom - _top_box.get_global_rect().end.y - HudTheme.px(8))
	if EraNoticeModel.should_auto_open(_session.era, now, _era_seen) and not _era_notice.visible:
		_era_seen = EraNoticeModel.seen_key(_session.era)
		EraSeen.save_seen(_era_seen)
		_era_notice.open(_session.era, now)
	if EraModel.redraw_needed(_drawn_era, Loc.era_id):
		set_process(false)
		_reload_for_era()
		return
	if EraNoticeModel.should_welcome(_session.era, _era_welcomed) and not _era_notice.visible and not _era_jump.visible and not _era_transform.busy():
		_era_welcomed = EraNoticeModel.seen_key(_session.era)
		EraSeen.save_seen(_era_welcomed, "welcomed")
		_era_jump.open(_session.state)
	# A help request can run out with nothing arriving, so the dots are looked at each frame (a tab ignores what it already shows).
	_update_dots()
	if _alliance_screen.is_visible_in_tree():
		_alliance_screen.tick(now, _map.snapshot.get("rallies", []))
	if _heroes_screen.is_visible_in_tree():
		_heroes_screen.tick(amounts)
	if _missions_screen.is_visible_in_tree():
		_missions_screen.tick(now)
	if _resource_sheet.visible:
		_resource_sheet.show_model(ResourceSheetModel.build(_resource_sheet.resource_id, amounts, _session.levels, _session.liberations, now))
	if _tile_panel.visible and not _map.snapshot.is_empty():
		var tile := _tile_panel.tile()
		_tile_panel.sight = _map.sight_at(tile.x, tile.y)
		_tile_panel.flags = _map.flags()
		_update_ground(now)
		_tile_panel.region = Country.place_of(_map.region_at_tile(tile.x, tile.y))
		_tile_panel.region_line = MapLifeModel.region_line(_map.snapshot["liberations"], _map.region_at_tile(tile.x, tile.y), now)
		_tile_panel.update_view(_map.snapshot, _map.terrain_at_tile(tile.x, tile.y), String(_session.alliance["name"]) if _session.alliance is Dictionary else "", String(_session.alliance["myRank"]) if _session.alliance is Dictionary else "", now, _session.state.get("marches", []), _session.state)
	if _uncover > 0:
		_uncover_tile()
	if _find_sheet.visible:
		_lift_over_keyboard(_find_sheet)
	if _move_sheet.visible and _move_sheet.mode == "tents":
		_lift_over_keyboard(_move_sheet)
	if _screen == "map" and _loaded:
		# A few times a second: it goes through every village.
		if Time.get_ticks_msec() - _helped_ms > 200:
			_helped_ms = Time.get_ticks_msec()
			_map.set_helped_villages(VillageModel.helped_ids(_map.snapshot, _session.state))
		var own_marches := _own_marches()
		_map.markers().set_own(own_marches)
		_map.markers().set_extra(_off_map_marches(own_marches))
		_map.markers().tick(now, _camera.view_zoom, _map_view_rect())
		# The same evening falls over the map as over the camp, a little lighter so the roads are still read.
		var light := CampDay.light(now)
		_map.life().tick(now, _map_view_rect(), _camera.view_zoom, light["night"])
		_map.tick_fortresses(now, _map_view_rect(), _camera.view_zoom)
		_map.set_light(MapDay.tint(light, WarMap.share(_camera.view_zoom)))
		_map.ground_layer().set_mist(MapDay.mist(CampDay.phase(now)))
		_map.sky().tick(now, _map_view_rect(), light["night"], _camera.view_zoom)
		_map.war_map().tick(now, _map_view_rect(), _camera.view_zoom)
		_map.set_own_look(MapArt.look_of(int(_session.levels.get("hq", 1))))
		_map_tools.set_far(WarMap.is_far(_camera.view_zoom))
		_map.lights().tick(now, _map_view_rect(), light["night"] * (1.0 - WarMap.share(_camera.view_zoom)))
		# The minimap takes the snapshot once a second: its dots follow the map, its regions rebake only on a liberation.
		if Time.get_ticks_msec() - _minimap_ms > 1000:
			_minimap_ms = Time.get_ticks_msec()
			_map_tools.minimap.set_snapshot(_map.snapshot, now, _map.region_grid(), _map.land_picture())
			_find_sheet.set_snapshot(_map.snapshot)
		_march_tokens.update_view(own_marches, now, _march_sheet.is_open() or _neighbours_sheet.visible or _move_sheet.visible or _find_sheet.visible or _spot_building != "" or _tile_panel_over_tokens(), _march_limits())
		_map.markers().chosen = _march_tokens.open_card()
	else:
		_march_tokens.visible = false
	var askable := ["upgrade", "upgrade2", "training"].filter(func(kind: String) -> bool: return HelpModel.can_ask(_session.alliance, _session.help, kind, now))
	_top.set_signs(SignModel.signs(_session.state, _session.levels, now, askable))
	if _screen == "base":
		_base.update(now, amounts)

## What the messenger carries now, and what waits for the player in the camp.
func _update_news(now: int, busy: bool) -> void:
	var free := not busy and _loaded and not _base.opening and _screen in ["base", "map"] and not (_base.card_layer.visible or _base.dock.visible or _speed_sheet.is_open() \
			or _march_sheet.is_open() or _name_dialog.visible or _sweep_sheet.is_open() or _find_sheet.visible or _neighbours_sheet.visible or _tile_panel.visible or _move_sheet.visible or _news.sheet.is_open())
	_news.tick(now, free, _session.state, _map.snapshot.get("liberations", []) if _loaded else [], {
		"sweep": _session.sweep, "raid": _session.raid, "call": _call_near(now), "tale": _base.tale, "story": _base.story != "",
	})
	_base.letters = 1 if _reports_unseen else 0
	_base.recruits = _news.recruits
	if _tile_panel.visible or _loaded:
		var key := "%s|%s|%s" % [_session.state.get("heroes"), _session.state.get("marches"), _session.background]
		if key != _worth_key:
			_worth_key = key
			_worth = DangerModel.strength(_session.state, _session.background)
		_tile_panel.home = _session.field_state().get("troops", {})
		_tile_panel.worth = _worth
		_map.set_strength(_tile_panel.home, _worth)

## The neighbour whose call the player hears now, or {}: near their camp, with no column of theirs already on it.
func _call_near(now: int) -> Dictionary:
	if not _loaded:
		return {}
	var call := NeighbourModel.nearest_call(_map.snapshot, _map.own_base_tile(), now)
	if call.is_empty() or (_session.state.get("marches", []) as Array).any(func(m: Dictionary) -> bool: return m.get("target") is Dictionary and String(m["target"].get("npcId", "")) == String(call["npc"]["id"])):
		return {}
	return call

## A tapped piece of news goes to what it is about.
func _on_news(n: Dictionary) -> void:
	match String(n["go"]):
		"sweep":
			_open_sweep()
		"tile":
			if (n["data"] as Vector2i).x >= 0:
				_show_screen("map")
				_look_at_tile(n["data"], true)
		"report":
			_watch_or_open(String(n["data"]))
		"tale":
			_tell_tale()
		"story":
			_tell_story()
		"barracks":
			_go_to_building("barracks", "train")

## Something that waits in the camp was tapped (CampMarks).
func _on_camp_mark(what: String) -> void:
	match what:
		"letter":
			_show_screen("reports")
		"recruits":
			_news.greet_recruits()
			_go_to_building("barracks", "train")
		"care":
			_go_to_building("infirmary", "heal")
		_:
			_open_resource_sheet(what.trim_prefix("pile:"))

## A sign under the top bar: work under way opens its speed-ups (or asks the alliance first), idle hands open the work there is.
func _on_sign(id: String, state: String) -> void:
	if _base.opening or _session.state.is_empty():
		return
	if state == "help":
		_ask_help(id)
	elif state == "locked":
		_go_to_building("hq" if id == "upgrade2" else "barracks")
	elif id == "march":
		await _show_screen("map")
		if state == "idle":
			_open_find()
	elif state == "busy":
		_speed_sheet.open(id)
	elif id == "training":
		_go_to_building("barracks", "train")
	else:
		var next := AdviceModel.next_upgrade(_session.levels, _amounts_now(), _session.upgrades())
		if next != "":
			_go_to_building(next)

## Sends what the lookouts advise at once; when they are not sure of it, the sheet opens instead so the player decides.
func _quick_march(npc: Dictionary) -> void:
	_tile_panel.sending = true
	var id := String(npc["id"])
	var best := await _session.scout_best(int(npc["level"]), id)
	var sure: bool = not best.is_empty() and int(best["needed"]) <= KindModel.count(_session.field_state().get("troops", {}))
	var verdict := {"ok": false, "reason": ""}
	if sure:
		verdict = await _session.march(id, best["troops"], best["heroes"], String(best["tactic"]))
	_tile_panel.sending = false
	if verdict["ok"]:
		GameSound.play("march")
		_news.greet_recruits()
		_news.say(Loc.t("danger.gone"))
		_select_tile(Vector2i(-1, -1))
	elif _screen == "map":
		_open_march_sheet(npc)

## The nearest village, on the map: what the academy teaches comes from them.
func _show_a_village() -> void:
	_base.deselect()
	_show_screen("map")
	var from := _map.own_base_tile()
	var best := Vector2i(-1, -1)
	for v: Dictionary in VillageModel.villages(_map.snapshot):
		var at := Vector2i(int(v["x"]), int(v["y"]))
		if best.x < 0 or Vector2(at - from).length() < Vector2(best - from).length():
			best = at
	if best.x >= 0:
		_look_at_tile(best, true)

## "Go" on a mission or a story goal (GoalModel.where).
func _go_to(where: Dictionary) -> void:
	match String(where.get("to", "")):
		"building":
			var building := String(where["building"])
			if building == "":
				building = AdviceModel.next_upgrade(_session.levels, _amounts_now(), _session.upgrades())
			_go_to_building(building if building != "" else "hq", String(where.get("mode", "upgrade")))
		"village":
			_show_a_village()
		"targets":
			await _show_screen("map")
			_open_find()
		"map":
			_show_screen("map")
		"heroes", "alliance", "story":
			_show_screen(String(where["to"]))

## The server's era changed the look: the camp fades into the "new era" card when a first-era screen was showing, then the scene is
## rebuilt in the new era's kit (the new scene lifts the card and builds the town up, see `_play_era_reveal`).
func _reload_for_era() -> void:
	var displayed := _loaded and _base.is_built()
	if EraTransformModel.plays_out(_drawn_era, Loc.era_id, displayed):
		await _era_transform.play_out(get_viewport().get_texture().get_image())
	if Loc.era_id == "modern":
		EraSeen.save_seen("1", "transform_in")
	# The kit's boxes are handed out as the screens are built, so a new era's look takes a fresh scene.
	EraSeen.save_seen(Loc.era_id, "drawn")
	HudTheme.use_era(Loc.era_id)
	CampArt.use_era(Loc.era_id)
	get_tree().reload_current_scene.call_deferred()

## The first scene after the jump: the dark card lifts and the walled town rises building by building.
func _play_era_reveal() -> void:
	if not EraTransformModel.plays_in(EraSeen.load_seen("transform_in"), Loc.era_id):
		return
	EraSeen.save_seen("", "transform_in")
	_era_transform.play_in()
	await _base.view.play_build_in(EraTransformModel.BUILD_S)

## Registers this device for push notifications when the build has the native plugin (PushRegistration); the token is sent again
## whenever Firebase hands out a new one.
func _setup_push() -> void:
	var plugin := PushRegistration.plugin()
	if plugin == null:
		return
	var locale := TranslationServer.get_locale().substr(0, 2)
	_session.register_push(str(plugin.call("get_token")), locale)
	if plugin.has_signal("token_changed"):
		plugin.connect("token_changed", func(token: String) -> void: _session.register_push(token, TranslationServer.get_locale().substr(0, 2)))

## The first-launch screen: Play as a guest, or go on with Google. `notice` is said over the buttons. Returns true when the start goes on
## (the account exists or is about to, and is this device's), false when the scene is restarting on another account.
func _onboard(notice := "") -> bool:
	_prepare_google()
	var screen := _open_launch()
	screen.open(_google.available(), notice)
	var on_guest := func() -> void: _onboard_event.emit("guest", "")
	var on_google := func() -> void:
		screen.set_busy()
		_google.sign_in()
	var on_token := func(id_token: String) -> void: _onboard_event.emit("token", id_token)
	var on_failed := func(cancelled: bool, code: String) -> void: _onboard_event.emit("failed", "cancelled" if cancelled else code)
	var wired := {screen.guest_pressed: on_guest, screen.google_pressed: on_google, screen.language_selected: _on_language_chosen,
		_google.id_token_received: on_token, _google.failed: on_failed}
	for s: Signal in wired:
		s.connect(wired[s])
	var proceed := true
	while true:
		var event: Array = await _onboard_event
		if event[0] == "failed":
			if event[1] == "cancelled":
				screen.cancelled()
			else:
				screen.show_error(String(event[1]))
			continue
		var token := String(event[1])
		# A Google account that has a camp goes straight to it; everyone else chooses their land, and may come back from that.
		if event[0] == "guest" or await _is_new_google(token):
			var land: Variant = await _choose_land()
			if land == null:
				screen.open(_google.available())
				continue
			_new_land = land
		if event[0] == "guest":
			break
		# The guest account is made first, then linked (the server loads the Google account's own base if it has one).
		var linked := await SignInFlow.new(_api, _session, func(attempt: int) -> void:
			screen.show_trouble(_api.last_failure)
			await _wait_to_retry(attempt)).run(token, _new_land)
		if not linked["ok"]:
			screen.clear_trouble()
			screen.show_error("server:" + String(linked.get("reason", "")))
			continue
		proceed = not linked["switched"]
		break
	for s: Signal in wired:
		s.disconnect(wired[s])
	# The choice is made: the screen stays (now with its bar) until the base is ready.
	screen.show_loading()
	if not proceed:
		get_tree().reload_current_scene.call_deferred()
		return false
	_play_movie_once()
	return true

## Whether the server says this Google account has no camp yet. An older server cannot say, and then nothing is asked.
func _is_new_google(id_token: String) -> bool:
	var reply := await _api.post_json("/v1/auth/google/check", {"idToken": id_token})
	return reply["ok"] and reply["data"] is Dictionary and reply["data"].get("known") == false

## The land a new player chose to start in, "" when there was no choice to make.
var _new_land := ""
## The choice of lands while it is on the screen.
var _land_choice: LandChoice

## With more than one land open, a new player chooses their revolution; else nothing is asked ("" comes back). Null: they went back.
func _choose_land() -> Variant:
	# The tap is answered at once: the bar, and in its place why the server cannot be reached while it is asked again.
	_onboarding.show_loading()
	_onboarding.set_stage("server")
	var reply: Dictionary = await _retry_start(_api.get_json.bind("/v1/lands"))
	var lands := LandChoice.open_lands(reply["data"]) if reply["ok"] else []
	if lands.size() < 2:
		return ""
	_land_choice = LandChoice.new()
	_land_choice.theme = HudTheme.build()
	_launch_layer.add_child(_land_choice)
	_land_choice.open(lands)
	var land: Variant = await _land_choice.answered
	_land_choice.queue_free()
	_land_choice = null
	return land

## A new player's first start: the opening movie plays over the launch screen while the account and the camp load under it. Once per
## device (EraSeen "cinematic"), skippable. `_start` waits for it before dissolving the launch screen.
func _play_movie_once() -> void:
	# The film tells the first country's story.
	if _new_land not in ["", LandLook.FIRST]:
		return
	if EraSeen.load_seen("cinematic") != "" or _movie_layer != null:
		return
	EraSeen.save_seen("1", "cinematic")
	_start_movie()

## Settings "Watch the opening again": the same movie over whatever is on screen, whenever the player asks. It leaves the once-per-device
## flag alone and nothing waits for it.
func _replay_movie() -> void:
	if _movie_layer == null:
		_start_movie()

func _start_movie() -> void:
	GameSound.scene({}, "")
	_movie_layer = CanvasLayer.new()
	_movie_layer.layer = 110
	add_child(_movie_layer)
	_movie = CinematicScene.new()
	_movie.theme = HudTheme.build()
	_movie_layer.add_child(_movie)
	_movie.finished.connect(_end_movie)
	_movie.open()

func _end_movie() -> void:
	if _movie_layer == null:
		return
	_movie_layer.queue_free()
	_movie_layer = null
	_movie = null
	_movie_done.emit()

## The launch screen: the one start.gd put up, or a new one (after a restart, or when this scene is opened by itself).
func _open_launch() -> OnboardingScreen:
	if _launch_layer == null:
		_launch_layer = OnboardingScreen.waiting(get_tree())
		if _launch_layer == null:
			_launch_layer = OnboardingScreen.make_layer()
			add_child(_launch_layer)
		_onboarding = OnboardingScreen.of_layer(_launch_layer)
		_onboarding.retry_pressed.connect(func() -> void: _try_now = true)
		_onboarding.refresh()
	return _onboarding

## Takes the launch screen away at once.
func _close_launch() -> void:
	if _launch_layer == null:
		return
	_onboarding.close()
	_launch_layer.queue_free()
	_launch_layer = null

## Fades the launch screen into the base under it, then frees it.
func _dissolve_launch() -> void:
	if _launch_layer == null:
		return
	await _onboarding.dissolve()
	_close_launch()

## The Google plugin is added and set up once, whether the onboarding screen or Settings needs it first.
func _prepare_google() -> void:
	if _google_ready:
		return
	_google_ready = true
	add_child(_google)
	_google.setup()

func _setup_google() -> void:
	_prepare_google()
	_settings.set_google_available(_google.available(), _google.why_unavailable() if OS.is_debug_build() else "")
	_settings.link_pressed.connect(func() -> void:
		_settings.set_link_busy()
		_google.sign_in())
	_google.failed.connect(func(cancelled: bool, code: String) -> void:
		if cancelled:
			_settings.refresh()
		else:
			_settings.show_link_error(code))
	_google.id_token_received.connect(_on_google_token)
	_settings.sign_out_confirmed.connect(_on_sign_out)
	_settings.delete_confirmed.connect(_on_delete_account)

func _on_sign_out() -> void:
	if await _session.sign_out():
		_google.sign_out()
		get_tree().reload_current_scene.call_deferred()

## The account is deleted on the server first; only then does this phone forget it and start as a new player.
func _on_delete_account() -> void:
	if await _session.delete_account():
		_google.sign_out()
		get_tree().reload_current_scene.call_deferred()
	else:
		_settings.account_sheet().show_delete_failed()

func _on_google_token(id_token: String) -> void:
	var r := await _session.link_google(id_token)
	if not r["ok"]:
		push_error("[GoogleSignIn] server refused the sign-in: " + String(r.get("reason", "")))
		_settings.show_link_error("server:" + String(r.get("reason", "")))
	elif r["switched"]:
		# This Google account already had a base: start over on it.
		get_tree().reload_current_scene.call_deferred()

func _setup_billing() -> void:
	if _billing.get_parent() != null:
		return
	add_child(_billing)
	_billing.setup(_api)
	# A granted purchase changes the wallet (tokens, resources) or the pass; the server's reply is the new truth.
	_billing.redeemed.connect(func(outcome: int, _sku: String, _data: Variant) -> void:
		if outcome == PurchaseFlow.Outcome.GRANTED:
			_session.load_wallet()
			_session.refresh())
