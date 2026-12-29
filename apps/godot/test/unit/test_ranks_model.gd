extends GutTest
## RanksModel: the boards of each tab, the rows and pinned place read from the server's reply, cards, and the Hall.

## A server that never answers: the tabs are drawn from the session's era alone.
class FakeApi:
	extends Api
	func get_json(_path: String) -> Dictionary:
		return {"ok": false, "error": "offline"}

func _entry(rank: int, name: String, card: Dictionary, badge := 0, mine := false) -> Dictionary:
	return {"rank": rank, "name": name, "score": 100 - rank, "mine": mine, "badge": badge, "card": card}

func test_tabs_hold_their_boards() -> void:
	assert_eq(RanksModel.boards_of("players"), ["power", "regions"] as Array[String])
	assert_eq(RanksModel.boards_of("alliances"), ["alliance", "territory"] as Array[String])
	assert_eq(RanksModel.tab_of("territory"), "alliances")
	assert_eq(RanksModel.tab_of("regions"), "players")

func test_the_hall_tab_waits_for_a_jump_date() -> void:
	var hidden := {"era": "liberation", "openedAt": null, "noticeAt": null, "transitionAt": null, "noticeActive": false}
	assert_eq(RanksModel.tabs_of(hidden), ["players", "alliances"] as Array[String])
	assert_eq(RanksModel.tabs_of({}), ["players", "alliances"] as Array[String])
	assert_eq(RanksModel.tabs_of({"era": "liberation", "transitionAt": 5}), RanksModel.TABS)
	assert_eq(RanksModel.TABS.size(), 3, "the constant list is untouched")

func test_the_screen_shows_no_hall_while_the_modern_era_is_hidden() -> void:
	var session := Session.new(FakeApi.new(), Clock.new())
	var screen := RanksScreen.new()
	screen.setup(session)
	add_child_autofree(screen)
	screen.show_hall()
	assert_eq(screen.current_tab(), "players")
	assert_false(screen._tab_buttons["hall"].visible)
	session.era = {"era": "modern", "transitionAt": 5}
	screen.show_hall()
	assert_eq(screen.current_tab(), "hall")
	assert_true(screen._tab_buttons["hall"].visible)

func test_rows_drop_malformed_entries() -> void:
	var good := _entry(1, "Lina", {"kind": "player", "power": 5, "regions": 1, "alliance": ""}, 1, true)
	var data := {"board": "power", "entries": [good, {"name": "x"}, "junk"], "me": {"rank": 1, "score": 99}}
	var rows := RanksModel.rows(data)
	assert_eq(rows.size(), 1)
	assert_eq(rows[0]["name"], "Lina")
	assert_true(rows[0]["mine"])
	assert_eq(rows[0]["badge"], 1)
	assert_eq(RanksModel.rows(null), [])

func test_my_place_reads_null_rank_as_unranked() -> void:
	assert_eq(RanksModel.my_place({"entries": [], "me": {"rank": null, "score": 0}}), {"rank": 0, "score": 0})
	assert_eq(RanksModel.my_place({"entries": [], "me": {"rank": 137, "score": 42}}), {"rank": 137, "score": 42})
	assert_eq(RanksModel.my_place("junk"), {"rank": 0, "score": 0})

func test_alliance_card_lines_and_hq() -> void:
	var card := {"kind": "alliance", "power": 1000, "territory": 7, "zones": 2, "buildings": 1, "members": 5, "hq": {"x": 12, "y": 30}}
	var e := _entry(1, "Wolves", card)
	assert_eq(RanksModel.hq_tile(e), Vector2i(12, 30))
	var keys := []
	for line: Array in RanksModel.card_lines(e, "en"):
		keys.append(line[0])
	assert_eq(keys, ["ranks.card.members", "ranks.card.power", "ranks.card.zones", "ranks.card.buildings", "ranks.card.territory"])
	assert_eq(RanksModel.hq_tile(_entry(1, "Wolves", {"kind": "alliance", "hq": null})), Vector2i(-1, -1))

func test_player_card_has_alliance_name_and_no_hq() -> void:
	var e := _entry(2, "Sami", {"kind": "player", "power": 10, "regions": 3, "alliance": "Wolves"})
	assert_eq(RanksModel.alliance_name(e), "Wolves")
	assert_eq(RanksModel.hq_tile(e), Vector2i(-1, -1))
	assert_eq(RanksModel.card_lines(e, "en").size(), 2)

func test_badges() -> void:
	assert_eq(RanksModel.badge_key(2), "ranks.badge.2")
	assert_eq(RanksModel.badge_key(0), "")
	assert_eq(RanksModel.badge_key(4), "")
	assert_eq(RanksModel.badge_colour(0), Color.TRANSPARENT)
	assert_ne(RanksModel.badge_colour(1), RanksModel.badge_colour(3))

func test_hall_is_closed_until_open() -> void:
	var closed := {"open": false, "boards": {}, "myBadges": [2]}
	assert_false(RanksModel.hall_open(closed))
	assert_eq(RanksModel.hall_rows(closed, "power"), [])
	assert_eq(RanksModel.my_badges(closed), [2])
	var open := {"open": true, "boards": {"power": [{"rank": 1, "name": "A", "score": 9, "mine": true}, {"name": "bad"}]}, "myBadges": [3, 1, 7]}
	assert_true(RanksModel.hall_open(open))
	assert_eq(RanksModel.hall_rows(open, "power").size(), 1)
	assert_eq(RanksModel.hall_rows(open, "regions"), [])
	assert_eq(RanksModel.my_badges(open), [3, 1], "a place outside 1 to 3 is ignored")
