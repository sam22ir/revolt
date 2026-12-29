class_name HudTop
extends Control
## The top of the screen: one wooden beam across it that carries the four resources, and everything else hangs from the beam. The player's
## medallion at the start edge (PlayerChip: a tap opens Settings), and four small signs at the end: the two teams of builders, the barracks
## and the marches (HudSign). Between and behind them the camp or the map shows. On a page only the beam stays.
## Laid out by hand from the reading start, so it mirrors in Arabic and nothing written on it changes its size.

signal chip_pressed
## A resource was tapped (its id).
signal resource_pressed(id: String)
## A sign was tapped (SignModel.IDS) while in this state.
signal sign_pressed(id: String, state: String)

const BEAM: Texture2D = preload("res://art/bar/beam.webp")
## Mockup px.
const BEAM_HIGH := 38.0
## The painted wood a little darker, so the numbers on it are read first.
const WOOD := Color(0.74, 0.68, 0.64)
const BEAM_CAP := 17.0
## Where the resources start: clear of the medallion, or of the beam's own cap on a page.
const CELLS_FROM := 72.0
const CELLS_FROM_SLIM := 17.0
const CELLS_END := 17.0
const SIGN_TOP := 33.0
const SIGN_GAP := 0.0
const SIGNS_END := 3.0
## The whole height over the camp and the map, in viewport px, and the beam's alone.
const HEIGHT := 262.0
const SLIM_HEIGHT := 112.0
const SLIDE_S := 0.18

var cells := {}
var chip := PlayerChip.new()
var signs := {}
var _slim := false
var _cells_from := CELLS_FROM
var _slide: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	custom_minimum_size.y = HEIGHT
	for id in SignModel.IDS:
		var one := HudSign.new(id, SignModel.ICONS[id])
		one.pressed.connect(func(which: String) -> void: sign_pressed.emit(which, one.state))
		signs[id] = one
		add_child(one)
	# Over the signs' ropes.
	var beam := Control.new()
	beam.name = "Beam"
	beam.mouse_filter = Control.MOUSE_FILTER_STOP
	beam.set_anchors_preset(Control.PRESET_TOP_WIDE)
	beam.offset_bottom = HudTheme.px(BEAM_HIGH)
	beam.draw.connect(_draw_beam.bind(beam))
	add_child(beam)
	for id: String in Balance.data()["resourceIds"]:
		var cell := ResourceCell.new(id)
		cell.pressed.connect(func() -> void: resource_pressed.emit(id))
		add_child(cell)
		cells[id] = cell
	chip.pressed.connect(func() -> void: chip_pressed.emit())
	add_child(chip)
	resized.connect(_layout)

func _notification(what: int) -> void:
	if what == NOTIFICATION_LAYOUT_DIRECTION_CHANGED and not cells.is_empty():
		_layout.call_deferred()

## The beam: its brass ends as they are, its middle as long as the screen.
func _draw_beam(beam: Control) -> void:
	var box := StyleBoxTexture.new()
	box.texture = BEAM
	var cap := BEAM.get_width() * 0.075
	box.texture_margin_left = cap
	box.texture_margin_right = cap
	box.expand_margin_left = 3.0
	box.expand_margin_right = 3.0
	beam.draw_rect(Rect2(0.0, beam.size.y - 6.0, beam.size.x, 15.0), Color(0, 0, 0, 0.22))
	box.modulate_color = WOOD
	beam.draw_style_box(box, Rect2(Vector2(0.0, -2.0), beam.size + Vector2(0.0, 2.0)))

## `x` from the reading start.
func _at(x: float, width: float) -> float:
	return size.x - x - width if is_layout_rtl() else x

func _layout() -> void:
	var shown: Array = cells.keys().filter(func(id: String) -> bool: return HudTop.shown_in_era(id, Loc.era_id))
	var from := HudTheme.px(_cells_from)
	var each := (size.x - from - HudTheme.px(CELLS_END)) / maxf(1.0, shown.size())
	for id: String in cells:
		var cell: ResourceCell = cells[id]
		cell.visible = shown.has(id)
		if cell.visible:
			cell.size = Vector2(each, HudTheme.px(BEAM_HIGH - 4.0))
			cell.position = Vector2(_at(from + each * shown.find(id), each), HudTheme.px(1.0))
	chip.position = Vector2(_at(0.0, chip.size.x), 0.0)
	# The marches at the very end, the first team first.
	var x := size.x - HudTheme.px(SIGNS_END)
	for i in range(SignModel.IDS.size() - 1, -1, -1):
		var one: HudSign = signs[SignModel.IDS[i]]
		x -= one.size.x
		one.position = Vector2(_at(x, one.size.x), HudTheme.px(SIGN_TOP))
		x -= HudTheme.px(SIGN_GAP)

## Whether the top bar shows resource `id` in era `era`: the modern ones only from the modern era on.
static func shown_in_era(id: String, era: String) -> bool:
	return era == "modern" or not ["water", "fuel"].has(id)

## Fills the cells from the chips (HudModel.chips): the amounts accrued to now and how full each store is.
func set_resources(chips: Array) -> void:
	var lang := Fmt.lang()
	for c: Dictionary in chips:
		cells[String(c["id"])].set_values(Fmt.amount(lang, c["amount"]), c["state"], float(c["fraction"]))

## Takes SignModel.signs.
func set_signs(list: Array) -> void:
	for s: Dictionary in list:
		(signs[s["id"]] as HudSign).show_sign(s)

## The beam alone over a page; everything over the camp and the map.
func show_context(screen: String) -> void:
	set_slim(screen != "map" and screen != "base")

## The guided opening has nothing for the signs yet.
var bare := false:
	set(v):
		bare = v
		_show_signs()

func _show_signs() -> void:
	for id: String in signs:
		(signs[id] as HudSign).visible = not _slim and not bare

func set_slim(slim: bool) -> void:
	chip.visible = not slim
	custom_minimum_size.y = SLIM_HEIGHT if slim else HEIGHT
	# At once, so what is fitted under the bar does not wait a frame.
	size.y = custom_minimum_size.y
	if slim == _slim:
		return
	_slim = slim
	_show_signs()
	var to := CELLS_FROM_SLIM if slim else CELLS_FROM
	if _slide != null:
		_slide.kill()
	if not is_inside_tree():
		_slide_to(to)
		return
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_method(_slide_to, _cells_from, to, SLIDE_S)

func _slide_to(x: float) -> void:
	_cells_from = x
	_layout()

func is_slim() -> bool:
	return _slim

## What the camp is fitted under: the beam. What hangs from it stands over the camp.
func beam_end() -> float:
	return get_global_rect().position.y + HudTheme.px(BEAM_HIGH) - 6.0

## Where the signs and the medallion stand, for what must not hide behind them (viewport px).
func hanging() -> Array[Rect2]:
	var out: Array[Rect2] = [chip.get_global_rect()]
	var row := (signs[SignModel.IDS[0]] as HudSign).get_global_rect().merge((signs["march"] as HudSign).get_global_rect())
	out.append(row)
	return out
