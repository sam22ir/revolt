extends GutTest
## A start in Arabic: the top bar is made while the game reads from the left and turned afterwards, and nothing of it is off the screen.

const WIDE := 1080.0

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_the_whole_top_bar_is_on_the_screen_when_the_game_starts_in_arabic() -> void:
	TranslationServer.set_locale("ar")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	assert_eq(TranslationServer.get_locale(), "en", "made from the left, whatever the language")
	var top: HudTop = main._top
	var page: Control = add_child_autofree(Control.new())
	page.size = Vector2(WIDE, 2400.0)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	page.add_child(top)
	TranslationServer.set_locale("ar")
	await wait_process_frames(3)
	assert_true(top.is_layout_rtl())
	var parts: Array = top.cells.values().filter(func(c: Control) -> bool: return c.visible) + top.signs.values() + [top.chip]
	for part: Control in parts:
		for c: Control in [part] + part.find_children("*", "HudIcon", true, false):
			var x := c.get_global_rect().get_center().x - top.global_position.x
			assert_between(x, 0.0, WIDE, "%s in %s" % [c.get_class(), part.get_script().get_global_name()])
	assert_gt(top.chip.get_global_rect().get_center().x - top.global_position.x, WIDE * 0.5, "the player's medallion at the reading start")
	main.free()
