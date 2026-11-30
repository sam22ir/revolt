class_name GuideScene
extends Control
## The pictures of the guided opening over the base: the loot piles and the command post to tap, the homes settlers walk into,
## the sandbag wall, and the raid's enemies. Display and input only; each decision is the model's or the server's. Positions are
## fractions of the screen, so the scene keeps its shape at any phone size.

signal loot_pressed(item: String)
signal house_pressed
signal raid_finished

const HOUSE_AT := Vector2(0.5, 0.21)
const LOOT_AT := {"trees": Vector2(0.22, 0.27), "stones": Vector2(0.78, 0.27), "dirt": Vector2(0.22, 0.46), "water_can": Vector2(0.78, 0.46)}
const WALL_Y := 0.60
const WALL_FROM := 0.14
const WALL_TO := 0.86
const WALL_ROWS := 3
const WALL_COLS := 9
const DEFENDERS := 4
const SAND := Color(0.83, 0.73, 0.52)
const SAND_SHADE := Color(0.55, 0.46, 0.30)
const SETTLER := Color(0.20, 0.16, 0.12)
const ENEMY := Color(0.48, 0.08, 0.07)
const ENEMY_EDGE := Color(0.12, 0.02, 0.02)
const DEFENDER := Color(0.30, 0.36, 0.22)
const DEFENDER_EDGE := Color(0.10, 0.12, 0.06)
const FLASH := Color(1.0, 0.85, 0.35)
const SETTLERS := 3

var _guide: Dictionary = {}
var _house: Button
var _loot: Dictionary = {}
var _home: ColorRect
var _bags: Array[Panel] = []
var _enemies: Array[Panel] = []
var _defenders: Array[Panel] = []
var _raid_running := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_house = Button.new()
	_house.pressed.connect(func() -> void: house_pressed.emit())
	add_child(_house)
	_home = ColorRect.new()
	_home.color = SAND_SHADE
	_home.size = Vector2(96, 66)
	_home.visible = false
	add_child(_home)
	for item: String in GuideModel.LOOT:
		var b := Button.new()
		b.pressed.connect(func() -> void: loot_pressed.emit(item))
		add_child(b)
		_loot[item] = b
	for i in WALL_ROWS * WALL_COLS:
		var bag := Panel.new()
		bag.add_theme_stylebox_override("panel", _shape(SAND, SAND_SHADE, 7))
		bag.visible = false
		add_child(bag)
		_bags.append(bag)
	for i in DEFENDERS:
		var d := Panel.new()
		d.add_theme_stylebox_override("panel", _shape(DEFENDER, DEFENDER_EDGE, 4))
		d.size = Vector2(40, 72)
		d.visible = false
		add_child(d)
		_defenders.append(d)
	resized.connect(_place)
	_place()

## Shows the guide's stage: the loot piles still to take, the house (tappable on its step), the homes once housing is done and
## the wall once its step is done. Keeps a raid that is playing.
func show_guide(guide: Dictionary) -> void:
	_guide = guide
	for item: String in GuideModel.LOOT:
		var b: Button = _loot[item]
		b.text = _loot_name(item)
		b.visible = GuideModel.is_active(guide) and GuideModel.stage(guide) == "loot" and not GuideModel.loot_collected(guide, item)
		b.disabled = not GuideModel.can_tap_loot(guide, item)
		_hint(b, b.visible and not b.disabled)
	_house.text = Loc.t("building.hq.name")
	_house.visible = GuideModel.is_active(guide)
	_house.disabled = not GuideModel.can_tap_house(guide)
	_home.visible = GuideModel.passed(guide, "housing") or GuideModel.passed(guide, "supplies")
	for bag in _bags:
		bag.visible = GuideModel.passed(guide, "wall")
	for d in _defenders:
		d.visible = GuideModel.passed(guide, "wall")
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

## Settlers walk from the edge into the new homes, then go in and are gone. Plays once, when the housing is built.
func play_housing() -> void:
	for i in SETTLERS:
		var s := ColorRect.new()
		s.color = SETTLER
		s.size = Vector2(20, 34)
		add_child(s)
		s.position = Vector2(size.x * 0.08 + i * 30.0, size.y * 0.84)
		var tw := create_tween()
		tw.tween_interval(0.35 * i)
		tw.tween_property(s, "position", _at(HOUSE_AT) - Vector2(4, 0), 1.6)
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
		tw.tween_callback(s.queue_free)

## The scripted raid: the enemies come in from the right and fall at the wall; then `raid_finished`. Does nothing while it plays.
func play_raid() -> void:
	if _raid_running:
		return
	_raid_running = true
	_clear_enemies()
	for d in _defenders:
		d.visible = true
	for i in GuideRaidModel.ENEMIES:
		var e := Panel.new()
		e.add_theme_stylebox_override("panel", _shape(ENEMY, ENEMY_EDGE, 6))
		e.size = Vector2(58, 88)
		e.position = Vector2(size.x * 1.08, _raid_row(i))
		add_child(e)
		_enemies.append(e)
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

## The row an enemy marches in, so the crowd reads as several men and not one blob (three rows in front of the wall).
func _raid_row(index: int) -> float:
	return size.y * WALL_Y - 70.0 - float(index % 3) * 60.0

func _beat(beat: Dictionary) -> void:
	var index := int(beat["index"])
	match String(beat["kind"]):
		"enemy_walks":
			var e := _enemies[index]
			# The second and third rows of men stand a little behind the first, so the crowd reads in depth.
			var stop := Vector2(size.x * (WALL_TO + 0.01 + 0.06 * float(index / 3)), _raid_row(index))
			create_tween().tween_property(e, "position", stop, GuideRaidModel.STEP_S)
		"enemy_falls":
			var f := _enemies[index]
			# A hit: a spark at the enemy that fades out at once.
			var spark := ColorRect.new()
			spark.color = FLASH
			spark.size = Vector2(34, 34)
			spark.position = f.position + Vector2(12, 20)
			add_child(spark)
			var sp := create_tween()
			sp.tween_property(spark, "modulate:a", 0.0, 0.4)
			sp.tween_callback(spark.queue_free)
			var tw := create_tween()
			tw.tween_property(f, "modulate", Color(1, 1, 1, 0), 0.35)
			tw.tween_callback(f.hide)
			# The defender who shot it flashes, so the player sees the wall hold.
			var d := _defenders[index % _defenders.size()]
			var flash := create_tween()
			flash.tween_property(d, "modulate", FLASH, 0.12)
			flash.tween_property(d, "modulate", Color.WHITE, 0.25)

func _raid_over() -> void:
	_raid_running = false
	raid_finished.emit()

## A bordered, rounded block: the sandbags, the enemies and the defenders are all built from it.
func _shape(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 2
	box.shadow_offset = Vector2(0, 2)
	return box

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

func _at(fraction: Vector2) -> Vector2:
	return size * fraction

## Lays the pieces out from the scene's size (phone and desktop alike).
func _place() -> void:
	var house := _at(HOUSE_AT)
	_house.size = Vector2(120, 44)
	_house.position = house - _house.size * 0.5
	_home.position = house + Vector2(-_home.size.x * 0.5, 14)
	for item: String in GuideModel.LOOT:
		var b: Button = _loot[item]
		b.size = Vector2(112, 40)
		b.position = _at(LOOT_AT[item]) - b.size * 0.5
	# The sandbags fill the wall's span in rows: each bag is a slightly flattened block, as the rendered sandbag lines are.
	# Stacked sandbags across the camp's front: each row is offset by half a bag, so the joints break like real sacks.
	var from := size.x * WALL_FROM
	var bag := Vector2(size.x * (WALL_TO - WALL_FROM) / WALL_COLS, 0.0)
	bag.y = bag.x * 0.5
	for i in _bags.size():
		var row := i / WALL_COLS
		var col := i % WALL_COLS
		var shift := bag.x * 0.5 if row % 2 == 1 else 0.0
		_bags[i].size = bag - Vector2(2, 2)
		_bags[i].position = Vector2(from + col * bag.x + shift, size.y * WALL_Y + row * bag.y)
	for i in _defenders.size():
		_defenders[i].position = Vector2(size.x * (0.30 + 0.12 * i), size.y * WALL_Y - 70.0)
