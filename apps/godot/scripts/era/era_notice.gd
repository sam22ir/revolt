class_name EraNotice
extends Control
## The era cards (era plan): the story of the last days before the jump (`open`, a placeholder until the scenario is written)
## and "Welcome to your new base" after it (`open_welcome`). A title, the text and one button; it dims what is behind, and a
## tap outside closes it too.

signal closed

var title := UiKit.label("", UiKit.TITLE, HudTheme.TEXT, true, true)
var body := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var ok := Button.new()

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
	box.add_theme_constant_override("separation", roundi(HudTheme.px(14)))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(body)
	ok.focus_mode = Control.FOCUS_NONE
	HudTheme.dress(ok, "red")
	ok.pressed.connect(close)
	box.add_child(ok)
	card.add_child(box)
	centre.add_child(card)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()

func open(timeline: Dictionary, now_ms: int) -> void:
	title.text = Loc.t("era.noticeTitle")
	body.text = EraNoticeModel.body_text(timeline, now_ms)
	ok.text = Loc.t("era.noticeOk")
	visible = true

func open_welcome() -> void:
	title.text = Loc.t("era.welcomeTitle")
	body.text = Loc.t("era.welcomeBody")
	ok.text = Loc.t("era.welcomeOk")
	visible = true

## The first-launch card: what the camp is for and where the next goal lives (shown once per device, see EraSeen "intro").
func open_intro() -> void:
	title.text = Loc.t("intro.title")
	body.text = Loc.t("intro.body")
	ok.text = Loc.t("intro.ok")
	visible = true

func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
