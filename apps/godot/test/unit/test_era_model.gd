extends GutTest
## EraModel reads the server's era timeline; Session keeps the newest one and ignores a malformed or older one.

const DAY := 86_400_000
const OPEN := 1_000_000

func _timeline(era: String, notice: bool) -> Dictionary:
	return {"era": era, "openedAt": OPEN, "noticeAt": OPEN + 11 * DAY, "transitionAt": OPEN + 14 * DAY, "noticeActive": notice}

## Session sets the modern names when it takes a modern timeline; other tests expect the first era.
func after_each() -> void:
	Loc.era_id = ""

func test_parse_takes_a_well_formed_timeline() -> void:
	assert_eq(EraModel.parse(_timeline("liberation", false)), _timeline("liberation", false))
	var none := {"era": "modern", "openedAt": null, "noticeAt": null, "transitionAt": null, "noticeActive": false}
	assert_eq(EraModel.parse(none), none)

func test_parse_refuses_anything_malformed() -> void:
	for bad: Variant in [null, "liberation", [], {}, {"era": "bronze", "noticeActive": false}, {"era": "modern"},
			{"era": "modern", "noticeActive": false, "transitionAt": "soon"}]:
		assert_eq(EraModel.parse(bad), {}, str(bad))

func test_era_defaults_to_the_first_one() -> void:
	assert_eq(EraModel.era_of({}), "liberation")
	assert_eq(EraModel.era_of(_timeline("modern", false)), "modern")

func test_time_to_the_jump_never_goes_below_zero() -> void:
	var t := _timeline("liberation", true)
	assert_eq(EraModel.ms_to_transition(t, OPEN + 13 * DAY), DAY)
	assert_eq(EraModel.ms_to_transition(t, OPEN + 20 * DAY), 0)
	assert_eq(EraModel.ms_to_transition({}, OPEN), -1)

func test_the_session_keeps_the_newest_era() -> void:
	var s := Session.new(RefCounted.new(), Clock.new())
	s.ticks = func() -> int: return 0
	assert_eq(s.era, {})
	s.apply({"now": 2_000, "era": _timeline("liberation", true)})
	assert_eq(EraModel.era_of(s.era), "liberation")
	s.apply({"now": 3_000, "era": {"era": "bronze"}})
	assert_eq(s.era, _timeline("liberation", true), "a malformed era is ignored")
	s.apply({"now": 4_000, "era": _timeline("modern", false)})
	assert_eq(EraModel.era_of(s.era), "modern")
	s.apply({"now": 3_500, "era": _timeline("liberation", true)})
	assert_eq(EraModel.era_of(s.era), "modern", "an older reply does not move the era back")

func test_the_screens_are_built_again_only_when_the_look_changes() -> void:
	assert_false(EraModel.redraw_needed("", "liberation"), "a fresh install in the first era draws as it is")
	assert_false(EraModel.redraw_needed("liberation", ""))
	assert_true(EraModel.redraw_needed("liberation", "modern"))
	assert_true(EraModel.redraw_needed("", "modern"))
	assert_true(EraModel.redraw_needed("modern", "liberation"), "a server that goes back (the test switch) draws the camp again")
	assert_false(EraModel.redraw_needed("modern", "modern"))

func test_troops_of_era() -> void:
	assert_eq(EraModel.troops_of("liberation"), ["infantry", "scout", "saboteur"])
	assert_eq(EraModel.troops_of(""), ["infantry", "scout", "saboteur"])
	assert_eq(EraModel.troops_of("modern"), ["infantry", "sniper", "tank", "truck"])

func test_the_enemy_is_the_ash_legion_in_the_modern_era() -> void:
	TranslationServer.set_locale("en")
	Loc.era_id = ""
	assert_eq(Loc.t("npc.patrol.name"), "Colonial patrol")
	Loc.era_id = "modern"
	assert_string_contains(Loc.t("npc.patrol.name"), "Ash Legion")
	assert_string_contains(Loc.t("npc.outpost.desc"), "Iron Crown")

func test_water_and_fuel_show_only_in_the_modern_era() -> void:
	for id in ["food", "materiel", "funds", "support"]:
		assert_true(HudTop.shown_in_era(id, "liberation"))
	assert_false(HudTop.shown_in_era("water", "liberation"))
	assert_false(HudTop.shown_in_era("fuel", ""))
	assert_true(HudTop.shown_in_era("water", "modern"))
	assert_true(HudTop.shown_in_era("fuel", "modern"))
