class_name NameDialog
extends Control
## Choosing the player's name, over the whole page: a title, what the name is for, the field, the reason for a refusal, and
## Later or Save. A tap outside the card is Later. The page only shows and forwards; main.gd sends the name (Session.rename).

signal submitted(name: String)
signal dismissed
## It closed, with a name or without one.
signal finished

var title := UiKit.label("", UiKit.TITLE, HudTheme.TEXT, true, true)
var hint := UiKit.label("", UiKit.SMALL, HudTheme.TEXT_SECOND, false, true)
var input := LineEdit.new()
var error := UiKit.label("", UiKit.SMALL, HudTheme.LACKING, false, true)
var later := Button.new()
var save := Button.new()
var _busy := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = HudTheme.px(320)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", HudTheme.sheet(18.0, 18.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	for l: Label in [title, hint, error]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(hint)
	input.custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	input.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 2.0))
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A name may be Arabic or Latin whatever the interface language: it reads in the direction of its own first letter.
	input.text_direction = Control.TEXT_DIRECTION_AUTO
	input.max_length = PlayerNameModel.max_length()
	input.text_changed.connect(func(_t: String) -> void: error.visible = false)
	input.text_submitted.connect(func(_t: String) -> void: _submit())
	box.add_child(input)
	error.visible = false
	box.add_child(error)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	for b: Button in [later, save]:
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		HudTheme.dress(b, "green" if b == save else "wood")
		answers.add_child(b)
	box.add_child(answers)
	card.add_child(box)
	centre.add_child(card)
	save.pressed.connect(_submit)
	later.pressed.connect(_dismiss)
	refresh()

## Opens with the field holding `current` (the chosen name, or empty while the player has the random handle).
func open(current: String) -> void:
	input.text = current
	error.visible = false
	set_busy(false)
	visible = true
	input.grab_focus()
	input.caret_column = input.text.length()

func close() -> void:
	visible = false
	input.release_focus()
	finished.emit()

## While the name is on its way: the buttons wait, and a second tap sends nothing.
func set_busy(busy: bool) -> void:
	_busy = busy
	save.disabled = busy
	input.editable = not busy

func show_error(text: String) -> void:
	error.text = text
	error.visible = true

func refresh() -> void:
	title.text = Loc.t("playerName.title")
	hint.text = "%s %s" % [Loc.t("playerName.hint"), Loc.t("playerName.weekly")]
	input.placeholder_text = Loc.t("playerName.placeholder")
	later.text = Loc.t("playerName.later")
	save.text = Loc.t("playerName.save")

func _submit() -> void:
	if _busy:
		return
	var reason := PlayerNameModel.quick_check(input.text)
	if reason != "":
		show_error(PlayerNameModel.error_text(reason, 0, 0))
		return
	submitted.emit(PlayerNameModel.normalise(input.text))

func _dismiss() -> void:
	if _busy:
		return
	close()
	dismissed.emit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dismiss()
