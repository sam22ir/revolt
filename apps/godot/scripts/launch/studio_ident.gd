class_name StudioIdent
extends CanvasLayer
## The studio's own film (Fennec), before the game's launch screen: the whole of it on this phone's first start, its last four seconds on
## every other, while the game loads behind it. A tap, or the phone's back button, ends it. The film is video/<name>.ogv with its sound apart
## (tools/studio_film.sh). start.gd opens it; whoever must wait for it asks `over`.

signal finished

const LAYER := "Studio"
## Name -> {white: the second the ground turns white, before the name is written; still: the second from which the picture stands still, so a late frame is not seen; end}.
const FILMS := {"studio": {"white": 11.0, "still": 13.5, "end": 14.9}, "studio_short": {"white": 1.15, "still": 3.65, "end": 4.05}}
const FADE_IN_S := 0.25
const FADE_OUT_S := 0.45
## A phone that cannot show the film in this time goes on without it.
const PATIENCE_S := 1.5
const SKIP_AT := 1.0
## The first colour of the phone's start screen, the boot screen and the film: nothing flashes between them.
const NIGHT := Color(0.0, 0.118, 0.075)
## On a phone longer than the film, the film fills the screen and loses its sides; on the white ground it draws back until the whole name shows,
## and the white runs on above and below.
const COVER := "shader_type canvas_item;
uniform vec2 box = vec2(1080.0, 2400.0);
const vec2 FILM = vec2(720.0, 1280.0);
const float WIDER = 1.1;
uniform float back = 0.0;
void fragment() {
	vec2 fit = box / FILM;
	float zoom = fit.y > fit.x ? mix(fit.y, min(fit.y, fit.x * WIDER), back) : fit.x;
	vec2 uv = (UV - 0.5) * box / (FILM * zoom) + 0.5;
	COLOR = vec4(texture(TEXTURE, clamp(uv, vec2(0.004), vec2(0.996))).rgb, COLOR.a);
}"

var _root := Control.new()
var _film := VideoStreamPlayer.new()
var _sound := AudioStreamPlayer.new()
var _skip := Button.new()
var _name := ""
var _t := 0.0
var _ending := false
## What stands under it, hidden until the film goes.
var _under: CanvasLayer

## The film that plays on this start.
static func film_for(seen: String) -> String:
	return "studio" if seen == "" else "studio_short"

static func is_up(tree: SceneTree) -> bool:
	return tree.root.get_node_or_null(LAYER) != null

## Waits until the film is gone (at once when there is none).
static func over(tree: SceneTree) -> void:
	var ident := tree.root.get_node_or_null(LAYER) as StudioIdent
	if ident != null and not ident.is_queued_for_deletion():
		await ident.finished

func _init(film := "studio_short", under: CanvasLayer = null) -> void:
	name = LAYER
	layer = 115
	_name = film
	_under = under
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			skip())
	add_child(_root)
	var night := ColorRect.new()
	night.color = NIGHT
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(night)
	_film.expand = true
	_film.set_anchors_preset(Control.PRESET_FULL_RECT)
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.modulate.a = 0.0
	var cover := ShaderMaterial.new()
	cover.shader = Shader.new()
	cover.shader.code = COVER
	_film.material = cover
	_film.resized.connect(func() -> void: cover.set_shader_parameter("box", _film.size))
	_root.add_child(_film)
	add_child(_sound)
	_build_skip()

func _build_skip() -> void:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	row.alignment = BoxContainer.ALIGNMENT_END
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = HudTheme.px(16)
	row.offset_right = -HudTheme.px(16)
	row.offset_top = HudTheme.px(40)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.custom_minimum_size = Vector2(HudTheme.px(UiKit.TAP + 32), HudTheme.px(UiKit.TAP))
	_skip.add_theme_font_override("font", load(UiKit.BOLD))
	_skip.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_skip.add_theme_stylebox_override(state, HudTheme.flat(Color(0.0, 0.08, 0.05, 0.55), 18.0))
	_skip.add_theme_color_override("font_color", Color.WHITE)
	_skip.modulate.a = 0.0
	_skip.visible = _name == "studio"
	_skip.pressed.connect(skip)
	row.add_child(_skip)
	_root.add_child(row)

func _ready() -> void:
	if _under != null:
		_under.visible = false
	_skip.text = Loc.t("cinematic.skip")
	_film.stream = load("res://video/%s.ogv" % _name) as VideoStream
	_film.play()
	if SoundSettings.is_on("music"):
		_sound.stream = load("res://video/%s.ogg" % _name) as AudioStream
		_sound.play()

func _process(delta: float) -> void:
	if _ending:
		return
	if _film.stream == null or (_t > PATIENCE_S and _film.stream_position <= 0.0):
		_end()
		return
	_t += delta
	var at := _film.stream_position
	_film.modulate.a = clampf(at / FADE_IN_S, 0.0, 1.0)
	(_film.material as ShaderMaterial).set_shader_parameter("back", smoothstep(0.0, 0.6, at - float(FILMS[_name]["white"])))
	_skip.modulate.a = clampf((at - SKIP_AT) / 0.5, 0.0, 1.0)
	if at >= float(FILMS[_name]["end"]) or (_t > PATIENCE_S and not _film.is_playing()):
		_end()

## Whether the picture stands still (or is going): the moment to put the game's own scene in, which holds a frame.
func is_still() -> bool:
	return _ending or _film.stream_position >= float(FILMS[_name]["still"])

func skip() -> void:
	_end()

func _end() -> void:
	if _ending:
		return
	_ending = true
	EraSeen.save_seen("1", "studio")
	if _under != null and is_instance_valid(_under):
		_under.visible = true
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween().set_parallel(true)
	t.tween_property(_root, "modulate:a", 0.0, FADE_OUT_S)
	t.tween_property(_sound, "volume_db", -40.0, FADE_OUT_S)
	await t.finished
	# Off the tree first, so nobody who asks now waits for it.
	get_parent().remove_child(self)
	finished.emit()
	queue_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		skip()
