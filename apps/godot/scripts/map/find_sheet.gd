class_name FindSheet
extends PanelContainer
## The Find sheet over the map, opened from the coordinates plate: the nearest target of a level (Next walks outward), a tile by its
## coordinates, and camps by tag. It sends nothing to the server; it asks the screen to look at a tile.

signal closed
## Look at this tile (and select it).
signal go(tile: Vector2i)

## Levels in a row of the grid.
const COLUMNS := 5

var _snapshot: Dictionary = {}
var _from := Vector2i.ZERO
var _level := 1
var _next := 0
var _x := LineEdit.new()
var _y := LineEdit.new()
var _tag := LineEdit.new()
var _coords_note: Label
var _target_note: Label
var _camps := VBoxContainer.new()
## The player's base state, for how far they have climbed (LadderModel).
var _state: Dictionary = {}
var _body := VBoxContainer.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	add_theme_stylebox_override("panel", HudTheme.sheet(21.0, 19.0))
	_body.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	add_child(_body)
	_build()

## Opens on the current map, searching outward from `from` (the camera's tile), with the levels marked as the player's `state` says.
func open(snapshot: Dictionary, from: Vector2i, state: Dictionary = {}) -> void:
	if LadderModel.beaten(state) != LadderModel.beaten(_state):
		_state = state
		refresh()
	_snapshot = snapshot
	_from = from
	_next = 0
	_say(_coords_note, "")
	_say(_target_note, "")
	visible = true
	_show_camps()

## The map changed while the sheet is open (targets move and respawn).
func set_snapshot(snapshot: Dictionary) -> void:
	_snapshot = snapshot

func close() -> void:
	visible = false
	for f: LineEdit in [_x, _y, _tag]:
		f.release_focus()

## Rebuilds the texts in the current language.
func refresh() -> void:
	for c in _body.get_children():
		c.queue_free()
	_x = LineEdit.new()
	_y = LineEdit.new()
	_tag = LineEdit.new()
	_camps = VBoxContainer.new()
	_build()
	if visible:
		_show_camps()

func _build() -> void:
	var head := HBoxContainer.new()
	var title := UiKit.label(Loc.t("map.findTitle"), UiKit.TITLE, HudTheme.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiKit.close_button(func() -> void: closed.emit()))
	_body.add_child(head)

	# The nearest target of a level.
	var climb := HBoxContainer.new()
	climb.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(UiKit.label(Loc.t("search.title"), UiKit.SMALL + 1.0, HudTheme.RING, true))
	words.add_child(UiKit.label(LadderModel.progress_line(_state), UiKit.SMALL, HudTheme.TEXT_SECOND, false, true))
	climb.add_child(words)
	var fort := _button(Loc.t("search.fort"), "wood")
	fort.size_flags_horizontal = Control.SIZE_SHRINK_END
	fort.pressed.connect(func() -> void: _find_target(LadderModel.fort_level()))
	climb.add_child(fort)
	_body.add_child(climb)
	var levels := GridContainer.new()
	levels.columns = COLUMNS
	levels.add_theme_constant_override("h_separation", roundi(HudTheme.px(6)))
	levels.add_theme_constant_override("v_separation", roundi(HudTheme.px(6)))
	for level in range(1, LadderModel.top_level() + 1):
		levels.add_child(_level_button(level))
	_body.add_child(levels)
	_target_note = UiKit.label("", UiKit.SMALL, HudTheme.LACKING, false, true)
	_target_note.visible = false
	_body.add_child(_target_note)

	# A tile by its coordinates.
	_body.add_child(UiKit.label(Loc.t("map.coordsTitle"), UiKit.SMALL + 1.0, HudTheme.RING, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(6)))
	for pair: Array in [[Loc.t("map.x"), _x], [Loc.t("map.y"), _y]]:
		row.add_child(UiKit.label(String(pair[0]), UiKit.BODY, HudTheme.TEXT, true))
		var f: LineEdit = pair[1]
		_field(f, 3)
		f.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		f.text_submitted.connect(func(_t: String) -> void: _go_coords())
		row.add_child(f)
	var go_button := _button(Loc.t("map.goTo"), "green")
	go_button.pressed.connect(_go_coords)
	row.add_child(go_button)
	_body.add_child(row)
	_coords_note = UiKit.label("", UiKit.SMALL, HudTheme.LACKING, false, true)
	_coords_note.visible = false
	_body.add_child(_coords_note)

	# Camps by tag.
	_body.add_child(UiKit.label(Loc.t("map.campTitle"), UiKit.SMALL + 1.0, HudTheme.RING, true))
	_field(_tag, 12)
	_tag.placeholder_text = Loc.t("map.campHint")
	# Direction from the text itself: the Arabic hint reads right to left, a typed tag (Latin letters and digits) left to right.
	_tag.text_direction = Control.TEXT_DIRECTION_AUTO
	_tag.text_changed.connect(func(_t: String) -> void: _show_camps())
	_body.add_child(_tag)
	_camps.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	_body.add_child(_camps)

## One level: green for the one to try next, amber for those beaten, plain wood for what is still ahead; a garrison shows its fort.
func _level_button(level: int) -> Button:
	var kind := "green" if level == LadderModel.next(_state) else ("amber" if LadderModel.beaten(_state).has(level) else "wood")
	var b := _button(Fmt.amount(Fmt.lang(), level), kind)
	b.tooltip_text = Loc.t("search.level", {"level": Fmt.amount(Fmt.lang(), level)})
	b.pressed.connect(func() -> void: _find_target(level))
	if LadderModel.is_garrison(level):
		b.icon = HudIcon.load_texture("npc_garrison")
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", roundi(HudTheme.px(24)))
		b.add_theme_constant_override("h_separation", roundi(HudTheme.px(2)))
	return b

## A note takes room only while it says something.
static func _say(note: Label, text: String) -> void:
	note.text = text
	note.visible = text != ""

func _field(f: LineEdit, max_length: int) -> void:
	f.max_length = max_length
	f.alignment = HORIZONTAL_ALIGNMENT_CENTER
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	f.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 2.0))
	f.add_theme_stylebox_override("normal", HudTheme.inset())
	var focus := HudTheme.inset()
	focus.frame_tint = Color(1.35, 1.25, 1.0)
	f.add_theme_stylebox_override("focus", focus)

func _button(text: String, kind: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	HudTheme.dress(b, kind, "", true)
	return b

func _size() -> int:
	return int(_snapshot.get("size", 0))

func _go_coords() -> void:
	var x := FindModel.parse_coord(_x.text, _size())
	var y := FindModel.parse_coord(_y.text, _size())
	if x < 0 or y < 0:
		_say(_coords_note, Loc.t("map.badCoords", {"max": Fmt.amount(Fmt.lang(), maxi(_size() - 1, 0))}))
		return
	_say(_coords_note, "")
	go.emit(Vector2i(x, y))

func _find_target(level: int) -> void:
	if level != _level:
		_level = level
		_next = 0
	var found := FindModel.targets_of_level(_snapshot.get("npcs", []), level, _from)
	if found.is_empty():
		_say(_target_note, Loc.t("search.none", {"level": Fmt.amount(Fmt.lang(), level)}) if not LadderModel.is_fort(level) else Loc.t("search.noFort"))
		return
	_say(_target_note, "")
	var n: Dictionary = found[_next % found.size()]
	_next += 1
	go.emit(Vector2i(int(n["x"]), int(n["y"])))

func _show_camps() -> void:
	for c in _camps.get_children():
		c.queue_free()
	var q := _tag.text.strip_edges()
	if q == "":
		return
	var hits := FindModel.match_camps(_snapshot.get("bases", []), q)
	if hits.is_empty():
		_camps.add_child(UiKit.label(Loc.t("map.campNone"), UiKit.SMALL, HudTheme.LACKING))
		return
	for b: Dictionary in hits:
		var text := "%s · %s" % [String(b["tag"]), Loc.t("map.coords", {"x": int(b["x"]), "y": int(b["y"])})]
		var button := _button(text, "wood")
		var tile := Vector2i(int(b["x"]), int(b["y"]))
		button.pressed.connect(func() -> void: go.emit(tile))
		_camps.add_child(button)
