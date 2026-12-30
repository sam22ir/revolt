extends GutTest
## What is heard (scripts/sound): the mix follows the view, the files are there, and the switches in Settings are kept.

const PATH := "user://test_sound.cfg"

func after_each() -> void:
	DirAccess.remove_absolute(PATH)

func test_zooming_in_on_the_stream_brings_the_stream() -> void:
	var scene := {"night": 0.0, "fire": true, "people": 1.0}
	var far := SoundModel.beds({"centre": Vector2(384, 688), "zoom": 1.0}, scene)
	var by_water := SoundModel.beds({"centre": Vector2(430, 930), "zoom": 2.2}, scene)
	var by_fire := SoundModel.beds({"centre": CampPlaces.spot("fire"), "zoom": 2.2}, scene)
	assert_gt(by_water["stream"], far["stream"])
	assert_gt(by_fire["fire"], far["fire"])
	assert_gt(by_fire["fire"], by_water["fire"])
	assert_lt(by_water["wind"], far["wind"])

func test_birds_by_day_crickets_by_night() -> void:
	var view := {"centre": Vector2(384, 688), "zoom": 1.0}
	assert_eq(SoundModel.beds(view, {"night": 1.0})["birds"], 0.0)
	assert_eq(SoundModel.beds(view, {"night": 0.0})["night"], 0.0)
	assert_eq(SoundModel.track("base", 1.0, false), "camp_night")
	assert_eq(SoundModel.track("base", 0.0, false), "camp_day")
	assert_eq(SoundModel.track("base", 0.0, true), "")
	assert_eq(SoundModel.track("battle", 0.0, true), "battle")

func test_hammers_and_columns_sound_only_while_they_are_there() -> void:
	var view := {"centre": Vector2(550, 950), "zoom": 2.0}
	assert_eq(SoundModel.beds(view, {})["hammer"], 0.0)
	assert_gt(SoundModel.beds(view, {"hammer_at": Vector2(550, 950)})["hammer"], 0.8)
	for gain: float in SoundModel.beds(view, {"hammer_at": Vector2(550, 950), "column_at": Vector2(500, 680), "fire": true}).values():
		assert_between(gain, 0.0, 1.0)
	for gain: float in SoundModel.beds({}, {}).values():
		assert_eq(gain, 0.0, "no camp on screen")

func test_every_sound_the_game_asks_for_is_there() -> void:
	for id: String in SoundModel.BEDS:
		assert_true(ResourceLoader.exists(GameSound.CAMP % id), id)
	for id: String in ["camp_day", "camp_night", "battle"]:
		assert_true(ResourceLoader.exists(GameSound.MUSIC % id), id)
	for id: String in ["tap", "blast", "open", "close", "no", "coins", "build", "built", "reward", "march", "story", "victory", "defeat", "charge", "shots", "cheer", "youyou", "mule", "letter", "crates"]:
		assert_true(ResourceLoader.exists(GameSound.path_of(id)), id)

func test_the_switches_are_kept() -> void:
	assert_true(SoundSettings.is_on("music", PATH), "on until it is turned off")
	SoundSettings.save("music", false, PATH)
	SoundSettings.save("nonsense", false, PATH)
	assert_false(SoundSettings.is_on("music", PATH))
	assert_true(SoundSettings.is_on("voices", PATH))

func test_buttons_knock_and_calls_without_a_sound_box_are_harmless() -> void:
	GameSound.play("tap")
	assert_false(GameSound.say("yamina", "hello1"))
	var box := GameSound.new()
	add_child_autofree(box)
	var button := Button.new()
	add_child_autofree(button)
	button.pressed.emit()
	assert_true(box._last.has("tap"))
	assert_true(GameSound.say("yamina", "hello1"))
	GameSound.scene({"wind": 0.5}, "camp_day")
	for i in 30:
		box._process(0.1)
	assert_true(box._beds.has("wind"))
	assert_false(box._beds.has("fire"), "no player for a bed nobody hears")
	GameSound.scene({}, "")
	for i in 30:
		box._process(0.1)
	assert_false((box._beds["wind"] as AudioStreamPlayer).playing)
