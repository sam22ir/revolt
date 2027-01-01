extends GutTest
## The studio's film: whole once, short ever after, ended by a tap, and waited for by what comes after it.

func test_the_whole_film_plays_once() -> void:
	assert_eq(StudioIdent.film_for(""), "studio")
	assert_eq(StudioIdent.film_for("1"), "studio_short")

func test_both_films_and_their_sounds_are_there() -> void:
	for film: String in StudioIdent.FILMS:
		assert_true(ResourceLoader.exists("res://video/%s.ogv" % film), film)
		assert_true(ResourceLoader.exists("res://video/%s.ogg" % film), film)
		assert_lt(StudioIdent.FILMS[film]["still"], StudioIdent.FILMS[film]["end"])
	assert_lt(StudioIdent.FILMS["studio_short"]["end"], 5.0, "every start pays for this one")

func test_a_tap_ends_it_and_shows_what_was_under_it() -> void:
	var before := EraSeen.load_seen("studio")
	var under: CanvasLayer = add_child_autofree(CanvasLayer.new())
	var ident := StudioIdent.new("studio_short", under)
	get_tree().root.add_child(ident)
	assert_false(under.visible)
	assert_true(StudioIdent.is_up(get_tree()))
	assert_false(ident.is_still())
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	ident._root.gui_input.emit(tap)
	assert_true(under.visible)
	assert_true(ident.is_still(), "the game may come in now")
	await StudioIdent.over(get_tree())
	assert_false(StudioIdent.is_up(get_tree()))
	assert_eq(EraSeen.load_seen("studio"), "1")
	EraSeen.save_seen(before, "studio")

func test_nobody_waits_when_there_is_no_film() -> void:
	await StudioIdent.over(get_tree())
	assert_false(StudioIdent.is_up(get_tree()))
