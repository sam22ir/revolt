class_name HeroReveal
extends Control
## Who has come: after a recruit draw the screen darkens, rays open in the colour of their rarity and the painting comes in, with their name and what
## they do. A tap closes it.

const CARD := Vector2(250, 330)

var _rays := Control.new()
var _face := Picture.new()
var _name := Picture.outlined("", 24.0, true)
var _job := Picture.outlined("", 16.0, true)
var _colour := Color.WHITE
var _time := 0.0

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	_face.focus = Vector2(0.5, 0.2)
	_face.radius = 16.0
	add_child(_face)
	for l: Label in [_name, _job]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _time > 0.6:
			close())

func open(id: String, known: bool) -> void:
	var rarity := String(Balance.data()["heroes"][id]["rarity"])
	_colour = HeroPortrait.FRAMES[rarity]
	_face.texture = Picture.texture_of("heroes/" + id)
	_face.rim = _colour
	_name.text = Loc.t("hero.%s.name" % id)
	_job.text = Loc.t("heroes.drawnDuplicate", {"name": Loc.t("hero.%s.name" % id)}) if known else HeroesModel.job_text(id, 1)
	_job.add_theme_color_override("font_color", HudTheme.GOLD)
	visible = true
	_time = 0.0
	set_process(true)
	_place()
	GameSound.play("reward")
	_face.pivot_offset = _face.size / 2.0
	_face.scale = Vector2(0.2, 0.2)
	modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 1.0, 0.25)
	t.tween_property(_face, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for l: Label in [_name, _job]:
		l.modulate.a = 0.0
		t.tween_property(l, "modulate:a", 1.0, 0.4).set_delay(0.5)

func is_open() -> bool:
	return visible

func close() -> void:
	visible = false
	set_process(false)

func _place() -> void:
	var card := CARD * HudTheme.SCALE
	_face.size = card
	_face.position = Vector2((size.x - card.x) * 0.5, size.y * 0.42 - card.y * 0.5)
	_name.position = Vector2(HudTheme.px(16), _face.position.y + card.y + HudTheme.px(14))
	_name.size.x = size.x - HudTheme.px(32)
	_job.position = _name.position + Vector2(0.0, HudTheme.px(40))
	_job.size.x = _name.size.x

func _process(delta: float) -> void:
	_time += delta
	_place()
	_rays.queue_redraw()

func _draw_rays() -> void:
	var at := _face.position + _face.size * 0.5
	var reach := size.length() * minf(1.0, _time * 2.0)
	for i in 14:
		var a := i * TAU / 14.0 + _time * 0.12
		var wide := 0.09 + 0.03 * sin(_time * 1.7 + i)
		_rays.draw_polygon(PackedVector2Array([at, at + Vector2.from_angle(a - wide) * reach, at + Vector2.from_angle(a + wide) * reach]),
			PackedColorArray([Color(_colour, 0.55), Color(_colour, 0.0), Color(_colour, 0.0)]))
