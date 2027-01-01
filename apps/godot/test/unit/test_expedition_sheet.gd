extends GutTest
## The expedition's sheet: any number of fighters may be chosen, by typing, stepping or a quick choice, and the sheet stays as it is meanwhile.

func _sheet(troops := {"infantry": 180, "scout": 20}) -> MoveSheet:
	var sheet: MoveSheet = add_child_autofree(MoveSheet.new())
	sheet.theme = HudTheme.build()
	sheet.open("tents", {"tile": Vector2i(20, 20), "land": "vietnam"}, {"state": {"troops": troops, "levels": {"hq": 5}, "marches": []}, "resources": {"food": 9e5, "materiel": 9e5, "funds": 9e5}, "hq": 5, "home": "algeria", "at": Vector2i(10, 10)})
	return sheet

func _button(sheet: MoveSheet, text: String) -> Button:
	return sheet.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text)[0]

func test_a_quick_choice_changes_the_number_in_place() -> void:
	var sheet := _sheet()
	watch_signals(sheet)
	var most := mini(ExpeditionModel.room(5), 200)
	assert_eq(sheet.count_field.value, ceili(most * 0.5))
	var all := _button(sheet, Fmt.amount("en", most))
	var field := sheet.count_field
	all.pressed.emit()
	assert_same(sheet.count_field, field, "nothing was made anew under the finger")
	assert_true(all.is_inside_tree())
	assert_true(sheet.visible)
	assert_signal_not_emitted(sheet, "closed")
	assert_eq(field.value, most)

func test_any_number_can_be_typed_or_stepped_and_is_sent() -> void:
	var sheet := _sheet()
	watch_signals(sheet)
	sheet.count_field._input.text = "47"
	sheet.count_field._input.text_changed.emit("47")
	assert_eq(sheet.count_field.value, 47)
	sheet.count_field._plus.pressed.emit()
	_button(sheet, Loc.t("world.expeditionSend")).pressed.emit()
	var sent: Dictionary = get_signal_parameters(sheet, "tents_requested")[1]
	assert_eq(KindModel.count(sent), 48)
	sheet.show_refusal("no_ground")
	assert_eq(sheet.count_field.value, 48, "a refusal keeps the number")
	sheet.count_field._input.text_changed.emit("99999")
	assert_eq(sheet.count_field.value, mini(ExpeditionModel.room(5), 200), "never more than may go")
