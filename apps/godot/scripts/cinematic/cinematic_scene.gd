class_name CinematicScene
extends Control
## The opening movie (CinematicModel): six painted shots melting into each other with a slow camera, lights and particles, one line of
## subtitle per shot, a quiet sound bed, and a Skip button. Plays once, over the launch screen, for a new player. Emits `finished`
## when it ends or is skipped (the scene has already faded itself away by then); the owner frees it.

signal finished

const BED := "res://audio/cinematic_bed.ogg"
## Volumes in dB: the bed alone, the bed under the narration, the narration.
const BED_DB := -3.0
const BED_UNDER_VOICE_DB := -9.0
const VOICE_DB := 0.0
const SKIP_IN := 1.0
const SKIP_OUT_S := 0.35
const CREAM := Color("f6e8c8")
const INK := Color("0e0804")

var _t := 0.0
var _playing := false
var _ended := false
## Shot index -> its ShotLayer: the shot on screen and the one melting in over it.
var _layers: Dictionary = {}
var _stage := Control.new()
var _black := ColorRect.new()
var _line := UiKit.label("", UiKit.BIG, CREAM, true, true)
var _skip := Button.new()
var _audio := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer.new()
## The shot whose narration has started (-1: none yet).
var _voiced := -1
var _line_key := ""
var _requested := {}

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	add_child(_stage)
	add_child(_scrim())
	_build_line()
	_build_skip()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	add_child(_audio)
	add_child(_voice)
	set_process(false)

## A dark band along the bottom, so the line reads on any picture.
func _scrim() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.03, 0.02, 0.01, 0.0))
	gradient.set_color(1, Color(0.03, 0.02, 0.01, 0.9))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_right = 1.0
	r.anchor_top = 0.64
	r.anchor_bottom = 1.0
	return r

func _build_line() -> void:
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.anchor_left = 0.0
	_line.anchor_right = 1.0
	_line.anchor_top = 1.0
	_line.anchor_bottom = 1.0
	_line.offset_left = HudTheme.px(26)
	_line.offset_right = -HudTheme.px(26)
	_line.offset_top = -HudTheme.px(190)
	_line.offset_bottom = -HudTheme.px(70)
	_line.add_theme_color_override("font_outline_color", INK)
	_line.add_theme_constant_override("outline_size", roundi(HudTheme.px(5)))
	_line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_line.add_theme_constant_override("shadow_offset_y", roundi(HudTheme.px(2)))
	_line.modulate.a = 0.0
	add_child(_line)

func _build_skip() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.offset_left = HudTheme.px(16)
	row.offset_right = -HudTheme.px(16)
	row.offset_top = HudTheme.px(48)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.custom_minimum_size = Vector2(HudTheme.px(UiKit.TAP + 32), HudTheme.px(38))
	_skip.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_skip.add_theme_stylebox_override(state, HudTheme.flat(Color(0.03, 0.02, 0.01, 0.5), 18.0))
	_skip.add_theme_color_override("font_color", CREAM)
	_skip.add_theme_color_override("font_hover_color", CREAM)
	_skip.add_theme_color_override("font_pressed_color", HudTheme.GOLD)
	_skip.add_theme_color_override("font_outline_color", INK)
	_skip.add_theme_constant_override("outline_size", roundi(HudTheme.px(3)))
	_skip.modulate.a = 0.0
	_skip.pressed.connect(skip)
	row.add_child(_skip)
	add_child(row)

## Starts from the first frame.
func open() -> void:
	_t = 0.0
	_ended = false
	_playing = true
	_line_key = ""
	_voiced = -1
	_skip.text = Loc.t("cinematic.skip")
	visible = true
	modulate.a = 1.0
	_request(0)
	_request(1)
	_apply(0.0)
	_start_sound()
	set_process(true)

## Jumps to second `t` and draws it (the screenshots and tests use this; playback steps it by the frame time).
func seek(t: float) -> void:
	_t = t
	_apply(_t)

func layer_count() -> int:
	return _layers.size()

func is_playing() -> bool:
	return _playing

func elapsed() -> float:
	return _t

func line_text() -> String:
	return _line.text

func line_alpha() -> float:
	return _line.modulate.a

func skip_button() -> Button:
	return _skip

func _process(delta: float) -> void:
	if not _playing:
		return
	_t += delta
	_apply(_t)
	if CinematicModel.state(_t)["done"]:
		_end(0.0)

## Draws the movie as it is at second `t` (the whole picture is a function of it).
func _apply(t: float) -> void:
	var s := CinematicModel.state(t)
	var i: int = s["shot"]
	var n: int = s["next"]
	_show_layer(i, CinematicModel.view(i, float(s["local"])), t, 1.0)
	if n >= 0:
		_show_layer(n, CinematicModel.view(n, float(s["next_local"])), t, float(s["mix"]))
	for k: int in _layers.keys():
		if k != i and k != n:
			(_layers[k] as ShotLayer).queue_free()
			_layers.erase(k)
	if i + 2 < CinematicModel.count():
		_request(i + 1)
	var key: String = s["line"]
	if key != _line_key:
		_line_key = key
		_line.text = Loc.t(key)
	_line.modulate.a = float(s["line_alpha"])
	if _voiced != i and float(s["local"]) >= CinematicModel.LINE_DELAY:
		_say(i)
	_black.color.a = float(s["black"])
	_skip.modulate.a = clampf((t - SKIP_IN) / 0.6, 0.0, 1.0) * 0.85
	if not _ended:
		modulate.a = 1.0 - float(s["dissolve"])

func _show_layer(i: int, view: Dictionary, t: float, alpha: float) -> void:
	var layer: ShotLayer = _layers.get(i)
	if layer == null:
		layer = ShotLayer.new()
		layer.setup(i, _texture(i))
		_stage.add_child(layer)
		_layers[i] = layer
	layer.apply(view, t)
	layer.modulate.a = alpha

## Asks for a plate in the background, so it is ready when its shot comes (a phone takes a moment to decode one).
func _request(i: int) -> void:
	if i >= CinematicModel.count() or _requested.has(i):
		return
	_requested[i] = true
	ResourceLoader.load_threaded_request(CinematicModel.plate_path(CinematicModel.shot_id(i)))

func _texture(i: int) -> Texture2D:
	_request(i)
	return ResourceLoader.load_threaded_get(CinematicModel.plate_path(CinematicModel.shot_id(i))) as Texture2D

## The player skips: a short fade, then `finished`.
func skip() -> void:
	if _ended:
		return
	_end(SKIP_OUT_S)

func _end(fade_s: float) -> void:
	if _ended:
		return
	_ended = true
	_playing = false
	set_process(false)
	_stop_sound(maxf(fade_s, CinematicModel.CLOSE_S))
	if fade_s > 0.0 and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, fade_s)
		await tw.finished
	else:
		modulate.a = 0.0
	visible = false
	finished.emit()

## The player's language, as the two letters the narration folders use.
func _language() -> String:
	return TranslationServer.get_locale().substr(0, 2)

## Starts shot `i`'s narration with its line (nothing when the language has none, or the file is missing).
func _say(i: int) -> void:
	_voiced = i
	var path := CinematicModel.voice_path(i, _language())
	if path == "" or not ResourceLoader.exists(path):
		return
	_voice.stream = load(path)
	_voice.volume_db = VOICE_DB
	_voice.play()

func has_voice() -> bool:
	return _voice.playing

func _start_sound() -> void:
	if not ResourceLoader.exists(BED):
		return
	_audio.stream = load(BED)
	_audio.volume_db = -60.0
	_audio.play()
	# Under the narration the bed steps back.
	var narrated := CinematicModel.voice_path(0, _language()) != ""
	create_tween().tween_property(_audio, "volume_db", BED_UNDER_VOICE_DB if narrated else BED_DB, 2.0)

func _stop_sound(fade_s: float) -> void:
	for p: AudioStreamPlayer in [_audio, _voice]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -60.0, fade_s)
			tw.tween_callback(p.stop)
