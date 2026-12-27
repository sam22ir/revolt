class_name GuideOverlay
extends Control

## The opening is over (finished or skipped): the name prompt and the other start-up cards wait for this.
signal finished
## The guided opening over the base: the pictures (GuideScene) and the instruction card with Skip. It forwards taps to the
## Session as intents and plays a picture when the server confirms the step. Shown only while the opening runs and the base
## is the page on screen. The server decides every grant and every step; the card's text is the step's locale key.

## How long the outcome lines stay on the card after the picture of the fight, before the card goes (long enough to read).
const OUTRO_S := 6.0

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
## A building sheet is up on the base: the card steps aside (its buttons are the sheet's).
var _sheet_open := false
var _outro := false
var _last_stage := ""
## The build step `guide_next` was last sent for on its own (see _refresh), so one step is not sent twice.
var _auto_stage := ""
var _was_active := false
var _dots: Array[Panel] = []
## The first raid as the server answered the raid step: {held, battle} ({} until then). The picture plays it, the card says it.
var battle: Dictionary = {}

## Connects to the session and builds the card above `bottom_inset` (the bottom bar's height).
func setup(session: Session, bottom_inset: float) -> void:
	_session = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scene)
	_build_card(bottom_inset)
	_scene.loot_pressed.connect(_on_loot)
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
## The card re-reads its texts when the language changes (the Skip label is set here, the rest in _refresh).
func refresh_language() -> void:
	if _session == null:
		return
	_skip.text = Loc.t("guide.skip")
	_refresh()

func set_page_active(active: bool) -> void:
	_page_active = active
	_refresh()

## A building sheet opened (true) or closed (false): the card hides while it is up and comes back after.
func set_sheet_open(open: bool) -> void:
	_sheet_open = open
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
	var changed := stage != _last_stage
	_last_stage = stage
	# The fight stays on the card until its outcome has shown, even though the server has finished the step.
	var active := GuideModel.is_active(guide) or _raiding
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
	_card.visible = not _sheet_open
	# A new step fades its card in, so the change of step reads at a glance.
	if changed:
		_card.modulate = Color(1, 1, 1, 0)
		create_tween().tween_property(_card, "modulate", Color.WHITE, 0.3)
	var levels: Dictionary = _session.levels
	_scene.show_guide(guide, levels, _infantry())
	_progress.text = Loc.t("guide.progress", GuideModel.progress_vars(guide) if not _raiding else {"step": GuideModel.total(), "total": GuideModel.total()})
	_skip.disabled = _busy or _raiding
	if _outro:
		_title.text = Loc.t(GuideRaidModel.outcome_key(battle))
		_reason.text = Loc.t(GuideRaidModel.outcome_reason_key(battle))
		_action.visible = false
		return
	if _raiding:
		_title.text = Loc.t("guide.raid.raiding")
		_reason.text = ""
		_action.visible = false
		return
	_title.text = Loc.t(GuideModel.title_key(guide))
	_reason.text = Loc.t(GuideModel.reason_key(guide))
	var action := GuideModel.action_key(guide)
	_action.visible = action != ""
	if action != "":
		_action.text = Loc.t(action)
		_action.disabled = _busy or _raiding
	# A build step the base already meets is passed without a tap: the server checks the step, the client only asks once.
	if not _busy and _auto_stage != stage and GuideModel.can_advance(guide, levels, _infantry()):
		_auto_stage = stage
		_send(GuideModel.next_intent(guide))

func _show_dots(guide: Dictionary) -> void:
	# During the fight every step is done; the opening's last dot is the raid's.
	var lit := GuideModel.total() - 1 if _raiding else GuideModel.step_number(guide) - 1
	for i in _dots.size():
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.85, 0.62, 0.28) if i <= lit else Color(0.35, 0.27, 0.2)
		box.set_corner_radius_all(3)
		_dots[i].add_theme_stylebox_override("panel", box)

func _infantry() -> int:
	var troops: Variant = _session.state.get("troops")
	return int(troops.get("infantry", 0)) if troops is Dictionary else 0

## Sends an intent and shows the answer. One request at a time: {} when one is already out. Returns the server's verdict.
func _send(intent: Dictionary) -> Dictionary:
	if _busy:
		return {}
	_busy = true
	_refresh()
	var verdict: Dictionary = await _session.send_intent(intent)
	_busy = false
	_refresh()
	return verdict

func _on_loot(item: String) -> void:
	GameSound.play("crates")
	if GuideModel.can_tap_loot(_session.guide, item):
		_send(GuideModel.loot_intent(item))
	# The pile's name shows in the card for a moment, so the ground stays clean.
	var reason := _reason.text
	_reason.text = _scene.loot_name(item)
	await get_tree().create_timer(1.6).timeout
	if _reason.text == _scene.loot_name(item):
		_reason.text = reason

func _on_action() -> void:
	# The server fights the raid when the step is sent; the picture then plays the battle it answers with.
	if GuideModel.stage(_session.guide) != "raid" or _raiding:
		return
	_raiding = true
	battle = {}
	# The home soldiers before the fight: the picture draws them, and the battle takes some of them down.
	var home := _infantry()
	_refresh()
	var verdict := await _send(GuideModel.next_intent(_session.guide))
	var raid: Variant = verdict.get("raid")
	if raid is Dictionary and GuideRaidModel.raiders(raid) > 0:
		battle = raid
		_scene.play_raid(battle, home)
	else:
		# Refused or lost on the way: the raid stays on the card, so the player can try again.
		_raiding = false
		_refresh()

func _on_raid_finished() -> void:
	_outro = true
	_scene.play_outcome(GuideRaidModel.held(battle))
	_refresh()
	await get_tree().create_timer(OUTRO_S).timeout
	_outro = false
	_raiding = false
	# The step is done on the server: the card goes, and the opening ends with `finished`.
	_refresh()

func _on_skip() -> void:
	_send(GuideModel.skip_intent())
