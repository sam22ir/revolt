extends SceneTree
## Makes the boot image (Godot takes only PNG there) (art/boot/splash.png): the launch screen's first frame, the painted camp at dusk with its scrims and no words,
## so the game opens on the picture it then fades the title into. Run again after the camp art, the dusk tint or the scrims change.
## Needs a display:
##   xvfb-run -a -s "-screen 0 1200x2000x24" godot --path . --rendering-driver opengl3 --resolution 1080x1920 -s tools/title_splash.gd

const OUT := "res://art/boot/splash.png"

func _initialize() -> void:
	root.size = Vector2i(1080, 1920)
	_run()

func _run() -> void:
	await process_frame
	TranslationServer.set_locale("en")
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var screen := OnboardingScreen.new()
	screen.theme = HudTheme.build()
	layer.add_child(screen)
	screen.open(true)
	# The first frame the screen draws: the words and buttons have not faded in yet.
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT)
	var err := image.save_png(path)
	print("SPLASH ", path, " ", image.get_size(), " err=", err)
	quit(0 if err == OK else 1)
