extends GutTest
## The enemy ladder in the client: how far the player has climbed, the search's levels, the prize on a target's card, and strongholds, which
## have a name and no number.

func after_each() -> void:
	TranslationServer.set_locale("en")

func _snap() -> Dictionary:
	return {"size": 64, "terrainSeed": 5, "liberations": [], "bases": [], "hqs": [], "sites": [], "npcs": [
		{"id": "a", "kind": "garrison", "level": 5, "x": 5, "y": 5, "region": null}, {"id": "b", "kind": "fortified_line", "level": LadderModel.fort_level(), "x": 9, "y": 9, "region": 1}]}

func _texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)

func test_the_climb() -> void:
	assert_eq(LadderModel.next({}), 1)
	assert_eq(LadderModel.next({"beaten": [1.0, 2.0, 4.0]}), 5)
	assert_eq(LadderModel.next({"beaten": [LadderModel.top_level()]}), 0)
	assert_eq(LadderModel.progress_line({}), Loc.t("search.progressNone"))
	assert_eq(LadderModel.progress_line({"beaten": [LadderModel.top_level()]}), Loc.t("search.progressAll"))
	assert_eq(LadderModel.top_level(), 15)
	for level in [5, 10, 15]:
		assert_true(LadderModel.is_garrison(level), str(level))
	assert_false(LadderModel.is_garrison(4))

func test_the_first_win_of_every_level_and_none_for_a_stronghold() -> void:
	for level in range(1, LadderModel.top_level() + 1):
		assert_gt(LadderModel.first_win(level).size(), 2, str(level))
	assert_eq(LadderModel.first_win(LadderModel.fort_level()), [])
	assert_eq(LadderModel.first_win(99), [])

func test_the_search_has_every_level_marks_the_next_and_goes_to_a_fort() -> void:
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var sheet: FindSheet = add_child_autofree(FindSheet.new())
		var asked: Array = []
		sheet.go.connect(func(t: Vector2i) -> void: asked.append(t))
		sheet.open(_snap(), Vector2i(1, 1), {"beaten": [1, 2, 3, 4]})
		await wait_process_frames(2)
		var named := {}
		for b: Button in sheet.find_children("*", "Button", true, false):
			named[b.text] = b
		for level in range(1, 16):
			assert_true(named.has(Fmt.amount(lang, level)), "%s %d" % [lang, level])
		assert_has(_texts(sheet), Loc.t("search.progress", {"level": Fmt.amount(lang, 4), "max": Fmt.amount(lang, 15)}))
		(named[Fmt.amount(lang, 5)] as Button).pressed.emit()
		(named[Loc.t("search.fort")] as Button).pressed.emit()
		assert_eq(asked, [Vector2i(5, 5), Vector2i(9, 9)])
		sheet.size.x = 1048.0
		await wait_process_frames(2)
		assert_lte(sheet.get_combined_minimum_size().x, 1048.0, lang)

func _panel(tile: Vector2i, state: Dictionary) -> TilePanel:
	var panel: TilePanel = add_child_autofree(TilePanel.new())
	panel.show_tile(tile)
	panel.update_view(_snap(), "plain", "", "", 0.0, [], state)
	return panel

func test_a_target_shows_its_prize_until_it_is_beaten() -> void:
	assert_has(_texts(_panel(Vector2i(5, 5), {})), Loc.t("search.firstWin"))
	assert_does_not_have(_texts(_panel(Vector2i(5, 5), {"beaten": [5]})), Loc.t("search.firstWin"))

func test_a_stronghold_has_no_number() -> void:
	var words := _texts(_panel(Vector2i(9, 9), {}))
	assert_does_not_have(words, Loc.t("panel.level", {"level": Fmt.amount("en", LadderModel.fort_level())}))
	assert_does_not_have(words, Loc.t("search.firstWin"))
	assert_eq(LadderModel.titled("Fort", "fortified_line", 4), "Fort", "one from the days it was level 4")
	assert_eq(LadderModel.titled("Patrol", "patrol", 4), Loc.t("march.entry", {"name": "Patrol", "level": "4"}))
