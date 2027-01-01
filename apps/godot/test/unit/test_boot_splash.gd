extends GutTest
## Before the first scene: no engine logo anywhere, and one colour from the phone's own start screen to the studio's film.

func test_the_engines_logo_is_never_shown() -> void:
	assert_false(bool(ProjectSettings.get_setting("application/boot_splash/show_image", true)))
	assert_eq(ProjectSettings.get_setting("application/boot_splash/bg_color"), StudioIdent.NIGHT)

func test_android_has_a_start_icon_and_a_one_colour_icon() -> void:
	# Left out, Android shows an empty start screen and the engine's robot on phones with themed icons.
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	assert_eq(cfg.get_value("preset.1.options", "splash_screen/background_color"), StudioIdent.NIGHT)
	for key: String in ["splash_screen/icon", "launcher_icons/adaptive_monochrome_432x432"]:
		var path := String(cfg.get_value("preset.1.options", key, ""))
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		assert_not_null(image, key)
		assert_false(image.is_invisible(), key)
		assert_lt(image.get_pixel(2, 2).a, 0.01, "nothing in the corners, which the phone cuts off")
