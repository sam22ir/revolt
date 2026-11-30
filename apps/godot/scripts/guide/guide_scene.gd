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
const WALL_ROWS := 2
const WALL_COLS := 10
const SAND := Color(0.83, 0.73, 0.52)
const SAND_SHADE := Color(0.55, 0.46, 0.30)
const SETTLER := Color(0.20, 0.16, 0.12)
const ENEMY := Color(0.62, 0.18, 0.14)
const SETTLERS := 3

var _guide: Dictionary = {}
var _house: Button
var _loot: Dictionary = {}
var _home: ColorRect
var _bags: Array[ColorRect] = []
var _enemies: Array[ColorRect] = []
var _raid_running := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_house = Button.new()
	_house.pressed.connect(func() -> void: house_pressed.emit())
	add_child(_house)
	_home = ColorRect.new()
	_home.color = SAND_SHADE
	_home.size = Vector2(34, 26)
	_home.visible = false
	add_child(_home)
	for item: String in GuideModel.LOOT:
		var b := Button.new()
		b.pressed.connect(func() -> void: loot_pressed.emit(item))
		add_child(b)
		_loot[item] = b
	for i in WALL_ROWS * WALL_COLS:
		var bag := ColorRect.new()
		bag.color = SAND
		bag.visible = false
		add_child(bag)
		_bags.append(bag)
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
	_house.text = Loc.t("building.hq.name")
	_house.visible = GuideModel.is_active(guide)
	_house.disabled = not GuideModel.can_tap_house(guide)
	_home.visible = GuideModel.passed(guide, "housing") or GuideModel.passed(guide, "supplies")
	for bag in _bags:
		bag.visible = GuideModel.passed(guide, "wall")
	_place()

## Settlers walk from the edge into the new homes, then go in and are gone. Plays once, when the housing is built.
func play_housing() -> void:
	for i in SETTLERS:
		var s := ColorRect.new()
		s.color = SETTLER
		s.size = Vector2(8, 14)
		add_child(s)
		s.position = Vector2(size.x * 0.08 + i * 12.0, size.y * 0.84)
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
	for i in GuideRaidModel.ENEMIES:
		var e := ColorRect.new()
		e.color = ENEMY
		e.size = Vector2(12, 16)
		e.position = Vector2(size.x * 1.05, size.y * WALL_Y - 16)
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

func _beat(beat: Dictionary) -> void:
	var index := int(beat["index"])
	match String(beat["kind"]):
		"enemy_walks":
			var e := _enemies[index]
			create_tween().tween_property(e, "position", _at(Vector2(WALL_TO + 0.02, WALL_Y)) - Vector2(6, 16), GuideRaidModel.STEP_S)
		"enemy_falls":
			var f := _enemies[index]
			var tw := create_tween()
			tw.tween_property(f, "modulate:a", 0.0, 0.3)
			tw.tween_callback(f.hide)

func _raid_over() -> void:
	_raid_running = false
	raid_finished.emit()

func _clear_enemies() -> void:
	for e in _enemies:
		e.queue_free()
	_enemies.clear()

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
	var from := size.x * WALL_FROM
	var bag := Vector2(size.x * (WALL_TO - WALL_FROM) / WALL_COLS, 0.0)
	bag.y = bag.x * 0.55
	for i in _bags.size():
		var row := i / WALL_COLS
		var col := i % WALL_COLS
		_bags[i].size = bag
		_bags[i].position = Vector2(from + col * bag.x, size.y * WALL_Y + row * bag.y)
