extends GutTest
## The opening movie's scene (CinematicScene), its shots (ShotLayer) and the launch backdrop (TitleBackdrop): it plays, shows the
## line of each shot, keeps only the shots on screen, ends by itself and can be skipped, in English and in Arabic.

func _scene() -> CinematicScene:
	var s: CinematicScene = add_child_autofree(CinematicScene.new())
	s.open()
	return s

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_it_opens_on_black_at_the_first_shot() -> void:
	var s := _scene()
	assert_true(s.visible)
	assert_true(s.is_playing())
	assert_eq(s.layer_count(), 1)
	assert_eq(s.line_alpha(), 0.0)

func test_each_shot_shows_its_line_in_the_players_language() -> void:
	var s := _scene()
	s.seek(CinematicModel.start_of(1) + 3.0)
	assert_eq(s.line_text(), Loc.t("cinematic.line.fire"))
	assert_eq(s.line_alpha(), 1.0)
	TranslationServer.set_locale("ar")
	s.seek(CinematicModel.start_of(4) + 3.0)
	assert_eq(s.line_text(), Loc.t("cinematic.line.house"))
	assert_true(s.line_text().length() > 0)

func test_only_the_shot_on_screen_and_the_one_melting_in_are_kept() -> void:
	var s := _scene()
	s.seek(CinematicModel.start_of(2) - CinematicModel.FADE * 0.5)
	assert_eq(s.layer_count(), 2)
	s.seek(CinematicModel.start_of(3) + 1.0)
	await wait_process_frames(2)
	assert_eq(s.layer_count(), 1)

func test_it_ends_by_itself_and_says_so() -> void:
	var s := _scene()
	watch_signals(s)
	s.seek(CinematicModel.total_seconds() - 0.05)
	s._process(0.2)
	assert_signal_emitted(s, "finished")
	assert_false(s.is_playing())
	assert_false(s.visible)

func test_skipping_fades_out_and_ends_once() -> void:
	var s := _scene()
	watch_signals(s)
	s.seek(5.0)
	s.skip_button().pressed.emit()
	s.skip()
	await wait_for_signal(s.finished, 2.0)
	assert_signal_emit_count(s, "finished", 1)
	assert_false(s.is_playing())
	assert_false(s.visible)

func test_the_skip_button_waits_a_second_then_shows_in_both_languages() -> void:
	var s := _scene()
	assert_eq(s.skip_button().modulate.a, 0.0)
	s.seek(3.0)
	assert_gt(s.skip_button().modulate.a, 0.5)
	assert_eq(s.skip_button().text, Loc.t("cinematic.skip"))
	TranslationServer.set_locale("ar")
	var a: CinematicScene = add_child_autofree(CinematicScene.new())
	a.open()
	assert_eq(a.skip_button().text, Loc.t("cinematic.skip"))
	assert_ne(a.skip_button().text, "cinematic.skip")

func test_a_shot_builds_its_lights_and_particles_from_its_points() -> void:
	var layer: ShotLayer = add_child_autofree(ShotLayer.new())
	var fire := CinematicModel.shot_index("fire")
	layer.setup(fire, ResourceLoader.load(CinematicModel.plate_path("fire")) as Texture2D)
	layer.apply(CinematicModel.view(fire, 0.0), 0.0)
	assert_eq(layer.effect_count(), CinematicModel.fx(fire).size())

func test_the_launch_backdrop_starts_once_and_shows() -> void:
	var b: TitleBackdrop = add_child_autofree(TitleBackdrop.new())
	assert_false(b.is_started())
	b.start()
	b.start()
	assert_true(b.is_started())
	assert_true(b.is_shown())
	b.set_shown(false)
	assert_false(b.is_shown())

func test_the_narration_starts_with_the_line_in_english_and_arabic_and_never_in_french() -> void:
	var s := _scene()
	s.seek(0.2)
	assert_false(s.has_voice(), "not before the line comes in")
	s.seek(CinematicModel.start_of(1) + 1.0)
	assert_true(s.has_voice())
	TranslationServer.set_locale("ar")
	var a: CinematicScene = add_child_autofree(CinematicScene.new())
	a.open()
	a.seek(CinematicModel.start_of(2) + 1.0)
	assert_true(a.has_voice())
	TranslationServer.set_locale("fr")
	var f: CinematicScene = add_child_autofree(CinematicScene.new())
	f.open()
	f.seek(CinematicModel.start_of(2) + 1.0)
	assert_false(f.has_voice())
