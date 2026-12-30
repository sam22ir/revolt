extends GutTest
## The Events page and the pass, the great fort, the album, the last day, the pictures and the life on the map.

class FakeApi:
	extends RefCounted
	var token := "t"
	var posted: Array = []
	var gets := {}
	func get_json(path: String) -> Dictionary:
		return {"ok": gets.has(path), "status": 200 if gets.has(path) else 400, "data": gets.get(path)}
	func post_json(path: String, body: Variant = {}) -> Dictionary:
		posted.append([path, body])
		return {"ok": true, "status": 200, "data": {"ok": true, "now": 5}}

func _event(id: String, score: int, claimable := false, active := true) -> Dictionary:
	return {"key": id + ":1", "id": id, "startsAt": 0, "endsAt": 9_000_000, "active": active, "score": score, "rank": null, "tier": -1 if score < 40 else 0, "tiers": [], "claimed": false, "claimable": claimable, "needsReview": false}

func _season(tier: int, free := 0, premium := false) -> Dictionary:
	return {"season": 1, "startsAt": 0, "endsAt": 9_000_000, "xp": tier * 100 + 30, "tier": tier, "premium": premium, "claimedFree": free, "claimedPremium": 0, "now": 1}

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_events_that_pay_come_first_and_spent_ones_go() -> void:
	var list := LiveModel.events({"events": [_event("supply_route", 10), _event("convoy_hunt", 60, true, false), _event("seasonal_campaign", 0, false, false)]})
	assert_eq(list.map(func(e: Dictionary) -> String: return e["id"]), ["convoy_hunt", "supply_route"])

func test_the_way_to_the_next_reward() -> void:
	var next := LiveModel.next_tier(_event("convoy_hunt", 60))
	assert_eq(next["need"], 150)
	assert_eq(next["tier"], 1)
	assert_eq(LiveModel.next_tier(_event("convoy_hunt", 9999))["tier"], -1)

func test_the_pass_counts_what_waits() -> void:
	assert_eq(LiveModel.pass_ready(_season(3)).size(), 3, "free only")
	assert_eq(LiveModel.pass_ready(_season(3, 0b101)), [{"tier": 2, "track": "free"}])
	assert_eq(LiveModel.pass_ready(_season(3, 0, true)).size(), 6)
	assert_eq(LiveModel.pass_state(_season(3), "premium", 1), "locked")
	assert_almost_eq(float(LiveModel.pass_progress(_season(3))["fraction"]), 0.3, 0.001)
	assert_eq(LiveModel.pass_progress(_season(30)), {})
	assert_eq(LiveModel.pass_ready({}), [])

func test_rewards_add_up() -> void:
	var sum := LiveModel.added([{"resources": {"food": 40}}, {"resources": {"food": 60}, "shards": 2}, {"cosmetic": "skin_sand"}])
	assert_eq(sum[0], {"kind": "resource", "id": "food", "amount": 100})
	assert_eq(sum.size(), 3)

func test_the_page_draws_and_claims() -> void:
	var api := FakeApi.new()
	api.gets = {"/v1/events": {"events": [_event("convoy_hunt", 60, true, false), _event("supply_route", 10)], "now": 1}, "/v1/pass": _season(2)}
	var session := Session.new(api, Clock.new())
	var live := LiveService.new(session)
	await live.load_events()
	await live.load_pass()
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var page: LiveScreen = add_child_autofree(LiveScreen.new())
		page.setup(live, session)
		page.show_tab("events")
		watch_signals(page)
		var claim := page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("live.events.claim"))
		assert_eq(claim.size(), 1)
		(claim[0] as Button).pressed.emit()
		assert_signal_emitted(page, "claim_requested")
		page.show_tab("pass")
		var all := page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == Loc.t("livePage.claimAll", {"count": Fmt.amount(lang, 2)}))
		assert_eq(all.size(), 1)
	await live.claim_pass(LiveModel.pass_ready(live.season))
	assert_eq(api.posted.map(func(p: Array) -> Variant: return p[1]), [{"tier": 1, "track": "free"}, {"tier": 2, "track": "free"}])
	assert_eq(LiveModel.waiting(live.events, live.season), 3)

func test_the_fort_shows_what_may_be_claimed() -> void:
	var part := {"id": "wire", "at": 300, "fallen": true, "claimed": false, "reward": {}}
	assert_eq(FortModel.part_state({"mine": 0}, part), "watch")
	assert_eq(FortModel.part_state({"mine": 5}, part), "ready")
	assert_false(FortModel.is_view(null))

func test_the_album_opens_page_by_page() -> void:
	var state := {"story": {"chapter": 2, "victories": 7}, "sweep": {"survived": 3}, "tale": {"told": 4}, "heroes": {"owned": {"line_breaker": {}}}}
	var pages := AlbumModel.pages(state, "algeria")
	assert_eq(pages.size(), 10, "every chapter to the last day has its painting")
	assert_eq(pages.filter(func(p: Dictionary) -> bool: return p["lived"]).size(), 2)
	assert_eq(AlbumModel.numbers(state).map(func(n: Dictionary) -> int: return n["count"]), [7, 3, 0, 4, 1])
	assert_false(AlbumModel.finished(state, "algeria"))
	state["story"]["chapter"] = 10
	assert_true(AlbumModel.finished(state, "algeria"))
	for land: String in ["vietnam", "island"]:
		assert_true(AlbumModel.finished(state, land), "every land has its ten chapters")
		assert_eq(AlbumModel.pages(state, land).size(), 10, land)

func test_the_last_day_says_the_camps_numbers_and_ends_on_a_tap() -> void:
	var scene: FinaleScene = add_child_autofree(FinaleScene.new())
	watch_signals(scene)
	scene.open({"story": {"chapter": 10, "victories": 21}, "sweep": {"survived": 6}})
	scene._next()
	assert_string_contains(scene._line.text, "21")
	scene._next()
	assert_true(scene._close.visible)
	scene.close()
	assert_signal_emitted(scene, "finished")

func test_pictures_are_cropped_without_stretching() -> void:
	var part := Picture.crop(Vector2(960, 640), Vector2(300, 300), Vector2(0.5, 0.5))
	assert_almost_eq(part.size.x, part.size.y, 0.01)
	assert_almost_eq(part.position.x, 160.0, 0.01)
	assert_eq(Picture.crop(Vector2.ZERO, Vector2(10, 10), Vector2.ZERO), Rect2())
	assert_null(Picture.texture_of("heroes/nobody"))

func test_the_roads_are_walked_the_same_way_at_the_same_time() -> void:
	var lengths := PackedFloat32Array([40.0, 2.0, 27.0])
	var groups := MapLifeModel.groups(lengths, 5_000_000.0)
	assert_eq(groups, MapLifeModel.groups(lengths, 5_000_000.0))
	assert_eq(groups.size(), 5, "the short road is empty")
	for g: Dictionary in groups:
		assert_between(float(g["f"]), 0.0, 1.0)

func test_a_road_as_even_steps() -> void:
	var pts := MapLife.even(PackedVector2Array([Vector2(0, 0), Vector2(3, 0), Vector2(3, 1.2)]), 0.5)
	assert_eq(pts.size(), 9)

func test_a_free_region_says_how_long_it_holds() -> void:
	var free := [{"region": 4, "from": 0, "until": null, "heldUntil": 90_000_000.0}]
	assert_false(MapLifeModel.region_line(free, 4, 1000.0)["danger"])
	assert_true(MapLifeModel.region_line(free, 4, 80_000_000.0)["danger"])
	assert_eq(MapLifeModel.region_line(free, 5, 1000.0), {})
	assert_eq(MapLifeModel.region_line([{"region": 4, "from": 0, "until": null}], 4, 1000.0), {}, "an older server says nothing")
	assert_eq(MapLifeModel.centres(PackedInt32Array([1, 1, 2, 2]), 2, {2: true}), {2: Vector2(1.0, 1.5)})

func test_the_chapters_new_goals_are_counted() -> void:
	var state := {"heroes": {"owned": {"a": {}, "b": {}}}, "lessons": ["x"], "sweep": {"survived": 2}}
	assert_true(StoryModel.progress(state, {"kind": "heroes_owned", "count": 2})["done"])
	assert_eq(StoryModel.progress(state, {"kind": "lessons_studied", "count": 3})["have"], 1)
	assert_true(StoryModel.progress(state, {"kind": "sweeps_survived", "count": 1})["done"])
