class_name PaperScene
extends Control
## The newspaper comes spinning out of the dark and lands on the screen: the front page about a big win, to share or to put away. The page is drawn
## once in its own viewport, so what is shared is exactly what is seen.

signal closed

const SPIN_S := 0.85

var _dim := ColorRect.new()
var _press := SubViewport.new()
var _sheet := TextureRect.new()
var _buttons := HBoxContainer.new()
var _share := UiKit.primary_button("")
var _close := Button.new()
var _said := UiKit.label("", UiKit.BODY, HudTheme.GOLD, true, true)
var _report := {}
var _player := ""
var _tween: Tween

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_dim.color = Color(0.03, 0.02, 0.015, 0.88)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_press.size = Vector2i(FrontPage.SIZE)
	_press.transparent_bg = true
	_press.disable_3d = true
	_press.gui_disable_input = true
	_press.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_press)
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet.stretch_mode = TextureRect.STRETCH_SCALE
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_buttons.offset_left = HudTheme.px(16)
	_buttons.offset_right = -HudTheme.px(16)
	_buttons.offset_bottom = -HudTheme.px(22)
	_buttons.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	HudTheme.dress(_close, "wood")
	for b: Button in [_close, _share]:
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = HudTheme.px(UiKit.BUTTON)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 2.0))
		_buttons.add_child(b)
	_share.size_flags_stretch_ratio = 1.5
	_share.icon = HudIcon.load_texture("share")
	_share.expand_icon = true
	_share.add_theme_constant_override("icon_max_width", roundi(HudTheme.px(28)))
	_close.pressed.connect(close)
	_share.pressed.connect(share)
	add_child(_buttons)
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_said.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_said.offset_top = -HudTheme.px(104)
	_said.offset_bottom = -HudTheme.px(78)
	add_child(_said)
	resized.connect(_place)

func is_open() -> bool:
	return visible

## Prints the page about `report` (one PaperModel.worth says is worth it) and shows it.
func open(report: Dictionary, player: String) -> void:
	_report = report
	_player = player
	_print()
	visible = true
	_said.text = ""
	_place()
	GameSound.play("story")
	if _tween != null:
		_tween.kill()
	_sheet.scale = Vector2.ONE * 0.04
	_sheet.rotation = -TAU * 2.25
	_buttons.modulate.a = 0.0
	_dim.modulate.a = 0.0
	_tween = create_tween().set_parallel()
	_tween.tween_property(_dim, "modulate:a", 1.0, 0.25)
	_tween.tween_property(_sheet, "scale", Vector2.ONE, SPIN_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_sheet, "rotation", deg_to_rad(-1.6), SPIN_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(func() -> void: GameSound.play("letter"))
	_tween.tween_property(_sheet, "scale", Vector2.ONE * 1.03, 0.07).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_property(_sheet, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_buttons, "modulate:a", 1.0, 0.3)

func _print() -> void:
	for c in _press.get_children():
		_press.remove_child(c)
		c.queue_free()
	_press.add_child(FrontPage.new(PaperModel.page(_report, _player)))
	_press.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sheet.texture = _press.get_texture()
	_share.text = Loc.t("paper.share")
	_close.text = Loc.t("paper.keep")

func refresh() -> void:
	if visible:
		_print()

func close() -> void:
	if not visible:
		return
	visible = false
	_press.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for c in _press.get_children():
		c.queue_free()
	GameSound.play("close")
	closed.emit()

## As big as the screen has room for over the buttons.
func _place() -> void:
	var room := Vector2(size.x - HudTheme.px(16), size.y - HudTheme.px(122))
	var k := minf(room.x / FrontPage.SIZE.x, room.y / FrontPage.SIZE.y)
	_sheet.size = FrontPage.SIZE * k
	_sheet.position = Vector2((size.x - _sheet.size.x) * 0.5, HudTheme.px(12) + (room.y - _sheet.size.y) * 0.5)
	_sheet.pivot_offset = _sheet.size * 0.5

## The page as a picture on plain paper-brown, for apps that show no see-through.
func picture() -> Image:
	var page := _press.get_texture().get_image()
	page.convert(Image.FORMAT_RGBA8)
	var out := Image.create(page.get_width() + 40, page.get_height() + 40, false, Image.FORMAT_RGBA8)
	out.fill(Color("3a2616"))
	out.blend_rect(page, Rect2i(Vector2i.ZERO, page.get_size()), Vector2i(20, 20))
	out.convert(Image.FORMAT_RGB8)
	return out

func share() -> void:
	_share.disabled = true
	var how := SharePicture.share(picture(), Loc.t("paper.shareText"))
	_said.text = Loc.t("paper.saved") if how == "saved" else ""
	await get_tree().create_timer(0.8).timeout
	_share.disabled = false
