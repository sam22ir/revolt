extends GutTest
## The camp's own people, the hour, and what they say about what happens (scripts/people, camp_day.gd, camp_light.gd): all worked out from the
## summary and the time.

const NOW := 1_793_800_000_000
const LEVELS := {"hq": 5, "farm": 1, "armory": 1, "treasury": 1, "barracks": 1, "hero_hall": 1, "infirmary": 1, "watchtower": 1, "academy": 1}

func after_each() -> void:
	TranslationServer.set_locale("en")

func _sum(state := {}, queue: Variant = null, amounts := {}, levels := LEVELS) -> Dictionary:
	var s := CampSummary.build(levels, queue, state, amounts)
	s["people"] = true
	return s

## A moment at a share of the camp's day.
func _at(phase: float) -> int:
	return NOW - posmod(NOW, CampDay.CYCLE_MS) + int(phase * CampDay.CYCLE_MS)

func _find(list: Array, id: String) -> Dictionary:
	for f: Dictionary in list:
		if f["id"] == id:
			return f
	return {}

func test_the_light_changes_smoothly_and_closes_on_itself() -> void:
	var last := CampDay.light(_at(0.9999))
	for i in 1000:
		var l := CampDay.light(_at(i / 1000.0))
		assert_lt(absf(float(l["night"]) - float(last["night"])), 0.06, "night at %d" % i)
		assert_lt(absf((l["tint"] as Color).r - (last["tint"] as Color).r), 0.06, "tint at %d" % i)
		last = l
	assert_eq(CampDay.light(_at(0.3)), {"tint": Color.WHITE, "night": 0.0}, "the painted day")
	assert_eq(CampDay.light(_at(0.85))["night"], 1.0)
	assert_eq([CampDay.part(_at(0.01)), CampDay.part(_at(0.3)), CampDay.part(_at(0.65)), CampDay.part(_at(0.9))], ["morning", "day", "evening", "night"])
	assert_between(CampDay.phase(-5), 0.0, 1.0, "a clock before the epoch")

func test_nobody_lives_in_a_camp_that_has_no_people() -> void:
	assert_eq(CampPeople.figures(CampSummary.build(LEVELS, null, {}, {}), NOW), [])

func test_each_one_comes_with_their_building() -> void:
	var bare := _sum({}, null, {}, {"hq": 1, "farm": 0, "armory": 0, "treasury": 0, "barracks": 0, "hero_hall": 0, "infirmary": 0, "watchtower": 0, "academy": 0})
	assert_eq(CampPeople.IDS.filter(func(w: String) -> bool: return CampPeople.lives_here(w, bare)), ["kaddour", "salah"])
	assert_eq(CampPeople.IDS.filter(func(w: String) -> bool: return CampPeople.lives_here(w, _sum())), CampPeople.IDS)

func test_everyone_is_on_open_ground_at_every_hour_and_look() -> void:
	var wounded := {"wounded": {"infantry": 5}}
	var home := {"at": NOW, "result": "victory", "lost": 0}
	for look in range(1, 5):
		var looks := {}
		for id in CampLayout.BUILDINGS:
			looks[id] = look
		for i in 240:
			var now := _at(i / 240.0) + i * 137
			var s := _sum(wounded if i % 2 == 0 else {})
			s["story"] = "news" if i % 3 == 0 else ""
			s["story_since"] = now - (i % 40) * 1000
			s["home"] = home.merged({"at": now - 3000, "lost": i % 2}, true)
			for f: Dictionary in CampPeople.figures(s, now):
				assert_eq(CampLayout.building_at(f["at"], looks), "", "%s at %s, look %d" % [f["id"], f["at"], look])
				assert_between(float(f["alpha"]), 0.0, 1.0)
				assert_has(FigureLibrary.clips_of(f["kind"]), f["clip"], str(f["id"]))
	pass_test("walked a whole day")

func test_salah_works_on_every_building_site_from_open_ground() -> void:
	for id: String in CampLayout.BUILDINGS:
		for look in range(1, 5):
			var at := CampPeople.site_of(id, look)
			assert_false(Geometry2D.is_point_in_polygon(at, CampArt.outline(id, look)), "%s look %d" % [id, look])

func test_an_errand_rests_at_both_ends_and_never_jumps() -> void:
	var last := Vector2.INF
	var still := 0
	for t in range(0, 120000, 100):
		var f := CampPeople.errand("rabah", CampPlaces.spots("run"), CampPeople.RUN_SPEED, CampPeople.RUN_REST_S, NOW + t)
		if last != Vector2.INF:
			assert_lt(last.distance_to(f["at"]), 5.0, "at %d" % t)
			still += 1 if last == f["at"] else 0
		last = f["at"]
	assert_gt(still, 200)

func test_kaddour_walks_up_with_news_and_waits() -> void:
	var s := _sum()
	s["story"] = "news"
	s["story_since"] = _at(0.3)
	assert_eq(_find(CampPeople.figures(s, _at(0.3)), "who:kaddour")["clip"], "walk")
	assert_eq(_find(CampPeople.figures(s, _at(0.3) + 60000), "who:kaddour")["at"], CampPlaces.spots("meeting")[-1])

func test_every_line_has_its_words_and_its_voice() -> void:
	for lang: String in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for who in CampPeople.IDS:
			for key: String in ["name", "role"]:
				assert_ne(Loc.t("people.%s.%s" % [who, key]), "people.%s.%s" % [who, key], lang)
			for line: String in CampPeople.LINES[who]:
				var key := "people.%s.say.%s" % [who, line]
				assert_ne(Loc.t(key), key, lang)
	for who in CampPeople.IDS:
		assert_true(FigureLibrary.has(who))
		assert_true(Picture.has("people/" + who), who)
		for line: String in CampPeople.LINES[who]:
			assert_true(ResourceLoader.exists(GameSound.VOICE % [who, line]), "%s %s" % [who, line])

func test_what_they_say_fits_the_moment() -> void:
	var day := _at(0.3)
	var hurt := _sum({"wounded": {"infantry": 3}})
	assert_eq(CampPeople.line("zohra", hurt, day, 0), "hurt")
	for pick in 9:
		assert_ne(CampPeople.line("zohra", hurt, day, pick), "hello2", "she never says no one is hurt when someone is")
	assert_has(CampPeople.now_lines("yamina", _sum({}, null, {"food": 1.0}), day), "low")
	assert_has(CampPeople.now_lines("salah", _sum({}, {"building": "farm", "startedAt": day, "endsAt": day + 1}), day), "building")
	assert_has(CampPeople.now_lines("kaddour", _sum(), _at(0.9)), "night")
	assert_does_not_have(CampPeople.now_lines("kaddour", _sum(), day), "night")
	for who in CampPeople.IDS:
		for pick in range(-3, 8):
			assert_has(CampPeople.LINES[who], CampPeople.line(who, hurt, _at(0.9), pick))

func _march(depart: int, back: int, outcome: Variant = null) -> Dictionary:
	return {"id": "m1", "departAt": depart, "arriveAt": (depart + back) / 2, "returnAt": back, "heroes": {"lead": "mountain_guide"}, "outcome": outcome}

func _lines(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> String: return "%s:%s" % [e["who"], e["line"]])

func test_a_building_is_talked_about_when_it_starts_and_when_it_stands() -> void:
	var idle := _sum()
	var busy := _sum({}, {"building": "farm", "startedAt": NOW, "endsAt": NOW + 1000})
	assert_eq(_lines(CampEvents.between(idle, busy, NOW, NOW + 16)), ["salah:building"])
	assert_eq(_lines(CampEvents.between(busy, idle, NOW, NOW + 16)), ["salah:built"])
	assert_eq(CampEvents.between(busy, busy, NOW, NOW + 16), [], "said once")

func test_a_march_is_seen_off_and_welcomed_home() -> void:
	var out := _sum({"marches": [_march(NOW, NOW + 60000)]})
	assert_eq(_lines(CampEvents.between(_sum(), out, NOW - 10, NOW + 6)), ["rabah:leaving"])
	var won := _sum({"marches": [_march(NOW, NOW + 60000, {"result": "victory", "lost": {"infantry": 0}})]})
	var seen := CampEvents.between(won, won, NOW + 47990, NOW + 48010)
	assert_eq(_lines(seen), ["rabah:back"])
	assert_eq(seen[0]["home"], {"at": NOW + 60000, "result": "victory", "lost": 0})
	# The server drops the march once it is home: the last list still tells how it went.
	assert_eq(_lines(CampEvents.between(won, _sum(), NOW + 59990, NOW + 60010)), ["yamina:feast"])

func test_the_fallen_are_mourned_not_cheered() -> void:
	var hard := _sum({"marches": [_march(NOW, NOW + 60000, {"result": "victory", "lost": {"infantry": 4}})]})
	var e := CampEvents.between(hard, _sum(), NOW + 59990, NOW + 60010)
	assert_eq(_lines(e), ["kaddour:lost"])
	var s := _sum()
	s["home"] = {"at": NOW, "result": "victory", "lost": 4}
	var kinds := CampPeople.figures(s, NOW + 5000).map(func(f: Dictionary) -> String: return f["kind"])
	assert_has(kinds, "mourner")
	assert_does_not_have(kinds, "crowd")
	s["home"]["lost"] = 0
	assert_has(CampPeople.figures(s, NOW + 5000).map(func(f: Dictionary) -> String: return f["kind"]), "crowd")
	assert_does_not_have(CampPeople.figures(s, NOW + CampPeople.HOME_MS + 1).map(func(f: Dictionary) -> String: return f["kind"]), "crowd")

func test_nothing_old_is_told_after_a_while_away() -> void:
	var busy := _sum({}, {"building": "farm", "startedAt": NOW, "endsAt": NOW + 1000})
	assert_eq(CampEvents.between(busy, _sum(), NOW, NOW + CampEvents.STALE_MS + 1), [])
	assert_eq(CampEvents.between(busy, _sum(), NOW, NOW - 5), [], "a clock that steps back")
	assert_eq(CampEvents.between({}, _sum(), NOW, NOW + 5), [])

func test_the_hero_walks_in_front() -> void:
	var s := _sum({"marches": [_march(NOW, NOW + 600000)]})
	assert_has(CampCast.cast(s, NOW + 5000).map(func(f: Dictionary) -> String: return f["kind"]), "leader")

func _view(summary: Dictionary) -> BaseView:
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	var view := BaseView.new()
	view.layer = layer
	layer.add_child(view)
	view.build()
	view.apply_fit(Vector2(1080, 1920), 0.0, 0.0)
	view.set_state(LEVELS, null, _at(0.3), summary)
	return view

func test_tapping_one_of_the_five_shows_their_name_and_line() -> void:
	var view := _view(_sum())
	assert_true(view.talk_at(CampPlaces.spot("yamina") - Vector2(0, 20)))
	assert_true(view.talk_text().begins_with(Loc.t("people.yamina.name")), view.talk_text())

func test_tapping_kaddour_with_news_asks_for_the_story() -> void:
	var s := _sum()
	s["story"] = "news"
	s["story_since"] = _at(0.3) - 60000
	var view := _view(s)
	watch_signals(view)
	assert_true(view.talk_at(CampPlaces.spots("meeting")[-1] - Vector2(0, 20)))
	assert_signal_emitted(view, "story_tapped")

func test_they_speak_up_by_themselves_unless_the_opening_is_on() -> void:
	var view := _view(_sum())
	var busy := _sum({}, {"building": "farm", "startedAt": _at(0.3), "endsAt": _at(0.3) + 60000})
	view.set_state(LEVELS, {"building": "farm", "startedAt": _at(0.3), "endsAt": _at(0.3) + 60000}, _at(0.3) + 5000, busy)
	assert_true(view.talk_text().begins_with(Loc.t("people.salah.name")), view.talk_text())
	var hushed := _view(_sum())
	hushed.quiet = true
	hushed.set_state(LEVELS, null, _at(0.3) + 5000, busy)
	assert_eq(hushed.talk_text(), "")

func test_a_bubble_stays_on_the_screen_when_its_speaker_is_off_it() -> void:
	var view := _view(_sum())
	view.zoom_about(2.0, Vector2(540, 200))
	view._say("yamina", "hello1", _at(0.3))
	view.set_state(LEVELS, null, _at(0.3) + 16, _sum())
	var at: Vector2 = view.layer.offset + view._talk.position * view.layer.scale
	assert_true(Rect2(0, 0, 1080, 1920).has_point(at), str(at))
	assert_true(view._talk.visible)

func test_long_lines_break_at_a_space_near_the_middle() -> void:
	assert_eq(BaseView.broken("short"), "short")
	assert_eq(BaseView.broken("one two three four five six seven"), "one two three four\nfive six seven")
	assert_eq(BaseView.broken("a".repeat(60)), "a".repeat(60))

func test_the_lamps_are_lit_at_night_only_and_only_where_something_stands() -> void:
	var light := CampLight.new()
	add_child_autofree(light)
	light.show_time(_at(0.3), LEVELS, _sum())
	assert_false(light.visible, "the day costs nothing")
	light.show_time(_at(0.85), LEVELS, _sum())
	assert_true(light.visible)
	light.show_time(-1)
	assert_false(light.visible)
	assert_gt(CampLight.lamps(LEVELS, _sum()).size(), CampLight.lamps({"farm": 0}, _sum({}, null, {}, {"hq": 1, "farm": 0})).size())
