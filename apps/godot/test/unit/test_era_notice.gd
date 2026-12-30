extends GutTest
## The liberation countdown (day 11 to 14) and its story card: when they show, what they say in en and ar, and that the card
## opens by itself once per jump.

const DAY := 86_400_000
const HOUR := 3_600_000
const OPEN := 1_000_000
const JUMP := OPEN + 14 * DAY

func _timeline(notice: bool, era := "liberation") -> Dictionary:
	return {"era": era, "openedAt": OPEN, "noticeAt": OPEN + 11 * DAY, "transitionAt": JUMP, "noticeActive": notice}

func after_each() -> void:
	TranslationServer.set_locale("en")
	Loc.era_id = ""

func test_it_shows_only_while_the_notice_is_on_and_before_the_jump() -> void:
	assert_false(EraNoticeModel.showing({}, OPEN))
	assert_false(EraNoticeModel.showing(_timeline(false), OPEN + DAY))
	assert_true(EraNoticeModel.showing(_timeline(true), JUMP - 1))
	assert_false(EraNoticeModel.showing(_timeline(true), JUMP), "the jump has been reached on this clock")
	assert_eq(EraNoticeModel.banner_text(_timeline(false), OPEN), "")

func test_the_countdown_reads_days_and_hours_then_the_usual_countdown() -> void:
	TranslationServer.set_locale("en")
	assert_eq(EraNoticeModel.countdown(2 * DAY + 5 * HOUR + 59_000), "2 d 5 h")
	assert_eq(EraNoticeModel.countdown(3 * DAY), "3 d")
	assert_eq(EraNoticeModel.countdown(5 * HOUR + 60_000), Fmt.duration(5 * HOUR + 60_000))
	assert_eq(EraNoticeModel.banner_text(_timeline(true), JUMP - 2 * DAY - 5 * HOUR), "Liberation in 2 d 5 h")

func test_arabic_text() -> void:
	TranslationServer.set_locale("ar")
	assert_eq(EraNoticeModel.banner_text(_timeline(true), JUMP - 3 * DAY), "التحرير بعد 3 أيام")
	assert_string_contains(EraNoticeModel.body_text(_timeline(true), JUMP - 3 * DAY), "بشائر الفجر")
	assert_string_contains(EraNoticeModel.body_text(_timeline(true), JUMP - DAY / 2), "يوم الحسم")

func test_the_card_opens_by_itself_once_per_jump() -> void:
	var t := _timeline(true)
	var now := JUMP - DAY
	assert_true(EraNoticeModel.should_auto_open(t, now, ""))
	assert_false(EraNoticeModel.should_auto_open(t, now, EraNoticeModel.seen_key(t)))
	assert_true(EraNoticeModel.should_auto_open(t, now, "12345"), "another server's jump does not count")
	assert_false(EraNoticeModel.should_auto_open(_timeline(false), now, ""))
	assert_eq(EraNoticeModel.seen_key({}), "")

func test_the_banner_and_card_show_the_text() -> void:
	var banner := EraBanner.new()
	add_child_autofree(banner)
	banner.show_for(_timeline(true), JUMP - 3 * DAY)
	assert_true(banner.visible)
	assert_eq(banner.text_shown(), "Liberation in 3 d")
	banner.show_for(_timeline(true, "liberation"), JUMP)
	assert_false(banner.visible)
	var card := EraNotice.new()
	add_child_autofree(card)
	watch_signals(card)
	card.open(_timeline(true), JUMP - 3 * DAY)
	assert_true(card.visible)
	assert_eq(card.title.text, "Liberation is near")
	assert_string_contains(card.body.text, "dawn is breaking")
	card.ok.pressed.emit()
	assert_false(card.visible)
	assert_signal_emitted(card, "closed")

func test_the_welcome_opens_once_after_the_jump() -> void:
	var modern := _timeline(false, "modern")
	assert_true(EraNoticeModel.should_welcome(modern, ""))
	assert_false(EraNoticeModel.should_welcome(modern, EraNoticeModel.seen_key(modern)))
	assert_false(EraNoticeModel.should_welcome(_timeline(true), ""), "not before the jump")
	assert_false(EraNoticeModel.should_welcome({}, ""))

func test_the_welcome_card_in_en_and_ar() -> void:
	var card := EraNotice.new()
	add_child_autofree(card)
	card.open_welcome()
	assert_eq(card.title.text, "Welcome to your new base")
	TranslationServer.set_locale("ar")
	card.open_welcome()
	assert_eq(card.title.text, "أهلًا بك في قاعدتك الجديدة")
	assert_eq(card.ok.text, "هيا بنا")

func test_modern_names_override_after_the_jump_only() -> void:
	var before := Loc.era_id
	TranslationServer.set_locale("en")
	Loc.era_id = "liberation"
	assert_eq(Loc.t("building.hq.name"), "Command post")
	assert_eq(Loc.t("resource.food"), "Provisions")
	Loc.era_id = "modern"
	assert_eq(Loc.t("building.hq.name"), "Main building")
	assert_eq(Loc.t("resource.food"), "Wheat")
	assert_eq(Loc.t("building.hq.desc"), Loc.t("building.hq.desc"), "keys with no modern text keep the shared one")
	assert_false(Loc.t("building.hq.desc").begins_with("modern."))
	TranslationServer.set_locale("ar")
	assert_eq(Loc.t("building.infirmary.name"), "المستشفى")
	Loc.era_id = before

func test_the_card_text_changes_with_the_day() -> void:
	assert_eq(EraNoticeModel.notice_day(3 * DAY), 11)
	assert_eq(EraNoticeModel.notice_day(2 * DAY + 1), 11)
	assert_eq(EraNoticeModel.notice_day(2 * DAY), 12)
	assert_eq(EraNoticeModel.notice_day(DAY), 13)
	assert_string_contains(EraNoticeModel.body_text(_timeline(true), JUMP - 2 * DAY), "ground trembles")
	assert_string_contains(EraNoticeModel.body_text(_timeline(true), JUMP - 5 * HOUR), "Tomorrow")
