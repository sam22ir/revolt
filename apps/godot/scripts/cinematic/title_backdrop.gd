class_name TitleBackdrop
extends Control
## The picture behind the launch screen: the opening movie's last shot, the camp at dawn (art/cinematic/camp.webp), drifting slowly
## with its chimney smoke and dust (CinematicModel.rest_view). The movie ends on the same framing, so it dissolves straight into this.

const SHOT := "camp"

var _layer := ShotLayer.new()
var _seconds := 0.0
var _started := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	set_process(false)

func start() -> void:
	if _started:
		return
	_started = true
	var i := CinematicModel.shot_index(SHOT)
	_layer.setup(i, load(CinematicModel.plate_path(SHOT)) as Texture2D)
	_layer.apply(CinematicModel.rest_view(0.0), 0.0)
	set_process(true)

func is_started() -> bool:
	return _started

func set_shown(shown: bool) -> void:
	visible = shown
	set_process(shown and _started)

func is_shown() -> bool:
	return visible

func _process(delta: float) -> void:
	_seconds += delta
	_layer.apply(CinematicModel.rest_view(_seconds), _seconds)
