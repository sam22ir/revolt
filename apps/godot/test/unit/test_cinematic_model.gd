extends GutTest
## The opening movie's timeline (CinematicModel): lengths, the crossfades, the subtitle, the camera framing, and that every picture,
## point of light and line of text it names exists.

const VIEWPORTS := [Vector2(720, 1290), Vector2(1080, 1920), Vector2(1080, 2400), Vector2(1920, 1080), Vector2(800, 800)]

func test_the_movie_is_about_forty_seconds_in_six_shots() -> void:
	assert_eq(CinematicModel.count(), 6)
	assert_almost_eq(CinematicModel.total_seconds(), 40.0, 2.0)

func test_every_shot_has_its_plate_its_points_and_its_lines() -> void:
	for i in CinematicModel.count():
		var id := CinematicModel.shot_id(i)
		assert_true(ResourceLoader.exists(CinematicModel.plate_path(id)), "plate %s" % id)
		for spec: Dictionary in CinematicModel.fx(i):
			if spec.has("anchor"):
				var p := CinematicModel.anchor(id, String(spec["anchor"]))
				assert_gte(p.x, 0.0, "%s has no point %s" % [id, spec["anchor"]])
		var key := CinematicModel.line_key(i)
		TranslationServer.set_locale("en")
		var en := Loc.t(key)
		TranslationServer.set_locale("ar")
		var ar := Loc.t(key)
		TranslationServer.set_locale("en")
		assert_ne(en, key, "en text for %s" % key)
		assert_ne(ar, key, "ar text for %s" % key)
		assert_ne(en, ar)

func test_it_starts_from_black_with_no_line_yet() -> void:
	var s := CinematicModel.state(0.0)
	assert_eq(s["shot"], 0)
	assert_eq(s["next"], -1)
	assert_eq(float(s["black"]), 1.0)
	assert_eq(float(s["line_alpha"]), 0.0)
	assert_false(s["done"])

func test_a_line_shows_in_the_middle_of_its_shot_and_is_gone_at_the_end_of_it() -> void:
	var mid := CinematicModel.state(CinematicModel.start_of(1) + 3.0)
	assert_eq(mid["shot"], 1)
	assert_eq(float(mid["line_alpha"]), 1.0)
	assert_eq(mid["line"], CinematicModel.line_key(1))
	var end := CinematicModel.state(CinematicModel.start_of(2) - 0.01)
	assert_lt(float(end["line_alpha"]), 0.05)

func test_the_next_shot_melts_in_over_the_last_seconds_of_this_one() -> void:
	var before := CinematicModel.state(CinematicModel.start_of(2) - CinematicModel.FADE - 0.1)
	assert_eq(before["next"], -1)
	var half := CinematicModel.state(CinematicModel.start_of(2) - CinematicModel.FADE * 0.5)
	assert_eq(half["shot"], 1)
	assert_eq(half["next"], 2)
	assert_almost_eq(float(half["mix"]), 0.5, 0.01)
	var at := CinematicModel.state(CinematicModel.start_of(2))
	assert_eq(at["shot"], 2)
	assert_eq(at["next"], -1)

func test_the_last_shot_has_no_next_and_the_movie_ends_dissolving() -> void:
	var total := CinematicModel.total_seconds()
	var late := CinematicModel.state(total - 0.01)
	assert_eq(late["shot"], CinematicModel.count() - 1)
	assert_eq(late["next"], -1)
	assert_false(late["done"])
	assert_gt(float(late["dissolve"]), 0.95)
	assert_true(CinematicModel.state(total)["done"])
	assert_true(CinematicModel.state(total + 50.0)["done"])
	assert_eq(float(CinematicModel.state(total - 5.0)["dissolve"]), 0.0)

func test_time_before_the_start_is_the_start() -> void:
	assert_eq(CinematicModel.state(-3.0), CinematicModel.state(0.0))

func test_the_movie_ends_on_the_launch_screens_picture() -> void:
	var last := CinematicModel.count() - 1
	assert_eq(CinematicModel.shot_id(last), "camp")
	var end := CinematicModel.view(last, float(CinematicModel.SHOTS[last]["secs"]))
	var rest := CinematicModel.rest_view(0.0)
	assert_almost_eq(float(end["zoom"]), float(rest["zoom"]), 0.001)
	assert_almost_eq((end["at"] as Vector2).x, (rest["at"] as Vector2).x, 0.001)
	assert_almost_eq((end["at"] as Vector2).y, (rest["at"] as Vector2).y, 0.001)

func test_the_camera_moves_straight_between_its_two_poses() -> void:
	var a := CinematicModel.view(0, 0.0)
	var b := CinematicModel.view(0, float(CinematicModel.SHOTS[0]["secs"]))
	var mid := CinematicModel.view(0, float(CinematicModel.SHOTS[0]["secs"]) * 0.5)
	assert_almost_eq(float(mid["zoom"]), (float(a["zoom"]) + float(b["zoom"])) * 0.5, 0.001)
	assert_eq(CinematicModel.view(0, -5.0), a)
	assert_eq(CinematicModel.view(0, 500.0), b)

func test_the_framing_always_fills_the_screen_inside_the_plate() -> void:
	for vp: Vector2 in VIEWPORTS:
		for i in CinematicModel.count():
			for local in [0.0, 2.0, 4.0, 7.5]:
				var v := CinematicModel.view(i, local)
				var rect := CinematicModel.view_rect(vp, float(v["zoom"]), v["at"])
				assert_gte(rect.position.x, -0.01)
				assert_gte(rect.position.y, -0.01)
				assert_lte(rect.end.x, CinematicModel.PLATE_SIZE.x + 0.01)
				assert_lte(rect.end.y, CinematicModel.PLATE_SIZE.y + 0.01)
				# The picture covers the whole screen: the part of it shown scales up to exactly the viewport.
				assert_almost_eq(rect.size.x * CinematicModel.scale_for(vp, float(v["zoom"])), vp.x, 0.5)

func test_a_plate_point_lands_where_the_framing_puts_it() -> void:
	var vp := Vector2(720, 1290)
	var view := {"zoom": 1.5, "at": Vector2(0.5, 0.5)}
	var centre := CinematicModel.PLATE_SIZE * 0.5
	var p := CinematicModel.to_screen(vp, view, centre)
	assert_almost_eq(p.x, vp.x * 0.5, 0.5)
	assert_almost_eq(p.y, vp.y * 0.5, 0.5)
	# Zoomed in, a point 100 plate pixels off the centre is 100 x scale pixels off the screen's.
	var q := CinematicModel.to_screen(vp, view, centre + Vector2(100, 0))
	assert_almost_eq(q.x - p.x, 100.0 * CinematicModel.scale_for(vp, 1.5), 0.01)

func test_a_flame_flickers_inside_zero_and_one_and_differs_by_seed() -> void:
	var differs := false
	for k in 200:
		var t := k * 0.05
		var f := CinematicModel.flicker(t, 1.0)
		assert_between(f, 0.0, 1.0)
		if absf(f - CinematicModel.flicker(t, 2.7)) > 0.05:
			differs = true
	assert_true(differs)

func test_the_same_time_always_gives_the_same_state() -> void:
	assert_eq(CinematicModel.state(17.3), CinematicModel.state(17.3))
	assert_eq(CinematicModel.flicker(3.3, 1.7), CinematicModel.flicker(3.3, 1.7))

func test_every_shot_is_narrated_in_english_and_arabic_and_the_clip_fits_its_shot() -> void:
	for lang: String in CinematicModel.VOICE_LANGUAGES:
		for i in CinematicModel.count():
			var path := CinematicModel.voice_path(i, lang)
			assert_true(ResourceLoader.exists(path), path)
			var clip := load(path) as AudioStream
			assert_not_null(clip, path)
			if clip != null:
				var room := float(CinematicModel.SHOTS[i]["secs"]) - CinematicModel.LINE_DELAY - CinematicModel.LINE_OUT
				assert_lt(clip.get_length(), room, "%s runs %.2f s into a %.2f s window" % [path, clip.get_length(), room])
				assert_gt(clip.get_length(), 1.5, path)

func test_french_has_subtitles_only() -> void:
	assert_eq(CinematicModel.voice_path(0, "fr"), "")
	assert_eq(CinematicModel.voice_path(0, ""), "")
