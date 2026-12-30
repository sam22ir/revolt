class_name BaseView
extends Node2D
## The base screen's picture: the camp (CampPicture), and over it each building's name and level, a
## progress bar while it is upgrading, and an outline on the selected one. A tap lands on a building's outline; a tap on empty
## ground deselects. One finger pans, two pinch, the wheel zooms (CampGestures). It lives in its own CanvasLayer (`layer`), which
## `apply_fit` and the gestures move, so the map camera is left alone.

signal building_tapped(id: String)
## A loot pile of the guided opening tapped in the live camp (its 3D pick), by item.
signal loot_tapped(item: String)
signal ground_tapped
## Something that waits in the camp was tapped (CampMarks.hit): "letter", "recruits", "care", "radio" or "pile:<resource>".
signal mark_tapped(what: String)
## One of the camp's people was tapped while they had news of the story (CampPeople, the summary's `story`).
signal story_tapped
## One of them was tapped while they wait with a camp story (the summary's `tale`).
signal tale_tapped

## Depths: painting, then outlines and bars, then names.
## How far in from the edges of the clear part of the view a framed point must be to count as in view (px).
const FRAME_MARGIN := 40.0
const D_OVERLAY := 100
const D_LABEL := 200
const INK := Color8(0x2b, 0x2a, 0x24)
const GOLD := Color8(0xe0, 0xb0, 0x40)
const OUTLINE := Color8(0xff, 0xf1, 0xb8)
## Text is laid out at twice its world size and drawn at half, so it stays sharp under the layer's zoom. 26 world units come
## out at 12 CSS px or more on a phone (the layer's zoom is at least 360 / 768).
const LABEL_FONT := 52
const LABEL_SCALE := 0.5
## The town's buildings are smaller on the picture, so their plates are too.
const LABEL_SCALE_MODERN := 0.34
## How close a name plate may come to the painting's sides, in world units.
const LABEL_MARGIN := 6.0
const BAR_WIDTH := 128.0
const BAR_HIGH := 24.0
const JOB_FONT: Font = preload("res://fonts/IBMPlexSansArabic-Bold.ttf")
## The live camp's names sit this many screen px above the roof anchor.
const LABEL_GAP := 6.0
## A speech bubble shows this long, this far above the feet (world units).
const TALK_MS := 4000
const TALK_ABOVE := 46.0
const TALK_FILL := Color("efe2c2")
## A line is broken in two past this many letters, so a bubble stays on the camp.
const TALK_LINE := 24
## Between two people speaking up by themselves, and before someone says something with nothing going on.
const EVENT_GAP_MS := 4600
const CHAT_EVERY_MS := 38000
## The mark over someone with news bobs this far above their head.
const MARK_ABOVE := 62.0
## One notch of the mouse wheel.
const WHEEL_ZOOM := 1.1
const MOUSE := -1

## The CanvasLayer this view is in (set by the owner); `apply_fit` moves it.
var layer: CanvasLayer
var selected := ""
## The player's background, for the buildings' themed names.
var background := ""

var _picture := CampPicture.new()
var _labels := {}
## Off for the first screen, which shows the camp as a picture without its name plates.
var _labels_shown := true
## The buildings whose names show: null for all, else these alone (the guided opening names only what it is about).
var named: Variant = null:
	set(v):
		if v == named:
			return
		named = v
		for id: String in _labels:
			(_labels[id] as Label).visible = _labels_shown and _is_named(id)
var _overlay := Node2D.new()
## The light on the chosen building (the 2D camp's; the live camp draws an outline).
var _spot: CampSpotlight
var _levels: Dictionary = {}
var _summary: Dictionary = {}
var _queue: Variant = null
## What a speech bubble must not cover or hide behind, in viewport px (the shell's round buttons).
var keep_clear: Array[Rect2] = []
const PLATE_GAP := 8.0
## The speech bubble of whoever was tapped last (CampTalk): who it follows, until when, and how many taps so far.
var _talk: Label
var _talk_id := ""
var _talk_until := 0
var _taps := 0
var _now_ms := 0
## What the camp's people still have to say about what just happened (CampEvents), when the last one spoke, and the column that came in last.
var _events: Array[Dictionary] = []
var _spoke_ms := 0
var _home: Variant = null
## Greetings said aloud once each; later only the bubble shows.
var _greeted := {}
## Nobody speaks up by themselves (the guided opening has the player's ear).
var quiet := false
var _label_key := ""
var _gestures := CampGestures.new()
var _fit: Dictionary = {}
var _offset := Vector2.INF
## How far the player zoomed in, 1 to CampLayout.max_zoom().
var _zoom_by := 1.0
var _view := Vector2.ZERO
var _top := 0.0
var _nav := 0.0
## The live 3D camp when the setting is on (CampLiveView): the picture is then the 3D camp, and this view keeps the labels, the
## outline of the selected building and the progress bars over it, in screen space (`layer` has no offset and the scale of the view).
var live: CampLiveView
var _cover_zoom := 1.0
var _bar_back := StyleBoxFlat.new()
var _bar_fill := StyleBoxFlat.new()

func _ready() -> void:
	_bar_back.bg_color = Color(INK, 0.85)
	_bar_back.set_corner_radius_all(3)
	_bar_fill.bg_color = GOLD
	_bar_fill.set_corner_radius_all(2)
	_overlay.z_index = D_OVERLAY
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

## Loads the camp and makes the names. Called once.
func build() -> void:
	_picture.build()
	add_child(_picture)
	if live == null:
		_spot = CampSpotlight.new(_picture)
		add_child(_spot)
	# In the live camp the 2D picture and figures are not drawn (they stay built, so the era reveal still runs).
	_picture.visible = live == null
	for id in CampLayout.buildings():
		_labels[id] = _make_label()
		add_child(_labels[id])
	_talk = _make_label()
	# Speech, not a name: parchment with dark ink, so it never reads as a building's plate.
	var speech := HudTheme.flat(TALK_FILL, 14.0, HudTheme.BUTTON_INK, 2.0)
	speech.content_margin_left = 18.0
	speech.content_margin_right = 18.0
	speech.content_margin_top = 6.0
	speech.content_margin_bottom = 8.0
	_talk.add_theme_stylebox_override("normal", speech)
	_talk.add_theme_color_override("font_color", HudTheme.ON_GOLD)
	_talk.z_index = D_LABEL + 1
	_talk.visible = false
	add_child(_talk)

## Uses the live 3D camp for the picture (before `build`). A null camp is the 2D camp.
func attach_live(camp: CampLiveView) -> void:
	live = camp

## Shows or hides a loot pile's 3D model in the live camp (a 2D camp has no 3D piles: this does nothing there).
func set_loot_shown(item: String, on: bool) -> void:
	if live != null:
		live.set_loot_shown(item, on)

## The guided opening's sandbag wall (live 3D camp only; the 2D camp's wall is its painted row).
func set_wall_shown(on: bool) -> void:
	if live != null:
		live.set_wall_shown(on)

func _make_label() -> Label:
	var label := Label.new()
	label.z_index = D_LABEL
	label.scale = Vector2.ONE * LABEL_SCALE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", LABEL_FONT)
	label.add_theme_color_override("font_color", HudTheme.TEXT)
	var plate := HudTheme.tag(18.0, 5.0)
	label.add_theme_stylebox_override("normal", plate)
	return label

## Takes what the screen shows: building levels, the upgrades under way (Builders), server time and what the camp shows of the
## player's game (CampSummary; empty for none).
func set_state(levels: Dictionary, queue: Variant, now_ms: int, summary: Dictionary = {}) -> void:
	if summary.get("people", false):
		_listen(_summary, summary, _now_ms, now_ms)
		if _home != null:
			summary["home"] = _home
	_levels = levels
	_summary = summary
	_queue = queue
	_now_ms = now_ms
	if live != null:
		live.apply(levels, Builders.sites(queue))
		_sync_live()
	else:
		_picture.set_state(levels, Builders.sites(queue), now_ms, summary)
	_refresh_labels()
	_place_talk()
	_overlay.queue_redraw()

## What happened since the last look: heard at once, and told by whoever it concerns, one after the other.
func _listen(before: Dictionary, after: Dictionary, was_ms: int, now_ms: int) -> void:
	for e in CampEvents.between(before, after, was_ms, now_ms):
		if e["sound"] != "":
			GameSound.play(e["sound"])
		if e.has("home"):
			_home = e["home"]
		_events.append(e)
	if quiet:
		_events.clear()
		return
	if _spoke_ms == 0 or now_ms < _spoke_ms:
		# The first words come a few seconds after the camp opens.
		_spoke_ms = now_ms - CHAT_EVERY_MS + 7000
	if now_ms - _spoke_ms < EVENT_GAP_MS:
		return
	if not _events.is_empty():
		var e: Dictionary = _events.pop_front()
		if CampPeople.lives_here(e["who"], after):
			_say(e["who"], e["line"], now_ms)
	elif now_ms - _spoke_ms > CHAT_EVERY_MS:
		# Nothing going on: someone on the screen says something anyway.
		var here := CampPeople.figures(after, now_ms).filter(func(f: Dictionary) -> bool: return String(f["id"]).begins_with("who:") and _in_view(f["at"])).map(func(f: Dictionary) -> String: return String(f["id"]).trim_prefix("who:"))
		if not here.is_empty():
			_taps += 1
			var who: String = here[_taps % here.size()]
			_say(who, CampPeople.line(who, after, now_ms, _taps), now_ms, -5.0)

## One of the five says a line: a bubble with their name, and their voice.
func _say(who: String, line: String, now_ms: int, db := 0.0) -> void:
	_bubble("who:" + who, "%s\n%s" % [Loc.t("people.%s.name" % who), broken(Loc.t("people.%s.say.%s" % [who, line]))], now_ms)
	if db < 0.0 and _greeted.has(who + line):
		return
	_greeted[who + line] = true
	GameSound.say(who, line, db)

func _bubble(id: String, text: String, now_ms: int) -> void:
	_talk.text = text
	_talk.reset_size()
	_talk_id = id
	_talk_until = now_ms + TALK_MS
	_spoke_ms = now_ms

## Whether a point of the camp shows between the HUD and the tab bar, with room for a bubble over it.
func _in_view(at: Vector2) -> bool:
	if _fit.is_empty() or layer == null:
		return false
	var screen := layer.offset + at * layer.scale
	return Rect2(0.0, _top + 160.0, _view.x, _view.y - _top - _nav - 170.0).has_point(screen)

## A long line in two, at the space nearest its middle.
static func broken(text: String) -> String:
	if text.length() <= TALK_LINE:
		return text
	var best := -1
	for i in text.length():
		if text[i] == " " and (best < 0 or absi(i - text.length() / 2) < absi(best - text.length() / 2)):
			best = i
	return text if best < 0 else text.substr(0, best) + "\n" + text.substr(best + 1)

## The people of a march on the road now.
func column_figures() -> Array:
	return CampCast.cast(_summary, _now_ms).filter(func(f: Dictionary) -> bool: return f["kind"] == "mule" or f["kind"] == "leader")

## What the screen shows of the camp, for the sound (SoundModel.beds): {centre, zoom}, or {} before the first fit.
func hearing() -> Dictionary:
	if _fit.is_empty() or live != null or layer == null:
		return {}
	return {"centre": (_view * 0.5 - layer.offset) / layer.scale, "zoom": _zoom_by}

## The town builds up piece by piece over `seconds` (the era jump). Returns when it stands.
func play_build_in(seconds: float) -> void:
	_picture.reveal = 0.0
	var t := create_tween()
	t.tween_property(_picture, "reveal", 1.0, seconds)
	await t.finished

## The look a building shows.
func look(id: String) -> int:
	return CampArt.look_for(int(_levels.get(id, 1)))

## The screen point of a point in the 2D camp's world (its layer-local position): the camp's own point in 2D, the 3D camp's
## projection of the same ground in live mode. Children of `layer` are placed in these coordinates.
func stage_point(world: Vector2) -> Vector2:
	if live == null:
		return world
	return _local(live.screen_of(live.ground_of_painting(world)))

## Where a point of the 2D camp shows on the screen (viewport px).
func screen_point(world: Vector2) -> Vector2:
	return layer.offset + stage_point(world) * layer.scale

## A building's plot centre in layer-local coordinates (the pointer's place).
func plot_point(id: String) -> Vector2:
	if live == null:
		return CampLayout.plot_centre(id)
	return _local(live.ground_screen(id))

## Converts a viewport point to layer-local coordinates.
func _local(screen: Vector2) -> Vector2:
	return (screen - layer.offset) / layer.scale

## Keeps the layer in step with the 3D camera: its scale is the overlay's pixels per world unit, with no offset.
func _sync_live() -> void:
	if live == null or layer == null:
		return
	layer.scale = Vector2.ONE * live.overlay_scale()
	layer.offset = Vector2.ZERO

## Where a building's name is anchored, in layer-local coordinates: the 2D camp's name point, or the 3D roof anchor.
func _label_at(id: String) -> Vector2:
	if live == null:
		return CampLayout.label_at(id, look(id))
	return _local(live.anchor_screen(id))

## The line round building `id` as it stands now, or round what is on its place before it, in world units.
func outline_of(id: String) -> PackedVector2Array:
	if CampLayout.built(_levels, id):
		return CampArt.outline(id, look(id))
	return CampLayout.unbuilt_outline(id)

func set_selected(id: String) -> void:
	selected = id
	if _spot != null:
		# The guided opening has its own way of pointing.
		_spot.choose("" if quiet else id, look(id) if id != "" else 1, id == "" or CampLayout.built(_levels, id))
	_overlay.queue_redraw()

## The names change only with a level, the language, the background or the zoom; they are re-laid out only then. They keep their
## size on screen when the camp is zoomed in.
func _refresh_labels() -> void:
	if not _labels_shown:
		return
	var key := "%s|%s|%s|%.3f" % [_levels, TranslationServer.get_locale(), background, _zoom_by]
	# In the live camp the anchors move with the 3D view every frame, so the names are placed every time.
	if live == null and key == _label_key:
		return
	_label_key = key
	var lang := Fmt.lang()
	for id: String in _labels:
		var label: Label = _labels[id]
		# A building at level 0 is an empty plot: its name alone, without a level.
		var title := Loc.t("building.%s.name" % id, {}, background)
		label.text = "%s · %s" % [Fmt.amount(lang, int(_levels.get(id, 0))), title] if CampLayout.built(_levels, id) else title
		label.reset_size()
		label.scale = Vector2.ONE * _label_scale()
		var at := _label_at(id)
		var width := label.size.x * _label_scale()
		if live != null:
			# Above the roof anchor, centred on it, and kept the same size on the screen at any zoom.
			label.position = Vector2(at.x - width * 0.5, at.y - label.size.y * _label_scale() - LABEL_GAP / layer.scale.x)
		else:
			label.position = Vector2(clampf(at.x - width * 0.5, LABEL_MARGIN, CampLayout.world().x - width - LABEL_MARGIN), at.y)
		label.set_meta("home", label.position)

func _label_scale() -> float:
	var base := LABEL_SCALE_MODERN if CampArt.modern else LABEL_SCALE
	if live != null:
		return base * _cover_zoom / layer.scale.x
	return base / _zoom_by

## Shows what the person at `world` says, if someone who talks is there. True when someone was tapped.
func talk_at(world: Vector2) -> bool:
	if live != null:
		return false
	var mark := CampMarks.hit(_summary, _now_ms, world) if not quiet else ""
	if mark != "":
		GameSound.play({"letter": "letter", "recruits": "march", "radio": "radio"}.get(mark, "open"))
		mark_tapped.emit(mark)
		return true
	var who := CampLife.talker_at(CampLife.figures(_now_ms, _summary), world)
	if who.is_empty():
		return false
	if String(who["id"]).begins_with("who:"):
		var person := String(who["id"]).trim_prefix("who:")
		if person == "kaddour" and String(_summary.get("story", "")) != "":
			GameSound.play("story")
			story_tapped.emit()
			return true
		if person == String(_summary.get("tale", "")):
			GameSound.play("story")
			tale_tapped.emit()
			return true
		_events.clear()
		_say(person, CampPeople.line(person, _summary, _now_ms, _taps), _now_ms)
		_taps += 1
		_place_talk()
		return true
	if who["kind"] == "mule":
		GameSound.play("mule")
	var said := CampTalk.line(who["kind"], _summary, _taps + String(who["id"]).hash())
	_taps += 1
	var resource := String(said["resource"])
	_bubble(who["id"], broken(Loc.t(said["key"], {"resource": Loc.t("resource." + resource, {}, background)} if resource != "" else {}, background)), _now_ms)
	_place_talk()
	return true

## The line being said, or "" when no one is talking.
func talk_text() -> String:
	return _talk.text if _talk.visible else ""

## A building's name that would stand half behind a round button steps aside, by at most half its width; one that would have to go
## further is not shown there. The building is tapped as ever.
func _clear_plates() -> void:
	if layer == null or keep_clear.is_empty():
		return
	for id: String in _labels:
		var label: Label = _labels[id]
		var home: Vector2 = label.get_meta("home", label.position)
		var plate := Rect2(layer.offset + home * layer.scale, label.size * label.scale * layer.scale)
		var step: Variant = plate_step(plate, keep_clear)
		label.self_modulate.a = 1.0 if step != null else 0.0
		label.position = home + (Vector2(float(step), 0.0) / layer.scale if step != null else Vector2.ZERO)

## How far a plate moves sideways to stand clear of every button (0 when it already does), or null when half its width is not enough.
static func plate_step(plate: Rect2, buttons: Array[Rect2]) -> Variant:
	var options: Array[float] = [0.0]
	for b in buttons:
		if b.intersects(plate):
			options.append(b.position.x - plate.end.x - PLATE_GAP)
			options.append(b.end.x - plate.position.x + PLATE_GAP)
	options.sort_custom(func(x: float, y: float) -> bool: return absf(x) < absf(y))
	for step in options:
		if absf(step) > plate.size.x * 0.5:
			break
		var moved := Rect2(plate.position + Vector2(step, 0.0), plate.size)
		if not buttons.any(func(b: Rect2) -> bool: return b.intersects(moved)):
			return step
	return null

## Keeps the bubble over the head of whoever is talking, and lets it go after TALK_MS or when they are gone.
func _place_talk() -> void:
	_clear_plates()
	if _talk == null:
		return
	var who := {}
	if _talk_id != "" and _now_ms < _talk_until:
		for f: Dictionary in CampLife.figures(_now_ms, _summary):
			if f["id"] == _talk_id:
				who = f
	_talk.visible = not who.is_empty()
	if who.is_empty():
		_talk_id = ""
		return
	_talk.scale = Vector2.ONE * _label_scale()
	var width := _talk.size.x * _label_scale()
	var top: Vector2 = who["at"] - Vector2(0.0, TALK_ABOVE + _talk.size.y * _label_scale())
	var place := Vector2(clampf(top.x - width * 0.5, LABEL_MARGIN, CampLayout.world().x - width - LABEL_MARGIN), maxf(top.y, LABEL_MARGIN))
	if not _fit.is_empty() and layer != null:
		# Whoever speaks from off the screen is still read, at its edge.
		var low := (Vector2(0.0, _top) - layer.offset) / layer.scale + Vector2.ONE * LABEL_MARGIN
		var high := (Vector2(_view.x, _view.y - _nav) - layer.offset) / layer.scale - _talk.size * _label_scale() - Vector2.ONE * LABEL_MARGIN
		place = place.clamp(low, high.max(low))
		# Never behind the round buttons in the corners: up over them, when it would touch one.
		var on_screen := Rect2(layer.offset + place * layer.scale, _talk.size * _label_scale() * layer.scale)
		for button: Rect2 in keep_clear:
			if button.intersects(on_screen):
				on_screen.position.y = button.position.y - on_screen.size.y - LABEL_MARGIN
		place.y = maxf(low.y, (on_screen.position.y - layer.offset.y) / layer.scale.y)
	_talk.position = place

## The id of the building at `world` (this node's coordinates), or "" for empty ground. A name plate counts as its building, and a
## building at level 0 is tapped on its plot.
func hit_building(world: Vector2) -> String:
	if live != null:
		return live.pick(screen_point(world))
	for id: String in _labels:
		var label: Label = _labels[id]
		if Rect2(label.position, label.size * _label_scale()).has_point(world):
			return id
	var looks := {}
	for id in CampLayout.buildings():
		looks[id] = look(id)
	return CampLayout.building_at(world, looks, _levels)

## A point on the building's walls (for tests and tooling).
func building_point(id: String) -> Vector2:
	if live != null:
		return _local(live.anchor_screen(id))
	return CampLayout.point_of(id, look(id))

## Whether the building is shown as upgrading (with scaffolding and a bar).
func is_shaded(id: String) -> bool:
	return Builders.at(_queue, id) != null

## Fits the layer to a viewport of `view` px, leaving `top` px of HUD above and `nav` px of nav bar below. A later fit keeps
## where the player panned and zoomed to, as far as the new size allows.
func apply_fit(view: Vector2, top: float, nav: float) -> void:
	if layer == null:
		return
	_view = view
	_top = top
	_nav = nav
	_cover_zoom = CampLayout.fit(view, top, nav, 1.0)["zoom"]
	if live != null:
		# The 3D camera fills the screen itself; only the overlay's scale follows the view's height.
		_fit = {"live": true}
		_sync_live()
		_refresh_labels()
		return
	_fit = CampLayout.fit(view, top, nav, _zoom_by)
	_move_to(_fit["start"] if _offset == Vector2.INF else _offset)

## Pans the 2D camp so `points` (world units) are all in view, centred in what a card of `card_px` px at the bottom leaves clear, unless
## they already are. Returns false when nothing could be done yet (no fit, or the live 3D camp, which frames itself).
func frame_points(points: PackedVector2Array, card_px: float) -> bool:
	if layer == null or live != null or _fit.is_empty() or points.is_empty():
		return false
	var covered := _nav + card_px
	var zoom := float(_fit["zoom"])
	if not CampLayout.all_in_view(points, layer.offset, zoom, _view, _top, covered, FRAME_MARGIN):
		_move_to(CampLayout.offset_to_centre(points, _fit, _view, _top, covered))
		_refresh_labels()
		_overlay.queue_redraw()
	return true

## Slides the camp until building `id` stands in the middle of what is free between `top` and the `covered` px at the foot, unless it already does.
func glide_to(id: String, top: float, covered: float) -> void:
	if layer == null or live != null or _fit.is_empty():
		return
	var box := (CampArt.body_rect(id, look(id)) if CampLayout.built(_levels, id) else CampLayout.plot_rect(id)).grow(14.0)
	var points := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	if CampLayout.all_in_view(points, layer.offset, float(_fit["zoom"]), _view, top, covered, 0.0):
		return
	# The board hides the camp's foot, so the camp may rise by as much as it covers.
	_below = maxf(0.0, covered - _nav)
	var room := _fit.duplicate()
	room["low"] = (_fit["low"] as Vector2) - Vector2(0.0, _below)
	var to := CampLayout.offset_to_centre(points, room, _view, top, covered)
	if _glide != null:
		_glide.kill()
	_glide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_glide.tween_method(_move_to, layer.offset, to, 0.3)

## Lets the camp down again to where it may rest.
func settle() -> void:
	if _below <= 0.0 or _fit.is_empty() or layer == null:
		return
	_below = 0.0
	if _glide != null:
		_glide.kill()
	var rest := layer.offset.clamp(_fit["low"], _fit["high"])
	if rest.is_equal_approx(layer.offset) or not is_inside_tree():
		_move_to(rest)
		return
	_below = rest.y - layer.offset.y
	_glide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_glide.tween_method(_move_to, layer.offset, rest, 0.25)
	_glide.tween_callback(func() -> void: _below = 0.0)

var _glide: Tween
## How far below its rest the camp may stand while a board covers its foot, in viewport px.
var _below := 0.0

## The zoom the camp starts at, as a multiple of the covering fit (before the first `apply_fit`). The first screen shows it zoomed in.
func start_zoom_by(factor: float) -> void:
	_zoom_by = clampf(factor, 1.0, CampLayout.max_zoom())

func _is_named(id: String) -> bool:
	return named == null or (named as Array).has(id)

## Shows or hides the building name plates.
func set_labels_shown(on: bool) -> void:
	_labels_shown = on
	for id: String in _labels:
		(_labels[id] as Label).visible = on and _is_named(id)
	if on:
		_label_key = ""
		_refresh_labels()

## Zooms by `factor` about a viewport point, between the covering fit and MAX_ZOOM times it.
func zoom_about(factor: float, about: Vector2) -> void:
	if _fit.is_empty():
		return
	if live != null:
		live.zoom_about(factor, about)
		_sync_live()
		_refresh_labels()
		_overlay.queue_redraw()
		return
	var before := float(_fit["zoom"])
	_zoom_by = clampf(_zoom_by * factor, 1.0, CampLayout.max_zoom())
	_fit = CampLayout.fit(_view, _top, _nav, _zoom_by)
	_move_to(CampLayout.zoomed(_offset, before, float(_fit["zoom"]), about))
	_refresh_labels()
	_overlay.queue_redraw()

func _move_to(offset: Vector2) -> void:
	_offset = offset.clamp((_fit["low"] as Vector2) - Vector2(0.0, _below), _fit["high"])
	layer.scale = Vector2.ONE * float(_fit["zoom"])
	layer.offset = _offset
	if _spot != null:
		_spot.set_zoom(layer.scale.x)

## A finger that went down on the camp may come up over a button, which takes the event: it is forgotten here either way.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		_gestures.forget.call_deferred(event.index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_gestures.forget.call_deferred(MOUSE)

## Touches are handled directly, so the mouse events Godot makes from them are left out.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_on_press(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_on_move(event.index, event.position)
	elif event is InputEventMouseMotion:
		_on_move(MOUSE, event.position)
	elif event is InputEventMagnifyGesture:
		zoom_about(event.factor, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_on_press(MOUSE, event.position, event.pressed)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_about(WHEEL_ZOOM, event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_about(1.0 / WHEEL_ZOOM, event.position)

func _on_move(index: int, pos: Vector2) -> void:
	if _glide != null:
		_glide.kill()
	var step := _gestures.move(index, pos)
	if _fit.is_empty():
		return
	if live != null:
		if step["zoom"] != 1.0:
			zoom_about(step["zoom"], step["about"])
		if step["pan"] != Vector2.ZERO:
			live.pan_px(step["pan"])
			_sync_live()
			_refresh_labels()
			_overlay.queue_redraw()
		return
	if step["zoom"] != 1.0:
		zoom_about(step["zoom"], step["about"])
	if step["pan"] != Vector2.ZERO:
		_move_to(_offset + step["pan"])

func _on_press(index: int, pos: Vector2, pressed: bool) -> void:
	if pressed:
		_gestures.press(index, pos)
		return
	if not _gestures.release(index, pos):
		return
	if live != null:
		var picked := live.pick(pos)
		if picked == "":
			ground_tapped.emit()
		elif picked.begins_with(CampLiveMath.LOOT_PREFIX):
			loot_tapped.emit(picked.substr(CampLiveMath.LOOT_PREFIX.length()))
		else:
			building_tapped.emit(picked)
		return
	var world := get_global_transform_with_canvas().affine_inverse() * pos
	if talk_at(world):
		return
	var id := hit_building(world)
	if id == "":
		ground_tapped.emit()
	else:
		building_tapped.emit(id)

func _draw_overlay() -> void:
	_draw_mark()
	var over := {}
	for id in CampLayout.buildings():
		if is_shaded(id):
			var job: Dictionary = Builders.at(_queue, id)
			_draw_job("hammer", GOLD, CampJobs.share_of(job, _now_ms), float(job["endsAt"]) - _now_ms, _label_at(id), 0)
			over[id] = 1
	for j: Dictionary in _summary.get("jobs", []):
		_draw_job(j["icon"], j["colour"], j["share"], j["left"], _label_at(j["building"]), int(over.get(j["building"], 0)))
	for id in CampLayout.buildings():
		if selected == id:
			if live != null:
				var traced := live.footprint_outline(id)
				if traced.is_empty():
					continue
				var local := PackedVector2Array()
				for p in traced:
					local.append(_local(p))
				local.append(local[0])
				_overlay.draw_polyline(local, OUTLINE, 3.0 / layer.scale.x, true)
			elif quiet:
				var closed := outline_of(id)
				closed.append(closed[0])
				_overlay.draw_polyline(closed, OUTLINE, 3.0 / _zoom_by, true)

## A gold mark over Kaddour while he has news, and over whoever waits with a story, bobbing so it is seen from across the camp.
func _draw_mark() -> void:
	if live != null:
		return
	_draw_radio()
	for m: Dictionary in CampMarks.list(_summary, _now_ms):
		_draw_tag(m)
	var callers: Array[String] = []
	if String(_summary.get("story", "")) != "":
		callers.append("who:kaddour")
	if String(_summary.get("tale", "")) != "":
		callers.append("who:" + String(_summary["tale"]))
	if callers.is_empty():
		return
	for f: Dictionary in CampPeople.figures(_summary, _now_ms):
		if callers.has(String(f["id"])) and _talk_id != String(f["id"]):
			var at: Vector2 = f["at"] - Vector2(0.0, MARK_ABOVE + 3.0 * sin(_now_ms / 260.0))
			var s := 1.5 / maxf(1.0, _zoom_by * 0.8)
			_overlay.draw_circle(at, 13.0 * s, INK, true, -1.0, true)
			_overlay.draw_circle(at, 11.0 * s, GOLD, true, -1.0, true)
			_overlay.draw_line(at - Vector2(0, 6.5 * s), at + Vector2(0, 1.5 * s), INK, 3.4 * s, true)
			_overlay.draw_circle(at + Vector2(0, 6.0 * s), 2.0 * s, INK, true, -1.0, true)

const TAG_PAPER := Color("f3e3bd")

## A paper tag with a picture of what waits, its tip pointing down at who holds it.
func _draw_tag(m: Dictionary) -> void:
	var s := 1.35 / maxf(1.0, _zoom_by * 0.8)
	var r := CampMarks.TAG * s
	var at: Vector2 = m["at"]
	var tip := PackedVector2Array([at + Vector2(-r * 0.5, r * 0.75), at + Vector2(0.0, r * 1.55), at + Vector2(r * 0.5, r * 0.75)])
	_overlay.draw_colored_polygon(PackedVector2Array([tip[0] + Vector2(-3, 0) * s, tip[1] + Vector2(0, 4) * s, tip[2] + Vector2(3, 0) * s]), INK)
	_overlay.draw_circle(at, r + 2.6 * s, INK, true, -1.0, true)
	_overlay.draw_colored_polygon(tip, TAG_PAPER)
	_overlay.draw_circle(at, r, TAG_PAPER, true, -1.0, true)
	var icon := HudIcon.load_texture(m["icon"])
	_overlay.draw_texture_rect(icon, Rect2(at - Vector2.ONE * r * 0.82, Vector2.ONE * r * 1.64), false)

## The old radio on its crate by the fire; with news on the air it glows and its waves go out.
func _draw_radio() -> void:
	if not _summary.get("people", false):
		return
	var at := CampPlaces.spot("radio")
	var side := CampMarks.RADIO_SIZE
	var news := int(_summary.get("news", 0))
	_overlay.draw_colored_polygon(_oval(at + Vector2(0.0, side * 0.36), Vector2(side * 0.56, side * 0.2)), Color(0.1, 0.06, 0.03, 0.32))
	if news > 0:
		for i in 3:
			var f := fposmod(_now_ms / 1600.0 + i / 3.0, 1.0)
			_overlay.draw_arc(at + Vector2(side * 0.26, -side * 0.4), side * (0.16 + 0.5 * f), -PI * 0.75, -PI * 0.05, 14, Color(GOLD, (1.0 - f) * 0.9), 2.6, true)
	var hum := sin(_now_ms / 45.0) * 0.02 if news > 0 and posmod(_now_ms, 2600) < 420 else 0.0
	_overlay.draw_set_transform(at, hum)
	_overlay.draw_texture_rect(HudIcon.load_texture("radio"), Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	_overlay.draw_set_transform(Vector2.ZERO)

static func _oval(at: Vector2, half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		out.append(at + Vector2.from_angle(TAU * i / 20.0) * half)
	return out

## How far the work in a building is, just above its name: what kind it is, a bar in its colour and the time left. `row` 1 stands over
## another bar (a barracks that trains while it is upgraded).
func _draw_job(icon: String, colour: Color, share: float, left_ms: float, label_at: Vector2, row: int) -> void:
	# The live camp's bar keeps its size on the screen, as its names do.
	var s := _cover_zoom / layer.scale.x if live != null else 1.0
	var high := BAR_HIGH * s
	var box := Rect2(label_at.x - BAR_WIDTH * 0.5 * s, label_at.y - (BAR_HIGH + 3.0) * s * (row + 1), BAR_WIDTH * s, high)
	var rtl := is_rtl()
	_bar_back.set_corner_radius_all(roundi(high * 0.5))
	_overlay.draw_style_box(_bar_back, box.grow(2.0 * s))
	var inside := box.grow(-1.5 * s)
	var wide := maxf(inside.size.y, inside.size.x * share)
	_bar_fill.bg_color = colour.darkened(0.12)
	_bar_fill.set_corner_radius_all(roundi(inside.size.y * 0.5))
	_overlay.draw_style_box(_bar_fill, Rect2(inside.end.x - wide if rtl else inside.position.x, inside.position.y, wide, inside.size.y))
	var side := high * 1.55
	var at := Vector2(box.end.x + side * 0.12 if rtl else box.position.x - side * 0.12, box.get_center().y)
	_overlay.draw_texture_rect(HudIcon.load_texture(icon), Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	var font: Font = JOB_FONT
	var px := maxi(8, roundi(19.0 * s))
	var text := Fmt.duration(maxf(0.0, left_ms))
	var from := Vector2(box.position.x, box.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	_overlay.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, maxi(2, roundi(4.0 * s)), INK)
	_overlay.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, Color("fff3d6"))

func is_rtl() -> bool:
	return TranslationServer.get_locale().begins_with("ar")
