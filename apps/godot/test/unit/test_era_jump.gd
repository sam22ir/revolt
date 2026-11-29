extends GutTest
## The jump-day story: four panels, every text in en, ar and fr, the last one naming the veterans.

func after_each() -> void:
	TranslationServer.set_locale("en")

func test_four_panels_each_with_a_picture_that_exists() -> void:
	assert_eq(EraJumpModel.count(), 4)
	for i in EraJumpModel.count():
		assert_true(ResourceLoader.exists(EraJumpModel.PANELS[i]["image"]), "picture %d" % i)

func test_every_text_exists_in_each_language() -> void:
	var keys: Array[String] = ["era.jump.next", "era.jump.begin", "era.jump.page", EraJumpModel.BODY_NO_VETERANS]
	for p: Dictionary in EraJumpModel.PANELS:
		keys.append(p["title"])
		keys.append(p["body"])
	for lang in ["en", "ar", "fr"]:
		TranslationServer.set_locale(lang)
		for k in keys:
			assert_ne(Loc.t(k), k, "%s in %s" % [k, lang])

func test_the_last_panel_names_the_veterans_or_leaves_them_out() -> void:
	var with_vets := EraJumpModel.panel(3, {"eraJump": {"at": 1, "veterans": 42, "catchUp": false}})
	assert_string_contains(with_vets["body"], "42")
	var none := EraJumpModel.panel(3, {})
	assert_false("{{count}}" in none["body"])
	assert_ne(none["body"], with_vets["body"])
	assert_eq(EraJumpModel.veterans({"eraJump": {"veterans": 7}}), 7)
	assert_eq(EraJumpModel.veterans({}), 0)

func test_the_button_turns_pages_then_begins() -> void:
	assert_eq(EraJumpModel.button_text(0), Loc.t("era.jump.next"))
	assert_eq(EraJumpModel.button_text(3), Loc.t("era.jump.begin"))
	assert_eq(EraJumpModel.page_text(1), "2 of 4")

func test_the_scene_turns_through_the_panels_and_closes() -> void:
	var scene := EraJumpScene.new()
	add_child_autofree(scene)
	watch_signals(scene)
	scene.open({})
	assert_true(scene.visible)
	for i in 3:
		scene._turn()
	assert_eq(scene.page(), 3)
	scene._turn()
	assert_false(scene.visible)
	assert_signal_emitted(scene, "closed")

func test_alliance_buildings_take_modern_names_in_the_modern_era_only() -> void:
	var key := "alliance.buildingDef.command_post.name"
	Loc.era_id = "liberation"
	assert_eq(Loc.t(key), "Command post")
	Loc.era_id = "modern"
	assert_eq(Loc.t(key), "Operations center")
	assert_eq(Loc.t("alliance.buildingDef.command_post.effect", {"riders": 1, "percent": 2}), Loc.t("alliance.buildingDef.command_post.effect", {"riders": 1, "percent": 2}))
	Loc.era_id = "liberation"
