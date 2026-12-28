class_name AlbumView
extends VBoxContainer
## The album under the story: the camp's numbers, then a painting per chapter, two to a row. A lived page opens its chapter again; the others wait
## in the dark. The last page plays the last day.

signal page_opened(index: int)
signal finale_requested

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", roundi(HudTheme.px(8)))

func render(state: Dictionary, background: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var pages := AlbumModel.pages(state, background)
	visible = not pages.is_empty()
	if not visible:
		return
	var card := UiKit.section("trophy", Loc.t("album.title"))
	var v := UiKit.card_body(card)
	v.add_child(UiKit.label(Loc.t("album.intro"), UiKit.BODY, HudTheme.TEXT_SECOND, false, true))
	v.add_child(_numbers(state))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", roundi(HudTheme.px(7)))
	grid.add_theme_constant_override("v_separation", roundi(HudTheme.px(7)))
	for p: Dictionary in pages:
		grid.add_child(_page(p, background))
	v.add_child(grid)
	if AlbumModel.finished(state, background):
		var last := UiKit.primary_button(Loc.t("finale.date"))
		last.focus_mode = Control.FOCUS_NONE
		last.mouse_filter = Control.MOUSE_FILTER_PASS
		last.pressed.connect(func() -> void: finale_requested.emit())
		v.add_child(last)
	add_child(card)

func _numbers(state: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	for n: Dictionary in AlbumModel.numbers(state):
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", -roundi(HudTheme.px(2)))
		var icon := HudIcon.new(String(n["icon"]), 34.0)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(icon)
		var count := UiKit.label(Fmt.amount(Fmt.lang(), n["count"]), UiKit.TITLE, HudTheme.GOLD, true)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(count)
		var word := UiKit.label(Loc.t(String(n["key"])), UiKit.SMALL - 1.0, HudTheme.TEXT_SECOND, false, true)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(word)
		row.add_child(cell)
	return row

func _page(p: Dictionary, background: String) -> Control:
	var lived: bool = p["lived"]
	var tap := Button.new()
	tap.focus_mode = Control.FOCUS_NONE
	tap.mouse_filter = Control.MOUSE_FILTER_PASS
	tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tap.custom_minimum_size.y = HudTheme.px(112)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.disabled = not lived
	var picture := Picture.new(String(p["picture"]) if lived else "")
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.shade = 0.8 if lived else 0.0
	tap.add_child(picture)
	var number := Fmt.amount(Fmt.lang(), int(p["index"]) + 1)
	if lived:
		var title := Picture.outlined(Loc.t(StoryModel.title_key(background, p["chapter"])), UiKit.SMALL + 1.0, true)
		title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(HudTheme.px(9)))
		tap.add_child(title)
		tap.pressed.connect(func() -> void: page_opened.emit(int(p["index"])))
	else:
		var wait := VBoxContainer.new()
		wait.set_anchors_preset(Control.PRESET_FULL_RECT)
		wait.alignment = BoxContainer.ALIGNMENT_CENTER
		wait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lock := HudIcon.new("lock", 30.0)
		lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		wait.add_child(lock)
		var word := UiKit.label("%s · %s" % [number, Loc.t("album.locked")], UiKit.SMALL, HudTheme.TEXT_SECOND)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wait.add_child(word)
		tap.add_child(wait)
	return tap
