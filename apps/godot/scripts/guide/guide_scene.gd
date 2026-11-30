class_name GuideScene
extends Control
## The pictures of the guided opening, drawn on the base itself: the loot piles, the sandbag wall, the defenders, the settlers and
## the raiders stand at world points of the camp (CampLayout's coordinates) in the base's own layer, so they pan and zoom with it.
## The taps are buttons on this screen that follow their world points. Display and input only; each decision is the model's or
## the server's.

signal loot_pressed(item: String)
signal house_pressed
signal raid_finished

## World points (the camp's painting px) where the opening's pieces stand.
const LOOT_AT := {"trees": Vector2(225, 560), "stones": Vector2(410, 600), "dirt": Vector2(250, 700), "water_can": Vector2(520, 690)}
const LOOT_PICTURE := {"trees": "pile_wood", "stones": "pile_stone", "dirt": "pile_dirt", "water_can": "pile_water"}
const WALL_START := Vector2(300, 760)
const WALL_RUNS := 3
const WALL_Y := 760.0
const DEFENDERS := 4
const ENEMY_START := Vector2(240, 120)
const SETTLER_FROM := Vector2(150, 820)
const SETTLERS := 3
const FIRST_DEFENDER_X := 0.5
const SEGMENT := 96.0
const SPARK := Color(1.0, 0.85, 0.35)
const SETTLER_WALK_S := 1.6
const FRAMES := 6

var _guide: Dictionary = {}
var _house: Button
var _loot: Dictionary = {}
var _world: BaseView
var _pictures := false
var _piles: Dictionary = {}
var _wall: Array[Sprite2D] = []
var _defenders: Array[Sprite2D] = []
var _enemies: Array[Sprite2D] = []
var _raid_running := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_house = Button.new()
	_house.pressed.connect(func() -> void: house_pressed.emit())
	add_child(_house)
	for item: String in GuideModel.LOOT:
		# The pile is the picture; the button is the tap, flat, with its name under the pile.
		var b := Button.new()
		b.flat = true
		b.pressed.connect(func() -> void: loot_pressed.emit(item))
		add_child(b)
		_loot[item] = b

## The base view whose layer the pictures stand in. Called once; the pictures are made when the base is built.
func attach_world(view: BaseView) -> void:
	_world = view

## Makes the world pictures once the base layer exists. Does nothing before that, or after.
func _ensure_pictures() -> void:
	if _pictures or _world == null or _world.layer == null:
		return
	_pictures = true
	for item: String in LOOT_AT:
		var p := GuideArt.piece(LOOT_PICTURE[item], LOOT_AT[item])
		_world.layer.add_child(p)
		_piles[item] = p
	var segments := WALL_RUNS
	for i in segments:
		var at := WALL_START + Vector2(SEGMENT * (i + 0.5), 0.0)
		# The middle run is the gate; the last run turns the corner.
		var name := "wall_segment"
		if i == WALL_RUNS / 2:
			name = "wall_gate"
		elif i == WALL_RUNS - 1:
			name = "wall_corner"
		var p := GuideArt.piece(name, at)
		_world.layer.add_child(p)
		_wall.append(p)
	var guard := GuideArt.life_sheet("guard")
	for i in DEFENDERS:
		var at := WALL_START + Vector2(SEGMENT * (FIRST_DEFENDER_X + 0.8 * i), -30.0)
		var d := GuideArt.figure(guard, GuideArt.cell_of(GuideArt.WAY_AWAY, 0, GuideArt.LIFE_CELL), GuideArt.LIFE_FOOT, at)
		d.visible = false
		_world.layer.add_child(d)
		_defenders.append(d)

## Shows the guide's stage: the loot piles still to take, the house (tappable on its step), the wall once its step is done.
## Keeps a raid that is playing.
func show_guide(guide: Dictionary) -> void:
	_guide = guide
	_ensure_pictures()
	for item: String in GuideModel.LOOT:
		var b: Button = _loot[item]
		b.text = _loot_name(item)
		var left := GuideModel.is_active(guide) and GuideModel.stage(guide) == "loot" and not GuideModel.loot_collected(guide, item)
		b.visible = left
		b.disabled = not GuideModel.can_tap_loot(guide, item)
		_hint(b, b.visible and not b.disabled)
		if _piles.has(item):
			(_piles[item] as Sprite2D).visible = left
	_house.text = Loc.t("building.hq.name")
	_house.visible = GuideModel.is_active(guide)
	_house.disabled = not GuideModel.can_tap_house(guide)
	var walled := GuideModel.passed(guide, "wall")
	for p in _wall:
		p.visible = walled
	for d in _defenders:
		d.visible = walled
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

## Settlers walk from the road into the command post and go in. Plays once, when the housing is built.
func play_housing() -> void:
	_ensure_pictures()
	if _world == null or _world.layer == null:
		return
	var door := _world.building_point("hq")
	for i in SETTLERS:
		var s := GuideArt.figure(GuideArt.life_sheet("farmer"), GuideArt.cell_of(GuideArt.WAY_TOWARDS, 0, GuideArt.LIFE_CELL),
				GuideArt.LIFE_FOOT, SETTLER_FROM + Vector2(i * 22.0, 0.0))
		_world.layer.add_child(s)
		var tw := create_tween()
		tw.tween_interval(0.35 * i)
		tw.tween_property(s, "position", door, SETTLER_WALK_S)
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
		tw.tween_callback(s.queue_free)

## The scripted raid: the enemies come down the road and fall at the wall; then `raid_finished`. Does nothing while it plays.
func play_raid() -> void:
	if _raid_running:
		return
	_ensure_pictures()
	_raid_running = true
	_clear_enemies()
	for d in _defenders:
		d.visible = true
	var cell := GuideArt.raider_cell()
	var sheet := GuideArt.raider_sheet()
	for i in GuideRaidModel.ENEMIES:
		var e := GuideArt.figure(sheet, GuideArt.cell_of(GuideArt.WAY_TOWARDS, 0, cell), GuideArt.raider_foot(), _stop_of(i) + ENEMY_START)
		_world.layer.add_child(e)
		_enemies.append(e)
		_march(e, cell)
	var tw := create_tween()
	var last := 0.0
	for beat: Dictionary in GuideRaidModel.beats():
		var at := float(beat["at"])
		if at > last:
			tw.tween_interval(at - last)
		tw.tween_callback(_beat.bind(beat))
		last = at
	tw.tween_interval(GuideRaidModel.STEP_S)
	tw.tween_callback(_raid_over)

## Where an enemy stops in front of the wall: three to a row, the rows a little further out, so the crowd reads in depth.
func _stop_of(index: int) -> Vector2:
	return Vector2(WALL_START.x + SEGMENT * (0.8 + 0.9 * float(index % 3)), WALL_Y + 44.0 + 24.0 * float(index / 3))

## An enemy's walk cycle, looping while it runs in: the frames step through and the picture is set at each one.
func _march(e: Sprite2D, cell: Vector2) -> void:
	var frame := e.texture as AtlasTexture
	var tw := create_tween().set_loops()
	tw.tween_method(func(f: float) -> void: frame.region = GuideArt.cell_of(GuideArt.WAY_TOWARDS, int(f) % FRAMES, cell), 0.0, float(FRAMES), 0.6)

func _beat(beat: Dictionary) -> void:
	var index := int(beat["index"])
	match String(beat["kind"]):
		"enemy_walks":
			var e := _enemies[index]
			var tw := create_tween()
			tw.tween_property(e, "position", _stop_of(index) + Vector2(0, 0), GuideRaidModel.STEP_S)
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
			var d := _defenders[index % _defenders.size()]
			var flash := create_tween()
			flash.tween_property(d, "modulate", SPARK, 0.12)
			flash.tween_property(d, "modulate", Color.WHITE, 0.25)

func _raid_over() -> void:
	_raid_running = false
	raid_finished.emit()

func _clear_enemies() -> void:
	for e in _enemies:
		e.queue_free()
	_enemies.clear()

## The house grows into the command post: it swells, then settles, over `seconds`.
func turn_house(seconds: float) -> void:
	_house.pivot_offset = _house.size * 0.5
	var tw := create_tween()
	tw.tween_property(_house, "scale", Vector2(1.25, 1.25), seconds * 0.5).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_house, "scale", Vector2.ONE, seconds * 0.5)

func _loot_name(item: String) -> String:
	match item:
		"trees":
			return Loc.t("guide.loot.trees")
		"stones":
			return Loc.t("guide.loot.stones")
		"dirt":
			return Loc.t("guide.loot.dirt")
		"water_can":
			return Loc.t("guide.loot.water_can")
	return item

func _process(_delta: float) -> void:
	# The base layer may come after the first guide state: the pictures are made, and their stage shown, once it exists.
	if not _pictures and _world != null and _world.layer != null:
		show_guide(_guide)
	if is_visible_in_tree():
		_place()

## Where a world point shows on this screen: the base layer's offset and zoom, as the base view draws it.
func _screen_of(world: Vector2) -> Vector2:
	if _world == null or _world.layer == null:
		return Vector2(-1000, -1000)
	return _world.layer.offset + world * _world.layer.scale

## Lays the tap buttons over their world points. The pictures themselves are in the base layer and need no placing here.
func _place() -> void:
	if _world != null and _world.layer != null and GuideModel.is_active(_guide):
		var house := _screen_of(_world.building_point("hq"))
		_house.size = Vector2(120, 44)
		_house.position = house - _house.size * 0.5
	for item: String in GuideModel.LOOT:
		var b: Button = _loot[item]
		b.size = Vector2(120, 56)
		b.position = _screen_of(LOOT_AT[item]) - Vector2(b.size.x * 0.5, b.size.y * 0.25)
