extends GutTest
## The boot image is the game's own picture (tools/title_splash.gd), not the engine's logo.

func test_the_boot_image_is_set_and_is_a_png_in_the_project() -> void:
	var path: String = ProjectSettings.get_setting("application/boot_splash/image", "")
	assert_ne(path, "", "boot image set")
	assert_true(path.begins_with("res://art/boot/"), path)
	assert_eq(path.get_extension(), "png", "the engine takes only PNG here")
	assert_true(FileAccess.file_exists(path), path)

func test_the_boot_image_is_a_phone_portrait_that_covers_the_screen() -> void:
	var path: String = ProjectSettings.get_setting("application/boot_splash/image", "")
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	assert_not_null(image)
	assert_eq(image.get_size(), Vector2i(1080, 1920))
	# 4 is "Cover": the same fit the camp has behind the title, so the two pictures line up on any phone.
	assert_eq(int(ProjectSettings.get_setting("application/boot_splash/stretch_mode", 1)), 4)
	assert_true(ProjectSettings.get_setting("application/boot_splash/show_image", true))
