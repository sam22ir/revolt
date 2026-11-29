class_name EraTransform
extends Control
## The transformation card (EraTransformModel). `play_out` fades a picture of the camp into the card, `play_in` lifts the card.
## Both are coroutines; `busy` is true while one runs, so the story panels wait for it.

var _shot := TextureRect.new()
var _veil := ColorRect.new()
var _title := UiKit.label("", UiKit.TITLE, HudTheme.TEXT, true, true)
var _sub := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _busy := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	_shot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shot.stretch_mode = TextureRect.STRETCH_SCALE
	_shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shot)
	_veil.color = Color(EraSkyModel.TINT, 0.0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = HudTheme.px(300)
	box.add_theme_constant_override("separation", roundi(HudTheme.px(14)))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", Color("fff1b8"))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_color_override("font_color", Color("e8e4d4"))
	box.add_child(_title)
	box.add_child(_sub)
	centre.add_child(box)
	add_child(centre)
	_centre = centre

var _centre: Control

func busy() -> bool:
	return _busy

func _set_text() -> void:
	_title.text = Loc.t("era.transform.title")
	_sub.text = Loc.t("era.transform.sub")

## Fades `snapshot` (the screen as it was) into the dark card, holds it, and returns. The caller then reloads the scene.
func play_out(snapshot: Image) -> void:
	_busy = true
	_set_text()
	_shot.texture = ImageTexture.create_from_image(snapshot)
	_shot.visible = true
	_veil.color = Color(EraSkyModel.TINT, 0.0)
	_centre.modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	var t := create_tween().set_parallel(true)
	t.tween_property(_veil, "color:a", 1.0, EraTransformModel.OUT_FADE_S)
	t.tween_property(_centre, "modulate:a", 1.0, EraTransformModel.OUT_FADE_S).set_delay(EraTransformModel.OUT_FADE_S * 0.4)
	await t.finished
	await get_tree().create_timer(EraTransformModel.HOLD_S).timeout

## Starts as the dark card over the new scene and lifts it, showing the town underneath.
func play_in() -> void:
	_busy = true
	_set_text()
	_shot.visible = false
	_shot.texture = null
	_veil.color = Color(EraSkyModel.TINT, 1.0)
	_centre.modulate.a = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	await get_tree().create_timer(0.5).timeout
	var t := create_tween().set_parallel(true)
	t.tween_property(_veil, "color:a", 0.0, EraTransformModel.IN_FADE_S)
	t.tween_property(_centre, "modulate:a", 0.0, EraTransformModel.IN_FADE_S * 0.7)
	await t.finished
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The town is still rising under the lifted card: the story panels wait until it stands.
	await get_tree().create_timer(maxf(0.0, EraTransformModel.BUILD_S - EraTransformModel.IN_FADE_S - 0.5)).timeout
	_busy = false
