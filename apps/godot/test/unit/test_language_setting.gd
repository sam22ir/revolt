extends GutTest

const PATH := "user://test_language_setting.cfg"

func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

func test_until_one_is_chosen_the_game_speaks_the_phones_language() -> void:
	assert_eq(LanguageSetting.load_locale(PATH, "ar"), "ar")
	assert_eq(LanguageSetting.load_locale(PATH, "fr_DZ"), "fr")
	assert_eq(LanguageSetting.load_locale(PATH, "de"), "en", "a language the game does not speak")
	assert_eq(LanguageSetting.load_locale(PATH, ""), "en")
	LanguageSetting.save_locale("en", PATH)
	assert_eq(LanguageSetting.load_locale(PATH, "ar"), "en", "the player's own choice wins")

func test_a_saved_choice_is_loaded_back() -> void:
	assert_true(LanguageSetting.save_locale("ar", PATH))
	assert_eq(LanguageSetting.load_locale(PATH), "ar")
	assert_true(LanguageSetting.save_locale("fr", PATH))
	assert_eq(LanguageSetting.load_locale(PATH), "fr")

func test_an_unsupported_code_is_refused_and_leaves_the_saved_choice() -> void:
	LanguageSetting.save_locale("ar", PATH)
	assert_false(LanguageSetting.save_locale("xx", PATH))
	assert_eq(LanguageSetting.load_locale(PATH), "ar")

func test_an_invalid_value_in_the_file_falls_back_to_english() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("language", "locale", "klingon")
	cfg.save(PATH)
	assert_eq(LanguageSetting.load_locale(PATH, "en"), "en")
	cfg.set_value("language", "locale", 42)
	cfg.save(PATH)
	assert_eq(LanguageSetting.load_locale(PATH, "en"), "en", "a non-string is not a language")

func test_a_file_without_the_language_section_falls_back_to_english() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("privacy", "crash_reports", true)
	cfg.save(PATH)
	assert_eq(LanguageSetting.load_locale(PATH, "en"), "en")

func test_saving_the_language_keeps_the_privacy_choice_in_the_same_file() -> void:
	Privacy.set_crash_reports(true, PATH)
	LanguageSetting.save_locale("ar", PATH)
	assert_true(Privacy.crash_reports_on(PATH))
	assert_eq(LanguageSetting.load_locale(PATH), "ar")

func test_only_the_three_shipped_languages_are_supported() -> void:
	assert_eq(LanguageSetting.LANGS, ["en", "ar", "fr"] as Array[String])
	assert_true(LanguageSetting.is_supported("ar"))
	assert_false(LanguageSetting.is_supported(""))
	assert_false(LanguageSetting.is_supported(null))
