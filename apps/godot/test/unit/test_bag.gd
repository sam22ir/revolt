extends GutTest
## The modern era's Bag page: what it lists, and the bottom bar slot it takes over from Settings.

class FakeApi:
	extends RefCounted
	var token := "t"
	func get_json(_path: String) -> Dictionary:
		await (Engine.get_main_loop() as SceneTree).process_frame
		return {"ok": false, "status": 0, "data": null}

func after_each() -> void:
	HudTheme.use_era("")
	TranslationServer.set_locale("en")

func _wallet(tokens: int) -> Dictionary:
	return {"speedupTokens": tokens, "usedTodayMs": 0, "dailyCapMs": 14_400_000, "at": 0}

func _state(shards: Array) -> Dictionary:
	var owned := {}
	for i in shards.size():
		owned["hero_%d" % i] = {"level": 1, "shards": shards[i]}
	return {"heroes": {"owned": owned, "pity": 0}}

func test_unknown_counts_are_minus_one_not_zero() -> void:
	var rows := BagModel.rows({}, {})
	assert_eq(rows[0]["count"], -1)
	assert_eq(rows[1]["count"], -1)

func test_tokens_and_the_shards_of_every_owned_hero() -> void:
	var rows := BagModel.rows(_wallet(7), _state([3, 0, 12]))
	assert_eq(rows[0]["id"], "speedup")
	assert_eq(rows[0]["count"], 7)
	assert_eq(rows[1]["id"], "shards")
	assert_eq(rows[1]["count"], 15)

func test_malformed_entries_are_skipped() -> void:
	assert_eq(BagModel.shards({"heroes": {"owned": {"a": {"level": 1, "shards": "x"}, "b": 5, "c": {"shards": 4}}}}), 4)
	assert_eq(BagModel.shards({"heroes": 3}), -1)

func test_empty_means_nothing_to_list() -> void:
	assert_true(BagModel.is_empty(BagModel.rows(_wallet(0), _state([0]))))
	assert_false(BagModel.is_empty(BagModel.rows(_wallet(1), _state([0]))))

func test_the_bag_takes_settings_slot_in_the_modern_bar_only() -> void:
	assert_eq(HudBottom.pages(), HudBottom.PAGES)
	HudTheme.use_era("modern")
	assert_eq(HudBottom.pages(), HudBottom.MODERN_PAGES)
	var bottom: HudBottom = add_child_autofree(HudBottom.new())
	assert_eq(bottom.get_child_count(), 5)
	assert_true(bottom.buttons.has("bag"))
	assert_false(bottom.buttons.has("settings"), "settings is inside the avatar now")
	assert_eq(bottom.get_child(2), bottom.switch)
	watch_signals(bottom)
	bottom.buttons["bag"].button().pressed.emit()
	assert_signal_emitted_with_parameters(bottom, "page_requested", ["bag"])

func test_the_page_draws_in_en_and_ar() -> void:
	HudTheme.use_era("modern")
	for lang in ["en", "ar"]:
		TranslationServer.set_locale(lang)
		var session := Session.new(FakeApi.new(), Clock.new())
		session.wallet = _wallet(5)
		session.state = _state([2, 3])
		var screen: BagScreen = add_child_autofree(BagScreen.new())
		screen.setup(session)
		await wait_process_frames(2)
		var count := screen.find_child("Count", true, false) as Label
		assert_not_null(count, lang)
		assert_ne(Loc.t("bag.title"), "bag.title", lang)
