extends Node
## The first scene, and a very small one: the studio's film (StudioIdent) and, under it, the launch screen, both up at once, while the game
## (main.tscn, seconds of work on a phone) loads on a thread behind them, where the boot picture used to stand frozen. Both are hung on the
## tree's root, so they stay while the scenes change; main.gd takes the launch screen over (OnboardingScreen.waiting) and dissolves it into
## the camp.

const GAME := "res://scenes/main.tscn"

var _asked := false
var _studio: StudioIdent

func _ready() -> void:
	TranslationServer.set_locale(LanguageSetting.load_locale())
	var layer := OnboardingScreen.make_layer()
	_studio = StudioIdent.new(StudioIdent.film_for(EraSeen.load_seen("studio")), layer)
	get_tree().root.add_child.call_deferred(layer)
	get_tree().root.add_child.call_deferred(_studio)
	OnboardingScreen.of_layer(layer).open_loading.call_deferred()
	# They are drawn before the thread takes a core.
	await get_tree().process_frame
	await get_tree().process_frame
	_asked = ResourceLoader.load_threaded_request(GAME, "PackedScene", true) == OK
	if not _asked:
		get_tree().change_scene_to_file(GAME)

func _process(_delta: float) -> void:
	if not _asked:
		return
	match ResourceLoader.load_threaded_get_status(GAME):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		ResourceLoader.THREAD_LOAD_LOADED:
			# Opening the scene holds a frame: not while the film moves.
			if is_instance_valid(_studio) and not _studio.is_still():
				return
			get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(GAME))
		_:
			get_tree().change_scene_to_file(GAME)
	_asked = false
