class_name GuideOverlay
extends Control

## The opening is over (finished or skipped): the name prompt and the other start-up cards wait for this.
signal finished
## The guided opening over the base: the pictures (GuideScene) and the instruction card with Skip. It forwards taps to the
## Session as intents and plays a picture when the server confirms the step. Shown only while the opening runs and the base
## is the page on screen. The server decides every grant; the card's text is the step's locale key.

## The house turns into the command post in about a second before its step is sent.
const HQ_TURN_S := 1.0
## How long the "we are safe now" lines stay on the card before the raid step is sent.
const OUTRO_S := 3.0

var _session: Session
var _scene := GuideScene.new()
var _card := PanelContainer.new()
var _progress := Label.new()
var _title := Label.new()
var _reason := Label.new()
var _action := Button.new()
var _skip := Button.new()
var _page_active := true
var _busy := false
var _raiding := false
var _outro := false
var _last_stage := ""
var _was_active := false
var _dots: Array[Panel] = []

## Connects to the session and builds the card above `bottom_inset` (the bottom bar's height).
func setup(session: Session, bottom_inset: float) -> void:
	_session = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scene)
	_build_card(bottom_inset)
	_scene.loot_pressed.connect(_on_loot)
	_scene.house_pressed.connect(_on_house)
	_scene.raid_finished.connect(_on_raid_finished)
	_action.pressed.connect(_on_action)
	_skip.text = Loc.t("guide.skip")
	_skip.pressed.connect(_on_skip)
	session.state_changed.connect(_refresh)
	_refresh()

## The base view the pictures stand in (its layer pans and zooms with them).
func attach_world(view: BaseView) -> void:
	_scene.attach_world(view)

## The base is the page on screen: the opening's pictures and card show only there.
func set_page_active(active: bool) -> void:
	_page_active = active
	_refresh()

func _build_card(bottom_inset: float) -> void:
	add_child(_card)
	_card.anchor_left = 0.0
	_card.anchor_right = 1.0
	_card.anchor_top = 1.0
	_card.anchor_bottom = 1.0
	_card.offset_left = 12
	_card.offset_right = -12
	_card.offset_bottom = -bottom_inset - 8
	_card.offset_top = _card.offset_bottom
	# The card grows upward from its bottom edge, so a long reason never runs under the bottom bar.
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_card.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_progress)
	head.add_child(_skip)
	# One dot per step: the done ones and the current one are lit.
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 5)
	column.add_child(dots)
	for i in GuideModel.total():
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(14, 6)
		dots.add_child(dot)
		_dots.append(dot)
	_title.add_theme_font_size_override("font_size", HudTheme.font(UiKit.TITLE))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason.add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY))
	_progress.add_theme_font_size_override("font_size", HudTheme.font(UiKit.SMALL))
	column.add_child(_reason)
	_action.custom_minimum_size = Vector2(0, 44)
	column.add_child(_action)

func _refresh() -> void:
	var guide: Dictionary = _session.guide
	var stage := GuideModel.stage(guide)
	# A housing that was just built plays its settlers once; the step's picture is the change, not the state.
	if _last_stage == "housing" and GuideModel.passed(guide, "housing"):
		_scene.play_housing()
	_last_stage = stage
	var active := GuideModel.is_active(guide)
	if _was_active and not active:
		visible = false
		_was_active = false
		finished.emit()
		return
	_was_active = active
	visible = _page_active and active
	if not visible:
		return
	_show_dots(guide)
	# A new step fades its card in, so the change of step reads at a glance.
	if stage != _last_stage:
		_card.modulate = Color(1, 1, 1, 0)
		create_tween().tween_property(_card, "modulate", Color.WHITE, 0.3)
	_scene.show_guide(guide)
	_progress.text = Loc.t("guide.progress", GuideModel.progress_vars(guide))
	_skip.disabled = _busy
	if _outro:
		_title.text = Loc.t("guide.raid.won")
		_reason.text = Loc.t("guide.raid.settler")
		_action.visible = false
		return
	_title.text = Loc.t(GuideModel.title_key(guide))
	_reason.text = Loc.t(GuideModel.reason_key(guide))
	var action := GuideModel.action_key(guide)
	_action.visible = action != ""
	if action != "":
		_action.text = Loc.t(action)
		_action.disabled = _busy or _raiding or (stage == "raid" and not GuideRaidModel.victory(_infantry()))

func _show_dots(guide: Dictionary) -> void:
	var lit := GuideModel.step_number(guide) - 1
	for i in _dots.size():
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.85, 0.62, 0.28) if i <= lit else Color(0.35, 0.27, 0.2)
		box.set_corner_radius_all(3)
		_dots[i].add_theme_stylebox_override("panel", box)

func _infantry() -> int:
	var troops: Variant = _session.state.get("troops")
	return int(troops.get("infantry", 0)) if troops is Dictionary else 0

## Sends an intent (after a wait for the house), then shows the answer. One request at a time.
func _send(intent: Dictionary, wait_s := 0.0) -> void:
	if _busy:
		return
	_busy = true
	_refresh()
	if wait_s > 0.0:
		await get_tree().create_timer(wait_s).timeout
	await _session.send_intent(intent)
	_busy = false
	_refresh()

func _on_loot(item: String) -> void:
	if GuideModel.can_tap_loot(_session.guide, item):
		_send(GuideModel.loot_intent(item))
	# The pile's name shows in the card for a moment, so the ground stays clean.
	var reason := _reason.text
	_reason.text = _scene.loot_name(item)
	await get_tree().create_timer(1.6).timeout
	if _reason.text == _scene.loot_name(item):
		_reason.text = reason

func _on_house() -> void:
	if GuideModel.can_tap_house(_session.guide):
		_scene.turn_house(HQ_TURN_S)
		_send(GuideModel.next_intent(_session.guide), HQ_TURN_S)

func _on_action() -> void:
	var guide: Dictionary = _session.guide
	if GuideModel.stage(guide) == "raid":
		# The raid plays its beats; the step is sent when the wall has held.
		_raiding = true
		_scene.play_raid()
		_refresh()
		return
	if GuideModel.action_key(guide) != "":
		_send(GuideModel.next_intent(guide))

func _on_raid_finished() -> void:
	_outro = true
	_scene.play_victory()
	_refresh()
	await get_tree().create_timer(OUTRO_S).timeout
	_raiding = false
	_outro = false
	_send(GuideModel.next_intent(_session.guide))

func _on_skip() -> void:
	_send(GuideModel.skip_intent())
