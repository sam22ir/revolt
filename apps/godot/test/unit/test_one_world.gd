extends GutTest
## One world of three lands, expeditions, the kinds of fighters, equipment, seasons and the race: the phone's own models and pages.

const DAY := 86400000.0
const NOW := 2.0e12

func after_each() -> void:
	TranslationServer.set_locale("en")
	Loc.background_id = ""
	LandLook.set_map(0, PackedInt32Array())
	CampArt.use_land(LandLook.FIRST)

func _camp() -> Dictionary:
	return {"troops": {"infantry": 100, "scout": 40, "saboteur": 20}, "heroes": {"owned": {"mountain_guide": {"level": 3, "shards": 0}}, "gear": {"chest": {"cloak_1": 4, "cloak_3": 1}, "worn": {"mountain_guide": {"cloak": 2}}}}}

func test_every_land_has_its_regions_its_words_and_its_pictures() -> void:
	var art := WorldArt.load_art()
	for land: String in LandModel.ids():
		assert_true(LandLook.IDS.has(land), land)
		assert_eq((Balance.data()["lands"]["regions"] as Array).count(land), 12, land)
		assert_false(art.frames_of("bush", land).is_empty(), land)
		for lang: String in ["en", "ar"]:
			TranslationServer.set_locale(lang)
			assert_ne(LandLook.title(land), "background.%s.name" % land)
		assert_true(Picture.has("lands/" + land), land)
		for look in 4:
			var piece := "base_%d" % (look + 1) if land == LandLook.FIRST else "base_%d_%s" % [look + 1, land]
			assert_true(MapArt.has(piece), piece)
		Loc.background_id = land
		for who: String in ["yamina", "kaddour", "zohra", "rabah", "salah"]:
			assert_true(Picture.has("people/" + who), "%s of %s" % [who, land])
		for ch in 10:
			assert_true(Picture.has("story/ch%d" % (ch + 1)), "chapter %d of %s" % [ch + 1, land])
		for hero: String in Balance.data()["heroesByBackground"][land]:
			assert_true(Picture.has("heroes/" + hero), hero)

## The whole map's regions: 6 x 6 squares of 32 tiles, straight ones, which is all these tests need.
func _regions(size: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size * size)
	for i in out.size():
		out[i] = (i / size) / 32 * 6 + (i % size) / 32
	return out

func test_every_tile_lies_in_one_of_the_lands() -> void:
	LandLook.set_map(192, _regions(192))
	assert_eq(LandLook.at(40, 40), "island")
	assert_eq(LandLook.at(150, 100), "vietnam")
	assert_eq(LandLook.at(20, 180), "algeria")
	assert_eq(LandLook.at(-9, -9), "island", "the sea past the edge is the nearest land's")
	assert_eq(LandLook.of_camp({"x": 40, "y": 40}), "island")
	assert_eq(LandLook.of_camp({"x": 40, "y": 40, "home": "vietnam"}), "vietnam", "a camp far from home keeps its look")
	LandLook.set_map(64, _regions(64))
	assert_eq(LandLook.at(40, 40), "algeria", "a small map is all of the first land")

func test_the_lands_melt_into_each_other_and_the_lagoon_has_a_shore() -> void:
	var lagoon: Array[Vector2i] = []
	for y in range(20, 45):
		for x in range(100, 130):
			lagoon.append(Vector2i(x, y))
	var field := LandField.build(192, LandLook.grid(192, _regions(192)), lagoon)
	var lanrei: PackedFloat32Array = field["lanrei"]
	var cimarela: PackedFloat32Array = field["cimarela"]
	assert_almost_eq(cimarela[40 * 192 + 40], 1.0, 0.02)
	assert_almost_eq(lanrei[100 * 192 + 150], 1.0, 0.02)
	assert_almost_eq(lanrei[180 * 192 + 20] + cimarela[180 * 192 + 20], 0.0, 0.02)
	assert_between(cimarela[40 * 192 + 95], 0.1, 0.9, "the border is soft")
	var inside := LandField.shore(192, lagoon)
	assert_gt(inside[32 * 192 + 115], 5.0)
	assert_almost_eq(inside[20 * 192 + 115], 0.5, 0.01)
	assert_almost_eq(inside[19 * 192 + 115], -0.5, 0.01)
	assert_eq(inside[100 * 192 + 20], -LandField.SHORE)
	for i: int in LandField.islets(192, lagoon):
		assert_between(i % 192, 104, 126)

func test_nothing_grows_or_is_built_on_the_lagoon() -> void:
	var g := LandPlan.Ground.new()
	g.size = 24
	for i in 24 * 24:
		g.flags.append(Geography.GEO_LAGOON if i / 24 > 6 else 0)
		g.terrain.append(LandPlan.PLAIN)
		g.fertility.append(0.5)
		g.rocks.append(0)
		g.grove.append(0)
	for x in range(1, 23):
		for y in range(9, 22):
			for p: Dictionary in LandPlan.tile_props(g, x, y):
				assert_true(p["group"] in ["boat", "rocks"], p["group"])
	assert_false(MapMath.dry_ground(g.flags, 24, 10, 12, 2, 0))

func test_every_land_builds_its_own_camp() -> void:
	for land: String in LandModel.ids():
		CampArt.use_land(land)
		assert_eq(CampArt.home, land, "the camp of %s is painted" % land)
		for id in CampLayout.BUILDINGS:
			for look in [1, 2, 3, 4]:
				assert_not_null(CampArt.body(id, look), "%s %d" % [id, look])
				assert_gt(CampArt.outline(id, look).size(), 2)
			assert_not_null(CampArt.scaffold(id))
			assert_not_null(CampArt.place(id))
		for item: String in GuideModel.LOOT:
			assert_not_null(CampArt.supply(item))
		assert_not_null(CampArt.water())
		assert_not_null(CampArt.ground_tile(2, 3))

func test_people_walk_clear_of_every_lands_buildings() -> void:
	for land: String in LandModel.ids():
		CampArt.use_land(land)
		var spots := {}
		for w: Dictionary in CampPlaces.standing():
			spots["%s %s" % [w["kind"], w["at"]]] = w["at"]
		for name: String in ["drill", "wounded", "tea", "welcome", "line", "meeting"]:
			for at in CampPlaces.spots(name):
				spots["%s %s" % [name, at]] = at
		for name: String in ["fire", "letter", "yamina", "zohra", "salah", "kaddour", "kaddour_night"]:
			spots[name] = CampPlaces.spot(name)
		for pile: String in CampPlaces.piles():
			spots["pile of " + pile] = CampPlaces.piles()[pile]
		for t: Dictionary in CampPlaces.tents():
			spots["tent %d" % int(t["hq"])] = t["at"]
		for look in range(1, 5):
			var looks := {}
			for id in CampLayout.BUILDINGS:
				looks[id] = look
			for name: String in spots:
				assert_true(Rect2(Vector2.ZERO, CampLayout.WORLD).has_point(spots[name]), "%s of %s" % [name, land])
				assert_eq(CampLayout.building_at(spots[name], looks), "", "%s of %s, look %d" % [name, land, look])
			var ways := {"run": CampPlaces.spots("run"), "way out": CampPlaces.spots("way_out"), "water": CampPlaces.spots("water_way"), "child": CampPlaces.spots("child_way"), "child two": CampPlaces.spots("child_two")}
			for route: String in CampPlaces.routes():
				ways[route] = CampPlaces.route(route)
			for way: String in ways:
				var points: Array[Vector2] = ways[way]
				for i in points.size() - 1:
					for step in 9:
						var at := points[i].lerp(points[i + 1], step / 8.0)
						assert_eq(CampLayout.building_at(at, looks), "", "%s of %s at %s, look %d" % [way, land, at, look])

func test_every_land_has_a_camp_of_its_own_shape() -> void:
	var seen := {}
	for land: String in LandModel.ids():
		CampArt.use_land(land)
		assert_eq(CampPlaces.order().size(), CampLayout.BUILDINGS.size())
		var last := -INF
		for id in CampLayout.BUILDINGS:
			assert_has(CampPlaces.order(), id)
			var at := CampArt.base(id, 1)[1]
			assert_false(seen.has("%s %s" % [id, at]), "%s of %s stands where another land has it" % [id, land])
			seen["%s %s" % [id, at]] = true
		if land != LandLook.FIRST:
			for id in CampPlaces.order():
				var foot := CampArt.base(id, 1)[1].y
				assert_gt(foot, last - 40.0, "%s of %s is drawn in its turn" % [id, land])
				last = maxf(last, foot)

func test_moving_has_a_price_and_a_rest() -> void:
	assert_true(LandModel.can_pay({"food": 10}, {"food": 10.0}))
	assert_false(LandModel.can_pay({"food": 10}, {}))
	assert_gt(int(LandModel.cost(6)["food"]), int(LandModel.cost(5)["food"]))
	assert_eq(LandModel.rest_left(null, NOW), 0.0)
	assert_gt(LandModel.rest_left(NOW, NOW), 0.0)
	assert_eq(LandModel.rest_left(NOW - 9.0 * DAY, NOW), 0.0)

func test_an_expedition_leaves_camps_and_walks_back() -> void:
	var e := {"at": {"x": 50, "y": 60}, "troops": {"infantry": 30, "scout": 5}, "sentAt": NOW, "arriveAt": NOW + 1000.0}
	assert_eq(ExpeditionModel.phase({}, NOW), "")
	assert_eq(ExpeditionModel.phase(e, NOW), "leaving")
	assert_eq(ExpeditionModel.phase(e, NOW + 1000.0), "camped")
	assert_eq(ExpeditionModel.phase(e.merged({"homeAt": NOW + 5000.0}), NOW + 1000.0), "returning")
	assert_eq(ExpeditionModel.left(e, NOW), 1000.0)
	assert_eq(ExpeditionModel.fighters(e), 35)
	assert_eq(ExpeditionModel.tile(e, NOW), Vector2i(-1, -1), "nobody marches from tents that are not up")
	assert_eq(ExpeditionModel.tile(e, NOW + 1000.0), Vector2i(50, 60))
	assert_true(ExpeditionModel.leaves_from_tents(e, NOW + 1000.0, Vector2i(5, 5), Vector2i(48, 55)))
	assert_false(ExpeditionModel.leaves_from_tents(e, NOW + 1000.0, Vector2i(5, 5), Vector2i(9, 9)))
	assert_false(ExpeditionModel.leaves_from_tents(e.merged({"troops": {}}, true), NOW + 1000.0, Vector2i(5, 5), Vector2i(48, 55)))
	assert_eq(ExpeditionModel.field_state({"troops": {"infantry": 1}, "expedition": e})["troops"], e["troops"])

func test_a_share_of_the_fighters_is_picked_from_every_kind() -> void:
	var home := {"infantry": 100, "scout": 40, "saboteur": 20}
	for n in [0, 1, 7, 80, 159, 160, 500]:
		var picked := ExpeditionModel.pick(home, n)
		assert_eq(KindModel.count(picked), mini(n, 160), str(n))
		for id: String in home:
			assert_between(int(picked[id]), 0, int(home[id]))
	assert_eq(KindModel.count(ExpeditionModel.pick({}, 5)), 0)

func test_tents_are_found_like_a_camp() -> void:
	var snap := {"bases": [], "outposts": [{"tag": "A", "x": 4, "y": 5, "mine": true, "alliance": null, "home": "algeria"}]}
	var seen := ExpeditionModel.with_tents(snap)
	assert_eq(snap["bases"], [], "the server's answer is left as it is")
	assert_true(seen["bases"][0]["tents"])
	assert_eq(ExpeditionModel.with_tents({"bases": []}), {"bases": []})
	var info := TileModel.info(seen.merged({"hqs": [], "npcs": [], "sites": [], "villages": [], "liberations": []}), 4, 5, "plain")
	assert_eq(info["kind"], "own")
	var v := TileModel.view(info, 4, 5, "", [], NOW, {"expedition": {"troops": {"infantry": 12}, "arriveAt": NOW - 1.0}})
	assert_true(v["call_home"])
	assert_string_contains(v["desc"], "12")
	var early := TileModel.view(info, 4, 5, "", [], NOW, {"expedition": {"troops": {"infantry": 12}, "arriveAt": NOW + 60000.0}})
	assert_false(early["call_home"], "they are still walking there")

func test_each_kind_has_its_moment() -> void:
	assert_eq(KindModel.best("moving"), "scout")
	assert_eq(KindModel.best("camped"), "infantry")
	assert_eq(KindModel.best("dug_in"), "saboteur")
	assert_eq(KindModel.word("infantry", "moving"), "")
	assert_eq(KindModel.word("saboteur", "moving"), "weak")
	assert_almost_eq(KindModel.force({"infantry": 50}, "moving"), 50.0, 0.001)
	assert_gt(KindModel.force({"scout": 50}, "moving"), KindModel.force({"scout": 50}, "dug_in"))
	for id: String in KindModel.ids():
		assert_true(HudIcon.NAMES.has("troop_" + id), id)

func test_the_danger_ring_counts_what_the_kinds_are_worth() -> void:
	var npc := {"id": "x", "kind": "convoy", "level": 5}
	var stands := TacticModel.posture("x", "convoy")
	var best := KindModel.best(stands)
	var plain := DangerModel.of(npc, {"infantry": 100}, {})
	var right := DangerModel.of(npc, {best: 100}, {})
	assert_eq(int(right["home"]), 100)
	assert_gte(float(right["share"]), float(plain["share"]))

func test_equipment_counts_wears_and_sews() -> void:
	var s := _camp()
	assert_eq(GearModel.worn(s, "mountain_guide", "cloak"), 2)
	assert_eq(GearModel.worn(s, "nobody", "cloak"), 0)
	assert_eq(GearModel.worn({}, "mountain_guide", "cloak"), 0)
	assert_eq(GearModel.pieces(s, "cloak"), [{"grade": 3, "count": 1}, {"grade": 1, "count": 4}])
	assert_true(GearModel.can_merge(s, "cloak", 1))
	assert_false(GearModel.can_merge(s, "cloak", 3))
	assert_true(GearModel.better_waits(s, "mountain_guide", "cloak"))
	assert_false(GearModel.better_waits(s, "mountain_guide", "boots"))
	var bare := s.duplicate(true)
	bare["heroes"].erase("gear")
	var led := {"lead": "mountain_guide", "deputies": []}
	assert_gt(int(MarchModel.hero_bonus(s, led)["defense"]), int(MarchModel.hero_bonus(bare, led)["defense"]))
	for slot: String in GearModel.slots():
		assert_true(HudIcon.NAMES.has("gear_" + slot), slot)
		for lang: String in ["en", "ar"]:
			TranslationServer.set_locale(lang)
			for g in GearModel.max_grade():
				assert_false(GearModel.effect_text(slot, g + 1).contains("gear."), slot)

func _war(phase: String) -> Dictionary:
	var r := {"resources": {"food": 10}, "shards": 2}
	var names := [{"board": "players", "rank": 1, "name": "Ziri", "tag": "MTF", "score": 9}, {"board": "alliances", "rank": 1, "name": "Foxes", "tag": "MTF", "score": 9}]
	var v := {"phase": phase, "index": 0, "startsAt": NOW - 40.0 * DAY, "capitalAt": NOW - 5.0 * DAY, "closesAt": NOW + 7.0 * DAY, "endsAt": NOW + 9.0 * DAY, "now": NOW, "held": 10, "players": 3, "walls": 4000, "damage": 1500, "mine": 100, "points": 60, "step": 0,
		"steps": [{"points": 50, "reward": r}, {"points": 300, "reward": r}], "fallReward": r, "posture": "dug_in", "readyAt": 0, "leaders": names, "claim": null, "past": [{"season": 0, "names": names}]}
	return v.merged({"fall": {"at": NOW, "name": "Ziri", "alliance": "MTF"}, "claim": {"season": 0, "reward": r}}, true) if phase == "free" else v

func test_the_season_walks_from_the_regions_to_freedom() -> void:
	var v := _war("capital")
	assert_eq(SeasonModel.way({"phase": "before"}, NOW), 0.0)
	assert_between(SeasonModel.way(v, NOW), 0.5, 1.0)
	assert_eq(SeasonModel.way(_war("free"), NOW), 1.0)
	assert_eq(SeasonModel.walls_left(v), 2500)
	assert_eq(SeasonModel.walls_left(v.merged({"damage": 9999}, true)), 0)
	assert_eq(SeasonModel.weaker(v), 10)
	assert_eq(SeasonModel.weaker(v.merged({"held": 90}, true)), 30)
	assert_true(SeasonModel.calls(v, NOW))
	assert_false(SeasonModel.calls(v.merged({"readyAt": NOW + 5.0}, true), NOW))
	assert_true(SeasonModel.calls(_war("free"), NOW))
	assert_false(SeasonModel.is_view({"phase": "party"}))

func test_more_and_better_suited_fighters_shake_the_walls_more() -> void:
	var few := SeasonModel.expect({"infantry": 50}, "assault", "dug_in", 1.0)
	assert_gt(int(SeasonModel.expect({"infantry": 200}, "assault", "dug_in", 1.0)["damage"]), int(few["damage"]))
	assert_gt(int(SeasonModel.expect({"saboteur": 50}, "assault", "dug_in", 1.0)["damage"]), int(few["damage"]))
	assert_gt(int(few["damage"]), int(SeasonModel.expect({"infantry": 50}, "ambush", "dug_in", 1.0)["damage"]))
	assert_eq(int(SeasonModel.expect({}, "assault", "dug_in", 1.0)["damage"]), 0)

func test_the_season_page_draws_every_phase_in_both_directions() -> void:
	var session := Session.new(null, Clock.new())
	session.state = _camp()
	var live := LiveService.new(session)
	for lang: String in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		for phase: String in ["before", "regions", "capital", "free", "truce"]:
			live.war = _war(phase)
			var page: SeasonView = add_child_autofree(SeasonView.new())
			page.size.x = 1000.0
			page.setup(live, session)
			page.tick(int(NOW))
			page.refresh()
			assert_gt(page.get_child_count(), 0, phase)
			for l: Label in page.find_children("*", "Label", true, false):
				assert_false(l.text.begins_with("season.") or l.text.contains("{{"), l.text)
			var buttons := page.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
			assert_eq(buttons.has(Loc.t("season.attack")), phase == "capital", phase)
			assert_eq(buttons.has(Loc.t("season.claim")), phase == "free", phase)

func test_the_race_lists_the_alliances_and_pays_once() -> void:
	var live := LiveService.new(Session.new(null, Clock.new()))
	var r := {"resources": {"food": 5}}
	live.contest = {"endsAt": NOW, "least": 300, "rows": [{"rank": 1, "name": "Foxes", "tag": "MTF", "points": 400, "mine": true}], "prizes": [r, r, r, r], "last": {"rank": 2, "points": 350, "prize": r, "waits": true}}
	for waits: bool in [true, false]:
		live.contest["last"]["waits"] = waits
		var panel: ContestPanel = add_child_autofree(ContestPanel.new())
		panel.setup(live)
		panel.refresh()
		assert_eq(panel.find_children("*", "Button", true, false).size(), 1 if waits else 0)
		assert_eq(ContestPanel.waits(live.contest), waits)
	assert_false(ContestPanel.is_view({}))
