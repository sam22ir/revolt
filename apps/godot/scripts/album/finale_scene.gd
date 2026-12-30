class_name FinaleScene
extends Control
## The first day of freedom. The painting of the freed city fills the screen, small flags and paper fall over it, and three lines come and go, one of
## them the camp's own numbers. It plays once when the tenth chapter is collected, and again from the album. A tap moves on.

signal finished

const LINES := ["finale.line1", "finale.line2", "finale.line3"]
const HOLD_S := 4.2
const PAPERS := 70

var _picture := Picture.new("story/ch10")
var _date := Picture.outlined("", 34.0, true)
var _line := Picture.outlined("", 22.0, true)
var _close := UiKit.primary_button("")
var _step := -1
var _lines: Array = LINES
var _papers: Array = []
var _time := 0.0
var _numbers := {}
var _tween: Tween

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	var night := ColorRect.new()
	night.color = Color("0d0805")
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(night)
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.radius = 0.0
	_picture.shade = 0.85
	add_child(_picture)
	for l: Label in [_date, _line]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
	_date.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_date.offset_top = HudTheme.px(64)
	_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_line.offset_left = HudTheme.px(26)
	_line.offset_right = -HudTheme.px(26)
	_line.offset_bottom = -HudTheme.px(130)
	_close.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_close.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_close.offset_left = HudTheme.px(50)
	_close.offset_right = -HudTheme.px(50)
	_close.offset_bottom = -HudTheme.px(44)
	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(close)
	add_child(_close)
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_next())

func is_open() -> bool:
	return visible

func open(state: Dictionary) -> void:
	var lang := Fmt.lang()
	_numbers = {"victories": Fmt.amount(lang, AlbumModel.numbers(state)[0]["count"]), "sweeps": Fmt.amount(lang, AlbumModel.sweeps(state))}
	# The player's own land: known by now.
	_picture.texture = Picture.texture_of("story/ch10")
	_papers.clear()
	for i in PAPERS:
		_papers.append({"x": randf(), "y": randf_range(-1.1, 0.9), "speed": randf_range(0.05, 0.11), "sway": randf() * TAU, "size": randf_range(9.0, 20.0), "kind": i % 3})
	_step = -1
	_time = 0.0
	_lines = LINES
	visible = true
	set_process(true)
	modulate.a = 0.0
	_date.text = Loc.t("finale.date")
	_close.text = Loc.t("finale.close")
	_close.visible = false
	GameSound.play("youyou")
	create_tween().tween_property(self, "modulate:a", 1.0, 1.2)
	_next()

## The parade of the season whose capital fell: the same rain of papers over its own picture and words.
func open_parade(who: String, state: Dictionary) -> void:
	open(state)
	_picture.texture = Picture.texture_of("scenes/parade")
	_date.text = Loc.t("season.stop3")
	_numbers = {"name": who}
	_lines = ["season.line1", "season.line2", "season.line3"]
	_step = -1
	_next()

func close() -> void:
	if not visible:
		return
	if _tween != null:
		_tween.kill()
	visible = false
	set_process(false)
	finished.emit()

func _next() -> void:
	if _step >= _lines.size() - 1:
		return
	_step += 1
	_line.text = Loc.t(_lines[_step], _numbers)
	_line.modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_line, "modulate:a", 1.0, 0.8)
	if _step == _lines.size() - 1:
		_close.visible = true
		return
	_tween.tween_interval(HOLD_S)
	_tween.tween_callback(_next)

func _process(delta: float) -> void:
	_time += delta
	_picture.zoom = 1.0 + minf(_time, 40.0) * 0.006
	queue_redraw()
	_rain().queue_redraw()

## The falling papers are drawn over the painting and under the words.
func _rain() -> Control:
	var held := get_node_or_null("Rain") as Control
	if held == null:
		held = Control.new()
		held.name = "Rain"
		held.set_anchors_preset(Control.PRESET_FULL_RECT)
		held.mouse_filter = Control.MOUSE_FILTER_IGNORE
		held.draw.connect(_draw_papers.bind(held))
		add_child(held)
		move_child(held, _picture.get_index() + 1)
	return held

func _draw_papers(on: Control) -> void:
	for p: Dictionary in _papers:
		var y := fposmod(float(p["y"]) + _time * float(p["speed"]), 1.15) - 0.08
		var at := Vector2((float(p["x"]) + 0.03 * sin(_time * 1.3 + float(p["sway"]))) * on.size.x, y * on.size.y)
		var turn := sin(_time * 2.4 + float(p["sway"]))
		var s := float(p["size"])
		var wide := Vector2(s, 0.0).rotated(turn * 0.6)
		var tall := Vector2(0.0, s * 0.62 * maxf(0.2, absf(turn))).rotated(turn * 0.6)
		var colour: Color = [FlagCloth.SAFFRON, FlagCloth.CREAM, FlagCloth.CLAY][int(p["kind"])]
		on.draw_colored_polygon(PackedVector2Array([at - wide - tall, at + wide - tall, at + wide + tall, at - wide + tall]), colour)
