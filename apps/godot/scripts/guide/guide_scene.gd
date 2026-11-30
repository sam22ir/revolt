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
## Free ground round the house, clear of the building labels (checked on the web build at 375x812).
## World points on the painted ground: the dusty plaza, the sand yard by the hero hall and the open ground by the academy road.
## Converted from the 375x812 web build's grid (world x = css x * 2.048, world y = css y * 2.048 - 193.5).
const LOOT_AT := {"trees": Vector2(246, 574), "stones": Vector2(379, 667), "dirt": Vector2(256, 732), "water_can": Vector2(307, 686)}
## The small house is drawn over the command post: its footprint sits this far from the building point, measured on the web build.
const HOUSE_NUDGE := Vector2(70, 40)
const CONFETTI := [Color("eac9a0"), Color("b5532d"), Color("74704f"), Color("e8dcc0"), Color("5f7a3a")]
const CHEER_S := 0.28
const FLAG := Color("b5532d")
## The camp's own painted stills stand for the piles: the same pipeline and scale as the camp's stock.
const LOOT_SCALE := 1.8
const LOOT_STILL := {"trees": "crates_big", "stones": "sacks_big", "dirt": "sacks_small", "water_can": "chest_small"}
const WALL_START := Vector2(307, 474)
const WALL_RUNS := 2
const WALL_Y := 474.0
const DEFENDERS := 4
const ENEMY_START := Vector2(240, 120)
const SETTLER_FROM := Vector2(150, 640)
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
var _house_art: Sprite2D
var _house_turned := false
var _arrows: Dictionary = {}
var _wall_shown := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_house = Button.new()
	_house.pressed.connect(func() -> void: house_pressed.emit())
	add_child(_house)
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

## Makes the world pictures once the base layer exists. Does nothing before that, or after.
func _ensure_pictures() -> void:
	if _pictures or _world == null or _world.layer == null:
		return
	_pictures = true
	for item: String in LOOT_AT:
		# A small arrow over the pile bobs while it can be tapped.
		var arrow := Polygon2D.new()
		arrow.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(0, 18)])
		arrow.color = Color(1.0, 0.92, 0.7, 0.95)
		arrow.position = LOOT_AT[item] + Vector2(0, -66)
		_world.layer.add_child(arrow)
		_arrows[item] = arrow
		var tw := arrow.create_tween().set_loops()
		tw.tween_property(arrow, "position:y", LOOT_AT[item].y - 58, 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(arrow, "position:y", LOOT_AT[item].y - 66, 0.45).set_trans(Tween.TRANS_SINE)
		var p := GuideArt.still(LOOT_STILL[item], LOOT_AT[item])
		# Drawn larger than the camp's stock so the pile reads at phone size.
		p.scale *= LOOT_SCALE
		_grade(p)
		_world.layer.add_child(p)
		_piles[item] = p
	# The small house covers the command post until the player turns it: then it falls away and the command post shows.
	_house_art = GuideArt.piece("hq_house", _world.building_point("hq") + HOUSE_NUDGE)
	_world.layer.add_child(_house_art)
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
		_grade(p)
		_world.layer.add_child(p)
		_wall.append(p)
	var guard := GuideArt.life_sheet("guard")
	for i in DEFENDERS:
		var at := WALL_START + Vector2(SEGMENT * (FIRST_DEFENDER_X + 0.8 * i), -30.0)
		var d := GuideArt.figure(guard, GuideArt.cell_of(GuideArt.WAY_AWAY, 0, GuideArt.LIFE_CELL), GuideArt.LIFE_FOOT, at)
		_grade(d)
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
		b.text = ""
		var left := GuideModel.is_active(guide) and GuideModel.stage(guide) == "loot" and not GuideModel.loot_collected(guide, item)
		b.visible = left
		b.disabled = not GuideModel.can_tap_loot(guide, item)
		_hint(b, b.visible and not b.disabled)
		if _piles.has(item):
			(_piles[item] as Sprite2D).visible = left
			(_arrows[item] as Polygon2D).visible = left
	_house.text = Loc.t("building.hq.name")
	_house.visible = GuideModel.is_active(guide)
	_house.disabled = not GuideModel.can_tap_house(guide)
	_house_art.visible = GuideModel.is_active(guide) and not _house_turned and (GuideModel.stage(guide) == "loot" or GuideModel.stage(guide) == "hq")
	var walled := GuideModel.passed(guide, "wall")
	if walled and not _wall_shown:
		_wall_shown = true
		_build_wall()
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

## The small house falls in on itself in dust, and the command post shows with its flag raised. Over `seconds`.
func turn_house(seconds: float) -> void:
	_house_turned = true
	if _house_art != null:
		var tw := create_tween().set_parallel(true)
		var base := _house_art.scale
		tw.tween_property(_house_art, "scale", Vector2(base.x * 1.04, base.y * 0.05), seconds * 0.6).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(_house_art, "modulate:a", 0.0, seconds * 0.6)
		tw.chain().tween_callback(_house_art.hide)
	var at: Vector2 = (_world.building_point("hq") + HOUSE_NUDGE) if _world != null else Vector2.ZERO
	_dust(at, seconds)
	_raise_flag(at, seconds)
	_house.pivot_offset = _house.size * 0.5
	var pulse := create_tween()
	pulse.tween_property(_house, "scale", Vector2(1.25, 1.25), seconds * 0.5).set_trans(Tween.TRANS_BACK)
	pulse.tween_property(_house, "scale", Vector2.ONE, seconds * 0.5)

## Dust puffs at the foot of the house: pale discs that spread and fade.
func _dust(at: Vector2, seconds: float) -> void:
	if _world == null or _world.layer == null:
		return
	for i in 5:
		var puff := _disc(at + Vector2(-60 + 30 * i, 8 + (i % 2) * 6), 26.0, Color(0.85, 0.78, 0.62, 0.7))
		_world.layer.add_child(puff)
		var tw := puff.create_tween().set_parallel(true)
		tw.tween_property(puff, "scale", Vector2(2.2, 1.6), seconds)
		tw.tween_property(puff, "modulate:a", 0.0, seconds)
		tw.chain().tween_callback(puff.queue_free)

## A pole and a flag on the command post's roof, the flag hauled up the pole.
func _raise_flag(at: Vector2, seconds: float) -> void:
	if _world == null or _world.layer == null:
		return
	var top := at + Vector2(0, -150)
	var pole := Polygon2D.new()
	pole.polygon = PackedVector2Array([Vector2(-2, 0), Vector2(2, 0), Vector2(2, -70), Vector2(-2, -70)])
	pole.color = Color("3d2e26")
	pole.position = top
	_world.layer.add_child(pole)
	var flag := Polygon2D.new()
	flag.polygon = PackedVector2Array([Vector2(0, 0), Vector2(46, 8), Vector2(0, 18)])
	flag.color = FLAG
	flag.position = top + Vector2(2, -70)
	flag.scale = Vector2(1, 0)
	_world.layer.add_child(flag)
	var tw := flag.create_tween()
	tw.tween_interval(seconds * 0.4)
	tw.tween_property(flag, "scale", Vector2.ONE, seconds * 0.6).set_trans(Tween.TRANS_BACK)

## The victory: the survivors fall back, the settlers and defenders cheer, and confetti falls over the command post.
func play_victory() -> void:
	if _world == null or _world.layer == null:
		return
	for e in _enemies:
		if e.visible:
			var tw := e.create_tween().set_parallel(true)
			tw.tween_property(e, "position", e.position + Vector2(170, -110), 1.4)
			tw.tween_property(e, "modulate:a", 0.0, 1.4)
	for d in _defenders:
		_cheer(d)
	var at: Vector2 = _world.building_point("hq")
	for i in SETTLERS:
		var s := GuideArt.figure(GuideArt.life_sheet("worker"), GuideArt.cell_of(GuideArt.WAY_TOWARDS, 0, GuideArt.LIFE_CELL),
				GuideArt.LIFE_FOOT, at + Vector2(-70 + 70 * i, 70))
		_world.layer.add_child(s)
		_cheer(s)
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
	var base := figure.position
	var tw := figure.create_tween().set_loops()
	tw.tween_property(figure, "position", base + Vector2(0, -7), CHEER_S).set_trans(Tween.TRANS_SINE)
	tw.tween_property(figure, "position", base, CHEER_S).set_trans(Tween.TRANS_SINE)

## The wall goes up course by course: each run rises out of the ground, one after another, when the step is passed.
func _build_wall() -> void:
	for i in _wall.size():
		var p := _wall[i]
		var base := p.scale
		p.visible = true
		p.scale = Vector2(base.x, 0.0)
		var tw := p.create_tween()
		tw.tween_interval(0.25 * i)
		tw.tween_property(p, "scale", base, 0.5).set_trans(Tween.TRANS_BACK)
	for d in _defenders:
		d.modulate.a = 0.0
		var dt := d.create_tween()
		dt.tween_interval(0.9)
		dt.tween_property(d, "modulate:a", 1.0, 0.4)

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

## A flat round picture: a disc of `radius` world px at `at`.
func _disc(at: Vector2, radius: float, col: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	var d := Polygon2D.new()
	d.polygon = pts
	d.color = col
	d.position = at
	return d

## The name of a pile, for the card when it is pressed.
func loot_name(item: String) -> String:
	return _loot_name(item)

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
		b.position = _screen_of(LOOT_AT[item]) - Vector2(b.size.x * 0.5, b.size.y * 0.5)
