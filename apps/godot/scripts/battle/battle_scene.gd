class_name BattleScene
extends Control
## The fight behind a battle report, played over the whole screen in about ten seconds (BattleModel): the two sides come on, dust and flashes, some
## fall, one side leaves the ground. Then what it cost, in words, and the way back to the camp or on to the full report. A tap skips to the end. No
## weapon, wound or face is drawn (GDD sections 6 and 7).

signal closed
signal report_requested(id: String)

const FIELD := "res://art/battle/field.webp"
const WORLD := Vector2(768.0, 1336.0)
## The figures are nearer than in the camp.
const FIGURE_SCALE := FigureLibrary.SCALE * 1.9
## How close the picture is, on what, and how far down the screen that shows.
const ZOOM := 1.35
const LOOK_AT := Vector2(384.0, 815.0)
const LOOK_Y := 0.46
const RUN_FPS := 13.0
const PUFF_S := 1.5
const DUST := Color(0.80, 0.66, 0.48)

var _plan: Dictionary = {}
var _id := ""
var _seconds := 0.0
## Held while a fight shows: a picture nobody holds is gone before it is drawn.
var _field: Texture2D
var _puff := CampLife.puff_texture()
var _picture := Control.new()
var _card := PanelContainer.new()
var _title := UiKit.label("", UiKit.BIG + 6.0, HudTheme.BUTTON_TEXT, true)
var _words := UiKit.label("", UiKit.BODY + 1.0, HudTheme.TEXT, false, true)
var _home := UiKit.primary_button("")
var _more := Button.new()
var _over := false
var _charged := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The field is a picture: it does not mirror.
	_picture.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_picture.draw.connect(_draw_fight)
	add_child(_picture)
	_card.add_theme_stylebox_override("panel", HudTheme.sheet())
	_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = 20.0
	_card.offset_right = -20.0
	_card.offset_bottom = -28.0
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_card.add_child(column)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	column.add_child(_words)
	_home.focus_mode = Control.FOCUS_NONE
	_home.pressed.connect(func() -> void:
		close()
		closed.emit())
	column.add_child(_home)
	_more.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(_more, "wood")
	_more.pressed.connect(func() -> void:
		var id := _id
		close()
		report_requested.emit(id))
	column.add_child(_more)
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not _over:
			_seconds = maxf(_seconds, float(_plan.get("end_at", 0.0))))

## Plays a report's fight. Returns false when it has none to show.
func open(report: Dictionary) -> bool:
	_plan = BattleModel.plan(report)
	if _plan.is_empty():
		return false
	_id = String(report["id"])
	_seconds = 0.0
	_over = false
	_charged = false
	_card.visible = false
	_field = load(FIELD) if ResourceLoader.exists(FIELD) else null
	visible = true
	GameSound.play("march")
	return true

func is_open() -> bool:
	return visible

func is_over() -> bool:
	return _over

func close() -> void:
	visible = false
	_plan = {}
	_field = null

## The words under the result: what it cost, plainly.
static func words(plan: Dictionary) -> String:
	var lang := Fmt.lang()
	var out := PackedStringArray([Loc.t("battle.won" if plan["win"] else "battle.lost")])
	if int(plan["lost"]) > 0:
		out.append(Loc.t("battle.fallen", {"count": Fmt.amount(lang, plan["lost"])}))
	if int(plan["wounded"]) > 0:
		out.append(Loc.t("battle.wounded", {"count": Fmt.amount(lang, plan["wounded"])}))
	if int(plan["lost"]) == 0 and int(plan["wounded"]) == 0:
		out.append(Loc.t("battle.unhurt"))
	return "\n".join(out)

func _finish() -> void:
	_over = true
	_title.text = ReportsScreen.result_word("victory" if _plan["win"] else "defeat", String(_plan["sweep"]))
	_title.add_theme_color_override("font_color", HudTheme.GOLD if _plan["win"] else HudTheme.LACKING)
	_words.text = words(_plan)
	_home.text = Loc.t("battle.home")
	_more.text = Loc.t("battle.report")
	# The first fight has no report to open.
	_more.visible = _id != ""
	_card.visible = true
	_card.modulate.a = 0.0
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.35)
	GameSound.play("victory" if _plan["win"] else "defeat")

func _process(delta: float) -> void:
	if not visible or _plan.is_empty():
		return
	_seconds += delta
	if not _charged and _seconds > BattleModel.COME_S * 0.55:
		_charged = true
		GameSound.play("charge")
		GameSound.play("shots", -4.0)
	if not _over and _seconds >= float(_plan["end_at"]) + 0.9:
		_finish()
	_picture.queue_redraw()

func _draw_fight() -> void:
	if _plan.is_empty():
		return
	# Covers the screen, closing in a little as the sides meet.
	var fit := maxf(_picture.size.x / WORLD.x, _picture.size.y / WORLD.y) * lerpf(ZOOM * 0.9, ZOOM, smoothstep(0.0, BattleModel.COME_S, _seconds))
	var offset := _picture.size * Vector2(0.5, LOOK_Y) - LOOK_AT * fit
	_picture.draw_set_transform(offset.clamp(_picture.size - WORLD * fit, Vector2.ZERO), 0.0, Vector2.ONE * fit)
	if _field != null:
		_picture.draw_texture_rect(_field, Rect2(Vector2.ZERO, WORLD), false, _light())
	else:
		_picture.draw_rect(Rect2(Vector2.ZERO, WORLD), DUST)
	var t := _seconds
	var list := []
	for f: Dictionary in _plan["fighters"]:
		var p := BattleModel.pose(_plan, f, t)
		p["kind"] = f["kind"]
		list.append(p)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"].y < b["at"].y)
	for p: Dictionary in list:
		_draw_figure(p)
		# Running feet lift the dust.
		if p["clip"] == "walk":
			_draw_puff((p["at"] as Vector2) + Vector2(-10 if p["dir"] == 0 else 10, -4), 26.0, 0.20 * float(p["alpha"]))
	for flash: Dictionary in _plan["flashes"]:
		var since := t - float(flash["at"])
		if since < 0.0 or since > PUFF_S:
			continue
		var pos: Vector2 = flash["pos"]
		if since < 0.09:
			_picture.draw_texture_rect(_puff, Rect2(pos - Vector2(26, 26), Vector2(52, 52)), false, Color(1.0, 0.86, 0.5, 0.95))
		var grow := since / PUFF_S
		_draw_puff(pos - Vector2(0, 26.0 * grow), 34.0 + 70.0 * grow, 0.55 * (1.0 - grow))

## A night attack is fought in the dark, by the light of the shots.
func _light() -> Color:
	return Color(0.4, 0.48, 0.74) if _plan.get("tactic", "") == "night" else Color.WHITE

func _draw_puff(at: Vector2, size: float, alpha: float) -> void:
	_picture.draw_texture_rect(_puff, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), false, Color(DUST.lightened(0.25), alpha))

func _draw_figure(p: Dictionary) -> void:
	var kind: String = p["kind"]
	if not FigureLibrary.has(kind) or float(p["alpha"]) <= 0.0:
		return
	var clip := FigureLibrary.clip(kind, p["clip"])
	var frame := floori(float(p["seconds"]) * (RUN_FPS if p["clip"] == "walk" else float(clip["fps"])))
	if p["clip"] == "fall":
		frame = mini(frame, int(clip["frames"]) - 1)
	var at: Vector2 = p["at"]
	var shade := FigureLibrary.shadow_of(kind) * 1.6
	_picture.draw_texture_rect(_puff, Rect2(at - Vector2(shade, shade * 0.5) * 0.5, Vector2(shade, shade * 0.5)), false, CampLife.GROUND_SHADOW * Color(1, 1, 1, p["alpha"]))
	_picture.draw_texture_rect_region(FigureLibrary.texture(kind, p["clip"]), FigureLibrary.rect(kind, p["clip"], at, FIGURE_SCALE), FigureLibrary.region(kind, p["clip"], p["dir"], frame), _light() * Color(1, 1, 1, p["alpha"]))
