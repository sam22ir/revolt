class_name GuideScene
extends Control
## The pictures of the guided opening, drawn on the base itself: the loot piles, the pointer over the plot a build step points at,
## the sandbag wall, the defenders and the raiders stand at world points of the camp (CampLayout's coordinates) in the base's own
## layer, so they pan and zoom with it. The loot taps are buttons on this screen that follow their world points. Display and input
## only; each decision is the model's or the server's.

signal loot_pressed(item: String)
signal raid_finished

## World points (the camp's painting px) where the opening's pieces stand.
## Free ground round the camp, clear of the building labels (checked on the web build at 375x812).
## World points on the open sand of the camp's plaza (phase 2c: the old points sat on the rock face, where the 2D piles floated).
## Where the piles stand, in the painted camp's world units: on open ground between the barracks, armory and academy plots, a pile-width apart,
## so one view shows all three above the instruction card (the camp pans to them: _frame_step).
const LOOT_AT := {"crates": Vector2(312, 408), "sacks": Vector2(446, 428), "strongbox": Vector2(362, 556)}
## The same piles in the live 3D camp's painting space (its models stand where the 3D layout put them, tools/blender/camp_live_export.py).
const LOOT_AT_LIVE := {"crates": Vector2(470, 900), "sacks": Vector2(820, 1050), "strongbox": Vector2(560, 1110)}
const CONFETTI := [Color("eac9a0"), Color("b5532d"), Color("74704f"), Color("e8dcc0"), Color("5f7a3a")]
const CHEER_S := 0.28
const RAIDER_TINT := Color(1.0, 0.55, 0.5)
## The camp's own painted stills stand for the piles: the same pipeline and scale as the camp's stock.
const LOOT_SCALE := 1.3
const LOOT_STILL := {"crates": "crates_big", "sacks": "sacks_big", "strongbox": "chest_small"}
## The wall stands on the plaza (phase 2c: it was on the rock face). The painted sandbag row by the armory is at about 650, 1235 in
## current camp painting): the home soldiers stand behind it and the raiders come up in front of it.
const WALL_CENTRE := Vector2(720, 1000)
const WALL_Y := 1000.0
## Where the raiders come in: the upper-left of the camp, off the road they walk; each pair steps back along it.
const ENTRY := Vector2(WALL_CENTRE.x - 340.0, WALL_Y - 180.0)
const SETTLERS := 3
const SPARK := Color(1.0, 0.85, 0.35)
const FRAMES := 6
## The pointer over the plot a build step points at: this far above the plot's centre (world units), bobbing by BOB_S.
const POINT_LIFT := 150.0
const BOB := 12.0
const BOB_S := 0.45
## The height the instruction card takes at the bottom of the screen (px): a framed step keeps its points clear of it.
const CARD_PX := 270.0

var _guide: Dictionary = {}
var _levels: Dictionary = {}
var _loot: Dictionary = {}
var _world: BaseView
var _pictures := false
var _piles: Dictionary = {}
var _defenders: Array[Sprite2D] = []
var _enemies: Array[Sprite2D] = []
var _raid_running := false
## Once the fight has been played, the home soldiers stay as it left them (the fallen stay down).
var _raid_played := false
## The home soldiers the picture draws for the raid (see GuideRaidModel.home_drawn).
var _home_drawn := 0
## The infantry at home as the overlay last gave it (the pictures are shown again with it).
var _home := GuideRaidModel.MAX_HOME
var _arrows: Dictionary = {}
## The pointer over the plot the step points at (its own node, so it bobs and moves as one), and the building it points at.
var _pointer: Node2D
var _pointer_of := ""
## Pictures that stand at a world point of the camp (`world` meta) with a lift on top (`lift` meta): `_place` keeps them there as
## the camp moves (the live 3D camp moves its ground under them). Freed ones are dropped.
var _pinned: Array[Node2D] = []
## What the camp was last panned to show (the loot, or a building to build), so a step is framed once and the player's own panning is
## left alone after it.
var _framed_for := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item: String in GuideModel.LOOT:
		# The pile is the picture; the button is the tap, with its name on a small dark chip under the pile.
		# No label on the ground: the name shows in the card when the pile is pressed.
		var b := Button.new()
		for style in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void: loot_pressed.emit(item))
		add_child(b)
		_loot[item] = b

## The base view whose layer the pictures stand in. Called once; the pictures are made when the base is built.
func attach_world(view: BaseView) -> void:
	_world = view
	# In the live camp the piles are 3D models and their taps come through the view's 3D pick (BaseView.loot_tapped).
	view.loot_tapped.connect(_on_loot_tapped)

func _on_loot_tapped(item: String) -> void:
	if GuideModel.can_tap_loot(_guide, item):
		loot_pressed.emit(item)

## Where a pile stands, in the world units of the camp being shown (painted or live 3D).
func loot_at(item: String) -> Vector2:
	return (LOOT_AT_LIVE if _in_live() else LOOT_AT)[item]

## Whether the pictures stand in the live 3D camp (its piles are 3D models).
func _in_live() -> bool:
	return _world != null and _world.live != null

## Makes the world pictures once the base layer exists. Does nothing before that, or after.
func _ensure_pictures() -> void:
	if _pictures or _world == null or _world.layer == null:
		return
	_pictures = true
	for item: String in LOOT_AT:
		# A small arrow over the pile bobs while it can be tapped: the arrow stands at the pile, its shape bobs above it.
		var arrow := Node2D.new()
		var shape := _arrow_shape()
		shape.position = Vector2(0, -52)
		arrow.add_child(shape)
		_pin(arrow, loot_at(item))
		_world.layer.add_child(arrow)
		_arrows[item] = arrow
		var tw := shape.create_tween().set_loops()
		tw.tween_property(shape, "position:y", -44.0, 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(shape, "position:y", -52.0, 0.45).set_trans(Tween.TRANS_SINE)
		# The live camp draws the pile as a 3D model (CampLiveView), so no flat picture is made there.
		if _in_live():
			continue
		var p := GuideArt.still(LOOT_STILL[item], loot_at(item))
		# A little larger than the camp's stock so the pile reads at phone size (not so large it dwarfs the soldiers).
		p.scale *= LOOT_SCALE
		_grade(p)
		_pin(p, loot_at(item))
		_world.layer.add_child(p)
		_piles[item] = p
	_pointer = Node2D.new()
	_pointer.visible = false
	var shape := _arrow_shape()
	_pointer.add_child(shape)
	_world.layer.add_child(_pointer)
	var tw := _pointer.create_tween().set_loops()
	tw.tween_property(shape, "position:y", -BOB, BOB_S).set_trans(Tween.TRANS_SINE)
	tw.tween_property(shape, "position:y", 0.0, BOB_S).set_trans(Tween.TRANS_SINE)
	var guard := GuideArt.life_sheet("guard")
	for i in GuideRaidModel.MAX_HOME:
		var at := _defender_of(i)
		var d := GuideArt.figure(guard, GuideArt.cell_of(GuideArt.WAY_AWAY, 0, GuideArt.LIFE_CELL), GuideArt.LIFE_FOOT, at)
		_grade(d)
		d.visible = false
		_pin(d, at)
		_world.layer.add_child(d)
		_defenders.append(d)

## Pans the 2D camp to what the step points at, once per step: the loot piles still to take, or the plot of the building to build. The
## 3D camp frames itself.
func _frame_step(guide: Dictionary, levels: Dictionary) -> void:
	if _world == null or not GuideModel.is_active(guide):
		return
	var key := ""
	var points := PackedVector2Array()
	if GuideModel.stage(guide) == "loot":
		key = "loot"
		for item: String in GuideModel.LOOT:
			if not GuideModel.loot_collected(guide, item):
				points.append(loot_at(item))
	else:
		key = GuideModel.target(guide, levels)
		if key != "":
			points.append(CampLayout.plot_centre(key))
	if key == "" or key == _framed_for or points.is_empty():
		return
	if _world.frame_points(points, CARD_PX):
		_framed_for = key

## Shows the guide's stage: the loot piles still to take, the pointer over the plot the step points at, and the home soldiers once
## the wall's step is passed (`infantry` of them at home, drawn up to GuideRaidModel.MAX_HOME). Keeps a raid that is playing.
## `levels` are the building levels (the plot is the target's).
func show_guide(guide: Dictionary, levels: Dictionary = {}, infantry: int = GuideRaidModel.MAX_HOME) -> void:
	_guide = guide
	_levels = levels
	_home = infantry
	_ensure_pictures()
	_frame_step(guide, levels)
	for item: String in GuideModel.LOOT:
		var b: Button = _loot[item]
		b.text = ""
		var left := GuideModel.is_active(guide) and GuideModel.stage(guide) == "loot" and not GuideModel.loot_collected(guide, item)
		# The live camp's piles are tapped in 3D (BaseView.loot_tapped), so their Control taps stay hidden there.
		b.visible = left and not _in_live()
		b.disabled = not GuideModel.can_tap_loot(guide, item)
		_hint(b, b.visible and not b.disabled)
		if _world != null:
			_world.set_loot_shown(item, left)
		if _piles.has(item):
			(_piles[item] as Sprite2D).visible = left
		(_arrows[item] as Node2D).visible = left
	# The sandbag wall stands from the watchtower step on (GDD 4.11: the wall's row and the tower), in the live camp.
	if _world != null:
		_world.set_wall_shown((GuideModel.is_active(guide) and GuideModel.stage(guide) == "wall") or GuideModel.passed(guide, "wall"))
	var target := GuideModel.target(guide, levels)
	_pointer_of = target
	if _pointer != null:
		_pointer.visible = target != ""
	# The home soldiers stand once the wall's step is passed; after the fight they stay as it left them.
	if not _raid_played:
		var walled := GuideModel.passed(guide, "wall")
		var drawn := GuideRaidModel.home_drawn(infantry)
		for i in _defenders.size():
			_defenders[i].visible = walled and i < drawn and not _in_live()
	_place()

## A tap hint: a tappable pile gently pulses, so the player sees what to touch. Stops when the pile is no longer tappable.
func _hint(b: Button, on: bool) -> void:
	if not on:
		if b.has_meta("hint"):
			(b.get_meta("hint") as Tween).kill()
			b.remove_meta("hint")
		b.scale = Vector2.ONE
		return
	if b.has_meta("hint"):
		return
	b.pivot_offset = b.size * 0.5
	var tw := create_tween().set_loops()
	tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	b.set_meta("hint", tw)

## The arrow over a pile or a plot: a cream triangle with a dark rim behind it, so it reads on the sand as well as on the rock.
## The holder moves as one (the arrows bob by their holder's position).
func _arrow_shape() -> Node2D:
	var holder := Node2D.new()
	var rim := Polygon2D.new()
	rim.polygon = PackedVector2Array([Vector2(-18, -4), Vector2(18, -4), Vector2(0, 24)])
	rim.color = Color(0.22, 0.14, 0.08, 0.9)
	holder.add_child(rim)
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(0, 18)])
	shape.color = Color(1.0, 0.92, 0.7, 0.95)
	holder.add_child(shape)
	return holder

## The home troops behind the wall: loose and staggered, not in a row.
func _defender_of(index: int) -> Vector2:
	return Vector2(WALL_CENTRE.x - 66.0 + 26.0 * float(index), WALL_Y - 40.0 + 10.0 * float(index % 2))

## Where raider `index` stands in front of the wall: three to a row, each row a little further out and staggered.
func _stop_of(index: int) -> Vector2:
	var row := index / 3
	var col := index % 3
	return Vector2(WALL_CENTRE.x - 74.0 + 46.0 * float(col) + 16.0 * float(row), WALL_Y + 52.0 + 24.0 * float(row) + 10.0 * float(col % 2))

## Where raider `index` comes in from: the edge of the camp, a loose column along the road.
func _entry_of(index: int) -> Vector2:
	return ENTRY + Vector2(-44.0 * float(index / 2), 26.0 * float(index % 2))

## The scripted raid, as the server fought it: the raiders come in from the edge and the fight plays its rounds, then
## `raid_finished`. `home` is the infantry at home before the fight. Does nothing while it plays, or when the battle has no raiders.
func play_raid(raid: Dictionary, home: int) -> void:
	var count := GuideRaidModel.raiders(raid)
	if _raid_running or count == 0:
		return
	_ensure_pictures()
	_raid_running = true
	_raid_played = true
	# In the live camp the figures are 3D (CampRaidView); the beats are the same, and the picture reports the same end.
	if _in_live():
		_world.live.raid_played.connect(_raid_over, CONNECT_ONE_SHOT)
		_world.live.play_raid(raid, home)
		return
	_home_drawn = maxi(1, GuideRaidModel.home_drawn(home))
	_clear_enemies()
	for i in _defenders.size():
		_defenders[i].visible = i < GuideRaidModel.home_drawn(home)
		_defenders[i].modulate = Color.WHITE
	var cell := GuideArt.LIFE_CELL
	var sheet := GuideArt.life_sheet("pack")
	for i in count:
		var e := GuideArt.figure(sheet, GuideArt.cell_of(GuideArt.WAY_TOWARDS, 0, cell), GuideArt.LIFE_FOOT, _entry_of(i))
		# The camp's porter sheet, recoloured to the ash-red of the Legion's coats.
		e.modulate = RAIDER_TINT
		_pin(e, _entry_of(i))
		_world.layer.add_child(e)
		_enemies.append(e)
		e.set_meta("march", _march(e, cell))
	var tw := create_tween()
	var last := 0.0
	for beat: Dictionary in GuideRaidModel.beats(raid, home):
		var at := float(beat["at"])
		if at > last:
			tw.tween_interval(at - last)
		tw.tween_callback(_beat.bind(beat))
		last = at
	tw.tween_interval(GuideRaidModel.HOLD_S)
	tw.tween_callback(_raid_over)

## A raider's walk cycle, looping while it walks in: the frames step through and the picture is set at each one. Returns the tween.
func _march(e: Sprite2D, cell: Vector2) -> Tween:
	var frame := e.texture as AtlasTexture
	var tw := create_tween().set_loops()
	tw.tween_method(func(f: float) -> void: frame.region = GuideArt.cell_of(GuideArt.WAY_TOWARDS, int(f) % FRAMES, cell), 0.0, float(FRAMES), 0.6)
	return tw

## A raider reached its place: the walk stops and it stands, facing the wall.
func _arrive(e: Sprite2D) -> void:
	if e.has_meta("march"):
		(e.get_meta("march") as Tween).kill()
		e.remove_meta("march")
	(e.texture as AtlasTexture).region = GuideArt.cell_of(GuideArt.WAY_TOWARDS, 0, GuideArt.LIFE_CELL)

func _beat(beat: Dictionary) -> void:
	var index := int(beat["index"])
	match String(beat["kind"]):
		"enemy_walks":
			var e := _enemies[index]
			var tw := create_tween()
			tw.tween_method(func(p: Vector2) -> void: e.set_meta("world", p), e.get_meta("world") as Vector2, _stop_of(index), GuideRaidModel.WALK_S)
			tw.tween_callback(_arrive.bind(e))
		"enemy_falls":
			var f := _enemies[index]
			# A hit: a spark at the enemy that fades out at once.
			var spark := ColorRect.new()
			spark.color = SPARK
			spark.size = Vector2(26, 26)
			spark.position = f.position - Vector2(13, 60)
			_world.layer.add_child(spark)
			var sp := create_tween()
			sp.tween_property(spark, "modulate:a", 0.0, 0.4)
			sp.tween_callback(spark.queue_free)
			var tw := create_tween()
			tw.tween_property(f, "modulate", Color(1, 1, 1, 0), 0.35)
			tw.tween_callback(f.hide)
			# The defender who shot it flashes, so the player sees the wall hold.
			var d := _defenders[index % _home_drawn]
			var flash := create_tween()
			flash.tween_property(d, "modulate", SPARK, 0.12)
			flash.tween_property(d, "modulate", Color.WHITE, 0.25)
		"home_falls":
			# A home soldier the raiders brought down: he fades out where he stands.
			var h := _defenders[index]
			var fade := create_tween()
			fade.tween_property(h, "modulate", Color(1, 1, 1, 0), 0.4)
			fade.tween_callback(h.hide)

func _raid_over() -> void:
	_raid_running = false
	raid_finished.emit()

func _clear_enemies() -> void:
	for e in _enemies:
		e.queue_free()
	_enemies.clear()

## The outcome of the fight. A held wall: the survivors fall back, the settlers and defenders cheer, and confetti falls over the
## command post. A broken wall: nothing cheers; the card says so.
func play_outcome(held: bool) -> void:
	if _in_live():
		_world.live.raid_outcome(held)
		if held:
			_confetti()
		return
	if not held or _world == null or _world.layer == null:
		return
	for e in _enemies:
		if e.visible:
			var tw := e.create_tween().set_parallel(true)
			tw.tween_method(func(v: Vector2) -> void: e.set_meta("lift", v), Vector2.ZERO, Vector2(170, -110), 1.4)
			tw.tween_property(e, "modulate:a", 0.0, 1.4)
	for d in _defenders:
		if d.visible:
			_cheer(d)
	var at: Vector2 = _world.building_point("hq")
	for i in SETTLERS:
		var s := GuideArt.figure(GuideArt.life_sheet("worker"), GuideArt.cell_of(GuideArt.WAY_TOWARDS, 0, GuideArt.LIFE_CELL),
				GuideArt.LIFE_FOOT, at + Vector2(-70 + 70 * i, 70))
		_world.layer.add_child(s)
		_cheer(s)
	_confetti()

## Confetti over the command post: 2D bits that fall and fade (the 2D camp and the live one).
func _confetti() -> void:
	var at: Vector2 = _world.building_point("hq")
	for i in 30:
		var bit := Polygon2D.new()
		bit.polygon = PackedVector2Array([Vector2(-4, -3), Vector2(4, -3), Vector2(4, 3), Vector2(-4, 3)])
		bit.color = CONFETTI[i % CONFETTI.size()]
		bit.position = at + Vector2(randf_range(-90, 90), -40)
		_world.layer.add_child(bit)
		var ct := bit.create_tween().set_parallel(true)
		ct.tween_property(bit, "position", bit.position + Vector2(randf_range(-80, 80), randf_range(150, 230)), 2.2).set_trans(Tween.TRANS_QUAD)
		ct.tween_property(bit, "rotation", randf_range(-6.0, 6.0), 2.2)
		ct.tween_property(bit, "modulate:a", 0.0, 2.2).set_delay(1.2)
		ct.chain().tween_callback(bit.queue_free)

## A figure that bounces on the spot, as if cheering.
func _cheer(figure: Node2D) -> void:
	var tw := figure.create_tween().set_loops()
	# A pinned figure bobs by its lift (`_place` keeps it at its world point); any other bobs by its position.
	if figure.has_meta("world"):
		tw.tween_method(func(v: Vector2) -> void: figure.set_meta("lift", v), Vector2.ZERO, Vector2(0, -7), CHEER_S).set_trans(Tween.TRANS_SINE)
		tw.tween_method(func(v: Vector2) -> void: figure.set_meta("lift", v), Vector2(0, -7), Vector2.ZERO, CHEER_S).set_trans(Tween.TRANS_SINE)
		return
	var base := figure.position
	tw.tween_property(figure, "position", base + Vector2(0, -7), CHEER_S).set_trans(Tween.TRANS_SINE)
	tw.tween_property(figure, "position", base, CHEER_S).set_trans(Tween.TRANS_SINE)

## Puts a picture in the painting's light: a warm grade, a dust skirt on the ground and a soft contact shadow under its foot,
## both drawn as children so they move with the picture.
func _grade(pic: Sprite2D) -> void:
	pic.modulate = Color(0.97, 0.92, 0.82)
	var px := GuideArt.px_per_world()
	var skirt := _soft(56.0 * px, Color(0.62, 0.48, 0.30, 0.45))
	skirt.scale = Vector2(1.0, 0.36)
	skirt.z_index = -2
	pic.add_child(skirt)
	var shadow := _soft(38.0 * px, Color(0.10, 0.06, 0.03, 0.6))
	shadow.scale = Vector2(1.0, 0.4)
	shadow.z_index = -1
	pic.add_child(shadow)

## A disc whose colour fades to nothing at its rim: a soft shadow or a dust skirt, not a hard ellipse.
func _soft(radius: float, col: Color) -> Polygon2D:
	var pts := PackedVector2Array([Vector2.ZERO])
	var cols := PackedColorArray([col])
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
		cols.append(Color(col.r, col.g, col.b, 0.0))
	var d := Polygon2D.new()
	d.polygon = pts
	d.vertex_colors = cols
	return d

## The name of a pile, for the card when it is pressed.
func loot_name(item: String) -> String:
	return Loc.t("guide.loot.%s" % item) if GuideModel.LOOT.has(item) else item

func _process(_delta: float) -> void:
	# The base layer may come after the first guide state: the pictures are made, and their stage shown, once it exists.
	if not _pictures and _world != null and _world.layer != null:
		show_guide(_guide, _levels, _home)
	if is_visible_in_tree():
		_place()

## Where a world point shows on this screen: the base layer's offset and zoom, as the base view draws it.
func _screen_of(world: Vector2) -> Vector2:
	if _world == null or _world.layer == null:
		return Vector2(-1000, -1000)
	return _world.screen_point(world)

## Records a picture at a world point of the camp: `_place` keeps it there (see `_pinned`).
func _pin(node: Node2D, world: Vector2) -> void:
	node.set_meta("world", world)
	node.set_meta("lift", Vector2.ZERO)
	_pinned.append(node)

## Lays the pictures at their world points, the loot taps over their piles and the pointer over its plot. The pictures are in the
## base layer; in the live camp the layer's points are the 3D camp's, so this runs as the camera moves.
func _place() -> void:
	if _world == null or _world.layer == null:
		return
	var alive: Array[Node2D] = []
	for n in _pinned:
		if not is_instance_valid(n):
			continue
		alive.append(n)
		n.position = _world.stage_point(n.get_meta("world") as Vector2) + (n.get_meta("lift") as Vector2)
	_pinned = alive
	if _pointer != null and _pointer_of != "":
		_pointer.position = _world.plot_point(_pointer_of) + Vector2(0, -POINT_LIFT)
	for item: String in GuideModel.LOOT:
		var b: Button = _loot[item]
		b.size = Vector2(120, 56)
		b.position = _screen_of(loot_at(item)) - Vector2(b.size.x * 0.5, b.size.y * 0.5)
