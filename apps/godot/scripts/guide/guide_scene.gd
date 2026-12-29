class_name GuideScene
extends Control
## The pictures of the guided opening, drawn on the base itself: the loot piles, the pointer over the building a step points at and
## the glow round it stand at world points of the camp (CampLayout's coordinates) in the base's own layer, so they pan and zoom
## with it. The first raid is fought in BattleScene (in the live 3D camp, by its own figures). The loot taps are buttons on this screen that follow their world points. Display and input
## only; each decision is the model's or the server's.

signal loot_pressed(item: String)
signal raid_finished
## The building the step points at was tapped: on its walls, its plot, or the arrow over it.
signal target_pressed(id: String)

## Where the piles stand, in the painted camp's world units: on open ground between the barracks, armory and academy plots, a pile-width apart,
## so one view shows all three above the instruction card (the camp pans to them: _frame_step).
const LOOT_AT := {"crates": Vector2(314, 444), "sacks": Vector2(440, 470), "strongbox": Vector2(362, 566)}
## The same piles in the live 3D camp's painting space (its models stand where the 3D layout put them, tools/blender/camp_live_export.py).
const LOOT_AT_LIVE := {"crates": Vector2(470, 900), "sacks": Vector2(820, 1050), "strongbox": Vector2(560, 1110)}
const CONFETTI := [Color("eac9a0"), Color("b5532d"), Color("74704f"), Color("e8dcc0"), Color("5f7a3a")]
const CHEER_S := 0.28
## The camp's own painted stills stand for the piles: the same pipeline and scale as the camp's stock.
const LOOT_SCALE := 1.3
const LOOT_STILL := {"crates": "crates_big", "sacks": "sacks_big", "strongbox": "chest_small"}
const SETTLERS := 3
## The arrow stands this far over what it points at (world units) and bobs by BOB in BOB_S; it is ARROW_H high.
const POINT_LIFT := 10.0
const BOB := 12.0
const BOB_S := 0.45
const ARROW_H := 34.0
const GLOW := Color(1.0, 0.86, 0.42)
## The height the instruction card takes at the bottom of the screen (px): a framed step keeps its points clear of it.
const CARD_PX := 620.0

var _guide: Dictionary = {}
var _levels: Dictionary = {}
var _loot: Dictionary = {}
var _world: BaseView
var _pictures := false
var _piles: Dictionary = {}
## The infantry at home as the overlay last gave it (the pictures are shown again with it).
var _home := GuideRaidModel.MAX_HOME
var _arrows: Dictionary = {}
## The pointer over the plot the step points at (its own node, so it bobs and moves as one), and the building it points at.
var _pointer: Node2D
var _pointer_of := ""
## The glow round the building the step points at.
var _ring := Line2D.new()
## Pictures that stand at a world point of the camp (`world` meta) with a lift on top (`lift` meta): `_place` keeps them there as
## the camp moves (the live 3D camp moves its ground under them). Freed ones are dropped.
var _pinned: Array[Node2D] = []
## What the camp was last panned to show (the loot, or a building to build), so a step is framed once and the player's own panning is
## left alone after it.
var _framed_for := ""

## The tap over the building the step points at. Off while its card is up or the builders work.
var _target_tap := Button.new()
## Set by the overlay while a building's card is up.
var taps_off := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for style in ["normal", "hover", "pressed", "focus", "disabled"]:
		_target_tap.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_target_tap.focus_mode = Control.FOCUS_NONE
	_target_tap.visible = false
	_target_tap.pressed.connect(func() -> void: target_pressed.emit(_pointer_of))
	add_child(_target_tap)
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
	return (LOOT_AT_LIVE if in_live() else LOOT_AT)[item]

## Whether the pictures stand in the live 3D camp (its piles are 3D models).
func in_live() -> bool:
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
		arrow.add_child(shape)
		_pin(arrow, loot_at(item))
		_world.layer.add_child(arrow)
		_arrows[item] = arrow
		# Clear over the pile's top, and in front of every pile.
		arrow.z_index = 2
		_bob(shape, -(GuideArt.still_height(LOOT_STILL[item]) * LOOT_SCALE + POINT_LIFT) if not in_live() else -52.0)
		# The live camp draws the pile as a 3D model (CampLiveView), so no flat picture is made there.
		if in_live():
			continue
		var p := GuideArt.still(LOOT_STILL[item], loot_at(item))
		# A little larger than the camp's stock so the pile reads at phone size (not so large it dwarfs the soldiers).
		p.scale *= LOOT_SCALE
		_grade(p)
		_pin(p, loot_at(item))
		_world.layer.add_child(p)
		_piles[item] = p
	_ring.closed = true
	_ring.width = 5.0
	_ring.joint_mode = Line2D.LINE_JOINT_ROUND
	_ring.default_color = GLOW
	_ring.visible = false
	_world.layer.add_child(_ring)
	var glow := _ring.create_tween().set_loops()
	glow.tween_property(_ring, "modulate:a", 0.25, 0.6).set_trans(Tween.TRANS_SINE)
	glow.tween_property(_ring, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	_pointer = Node2D.new()
	_pointer.visible = false
	_pointer.z_index = 2
	var tip := _arrow_shape()
	_pointer.add_child(tip)
	_world.layer.add_child(_pointer)
	_bob(tip, 0.0)

func _bob(shape: Node2D, top: float) -> void:
	shape.position.y = top
	var tw := shape.create_tween().set_loops()
	tw.tween_property(shape, "position:y", top - BOB, BOB_S).set_trans(Tween.TRANS_SINE)
	tw.tween_property(shape, "position:y", top, BOB_S).set_trans(Tween.TRANS_SINE)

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
			# The building and the arrow over it, both in sight.
			points.append(CampLayout.plot_centre(key))
			points.append(_tip_over(key) - Vector2(0, ARROW_H + BOB))
			# And its name, under it.
			points.append(CampLayout.label_at(key, 1) + Vector2(0, 34))
	if key == "" or key == _framed_for or points.is_empty():
		return
	if _world.frame_points(points, CARD_PX):
		_framed_for = key

## Shows the guide's stage: the loot piles still to take and the pointer over the building the step points at. `levels` are the
## building levels, `infantry` the infantry at home; `waiting` while the builders are at work on the target: nothing to tap then.
func show_guide(guide: Dictionary, levels: Dictionary = {}, infantry: int = GuideRaidModel.MAX_HOME, waiting := false) -> void:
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
		b.visible = left and not in_live()
		b.disabled = not GuideModel.can_tap_loot(guide, item)
		_hint(b, b.visible and not b.disabled)
		if _world != null:
			_world.set_loot_shown(item, left)
		if _piles.has(item):
			(_piles[item] as Sprite2D).visible = left
		if _arrows.has(item):
			(_arrows[item] as Node2D).visible = left
	# The sandbag wall stands from the watchtower step on (GDD 4.11: the wall's row and the tower), in the live camp.
	if _world != null:
		_world.set_wall_shown((GuideModel.is_active(guide) and GuideModel.stage(guide) == "wall") or GuideModel.passed(guide, "wall"))
	var target := GuideModel.target(guide, levels)
	_pointer_of = target
	if _pointer != null:
		_pointer.visible = target != "" and not waiting
		_ring.visible = _pointer.visible and not in_live()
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

## The arrow over a pile or a building: gold with a dark rim, so it reads on the sand, the rock and the trees. Its tip is at the
## holder's place; the holder moves as one (the arrows bob by their shape's position).
func _arrow_shape() -> Node2D:
	var holder := Node2D.new()
	var rim := Polygon2D.new()
	rim.polygon = PackedVector2Array([Vector2(-13, -ARROW_H - 4), Vector2(13, -ARROW_H - 4), Vector2(13, -21), Vector2(27, -21), Vector2(0, 7), Vector2(-27, -21), Vector2(-13, -21)])
	rim.color = Color(0.17, 0.10, 0.05)
	holder.add_child(rim)
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array([Vector2(-9, -ARROW_H), Vector2(9, -ARROW_H), Vector2(9, -17), Vector2(18, -17), Vector2(0, 1), Vector2(-18, -17), Vector2(-9, -17)])
	shape.color = GLOW
	holder.add_child(shape)
	return holder

## The point just over the building's top, in the painted camp's world units.
func _tip_over(id: String) -> Vector2:
	var box := Rect2(CampLayout.plot_centre(id), Vector2.ZERO)
	for p in _world.outline_of(id):
		box = box.expand(p)
	return Vector2(box.get_center().x, box.position.y - POINT_LIFT)

## What counts as a tap on the building, on this screen: from the arrow's top to the ground's near edge, a finger wider on each side.
func _tap_box(id: String) -> Rect2:
	var world := Rect2(_tip_over(id) - Vector2(0, ARROW_H + BOB), Vector2.ZERO)
	for p in _world.outline_of(id):
		world = world.expand(p)
	var box := Rect2(_screen_of(world.position), Vector2.ZERO).expand(_screen_of(world.end))
	return box.grow(24.0)

## "+330" with its picture, rising from a pile that was just taken.
func show_gain(item: String, resource: String, amount: String) -> void:
	var chip := UiKit.cost_chip(resource, "+" + amount, false)
	add_child(chip)
	chip.position = _screen_of(loot_at(item)) - Vector2(chip.get_combined_minimum_size().x * 0.5, 90.0)
	var tw := chip.create_tween()
	tw.tween_property(chip, "position:y", chip.position.y - 130.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(chip, "modulate:a", 0.0, 0.4).set_delay(0.7)
	tw.tween_callback(chip.queue_free)

## The first raid in the live 3D camp, with its own figures; `raid_finished` when it is over. The painted camp fights it in BattleScene.
func play_live_raid(raid: Dictionary, home: int) -> void:
	_world.live.raid_played.connect(func() -> void: raid_finished.emit(), CONNECT_ONE_SHOT)
	_world.live.play_raid(raid, home)

## Back in the camp after the fight. It held: the people cheer and confetti falls over the command post. It did not: nothing cheers; the
## card says so.
func play_outcome(held: bool) -> void:
	if in_live():
		_world.live.raid_outcome(held)
		if held:
			_confetti()
		return
	if not held or _world == null or _world.layer == null:
		return
	_world.frame_points(PackedVector2Array([CampLayout.plot_centre("hq")]), CARD_PX)
	var at: Vector2 = _world.building_point("hq")
	for i in SETTLERS:
		var s := GuideArt.figure("worker", "work", GuideArt.WAY_TOWARDS, at + Vector2(-70 + 70 * i, 70))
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
	var px := GuideArt.PX_PER_WORLD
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
		_pointer.position = _world.stage_point(_tip_over(_pointer_of)) if not in_live() else _world.plot_point(_pointer_of) + Vector2(0, -150)
		if _ring.visible:
			_ring.points = _world.outline_of(_pointer_of)
			_target_tap.position = _tap_box(_pointer_of).position
			_target_tap.size = _tap_box(_pointer_of).size
	_target_tap.visible = _ring.visible and not taps_off
	for item: String in GuideModel.LOOT:
		var b: Button = _loot[item]
		b.size = Vector2(220, 200)
		b.position = _screen_of(loot_at(item)) - Vector2(b.size.x * 0.5, b.size.y * 0.72)
