class_name GuideOverlay
extends Control
## The guided opening over the base: the pictures (GuideScene) and the card on which Kaddour says what to do next, with Skip. It forwards
## taps to the Session as intents and moves on when the server confirms the step. Shown only while the opening runs and the base is the
## page on screen. The server decides every grant and every step; the card's text is the step's locale key.

## The opening is over (finished or skipped): the name prompt and the other start-up cards wait for this.
signal finished
## The server has fought the first raid: the shell plays it (BattleScene) and calls `raid_shown` when it is over.
signal raid_ready(report: Dictionary)
## The building the step is about was tapped: the shell opens its card.
signal building_pressed(id: String)

const WHO := "kaddour"
const PORTRAIT := 82.0
const MARGIN := 14.0
const ASK_AGAIN_S := 4.0

var _face: Picture
var _session: Session
var _scene := GuideScene.new()
var _card := PanelContainer.new()
var _name := UiKit.label("", UiKit.SMALL, HudTheme.RING, true)
var _title := UiKit.label("", UiKit.TITLE, HudTheme.BUTTON_TEXT, true, true)
var _reason := UiKit.label("", UiKit.BODY, HudTheme.TEXT, false, true)
var _action := UiKit.primary_button("")
var _skip := Button.new()
var _steps: Array[Panel] = []
var _page_active := true
var _busy := false
var _raiding := false
## A building's card is up on the base: this one steps aside.
var _sheet_open := false
## Back from the fight: the card says how it ended until the player goes on.
var _outro := false
var _last_card := ""
## The build step `guide_next` was last sent for on its own (see _refresh), so one step is not sent twice.
var _auto_stage := ""
var _was_active := false
## The first raid as the server answered the raid step: {held, battle} ({} until then).
var battle: Dictionary = {}

func setup(session: Session) -> void:
	_session = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The camp does not mirror, and neither do the things standing in it.
	_scene.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(_scene)
	_build_card()
	_scene.loot_pressed.connect(_on_loot)
	_scene.raid_finished.connect(raid_shown)
	_scene.target_pressed.connect(func(id: String) -> void: building_pressed.emit(id))
	_action.pressed.connect(_on_action)
	_skip.pressed.connect(_on_skip)
	session.state_changed.connect(_refresh)
	session.account_changed.connect(_put_name)
	refresh_language()

## The base view the pictures stand in (its layer pans and zooms with them).
func attach_world(view: BaseView) -> void:
	_scene.attach_world(view)

## Whose land this is comes with the first answer: the guide is then its own old guide.
func _put_name() -> void:
	_name.text = Loc.t("people.%s.name" % WHO)
	_face.texture = Picture.texture_of("people/" + WHO)
	_face.queue_redraw()

func refresh_language() -> void:
	if _session == null:
		return
	_skip.text = Loc.t("guide.skip")
	_put_name()
	_refresh()

## The base is the page on screen: the opening's pictures and card show only there.
func set_page_active(active: bool) -> void:
	_page_active = active
	_refresh()

## A building's card opened (true) or closed (false): this one hides while it is up and comes back after.
func set_sheet_open(open: bool) -> void:
	_sheet_open = open
	_scene.taps_off = open
	_refresh()

func _build_card() -> void:
	_card.add_theme_stylebox_override("panel", HudTheme.sheet(17.0, 13.0))
	add_child(_card)
	_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_card.offset_left = HudTheme.px(MARGIN)
	_card.offset_right = -HudTheme.px(MARGIN)
	_card.offset_bottom = -HudTheme.px(MARGIN)
	_card.offset_top = _card.offset_bottom
	# It grows upward from its bottom edge, so a long line never runs off the screen.
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	_card.add_child(column)
	# One bar per step: those done and the one under way are lit.
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", roundi(HudTheme.px(4)))
	column.add_child(bars)
	for i in GuideModel.total():
		var bar := Panel.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size.y = HudTheme.px(5)
		bars.add_child(bar)
		_steps.append(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(12)))
	column.add_child(row)
	_face = Picture.new("people/" + WHO)
	var face := _face
	face.custom_minimum_size = Vector2.ONE * HudTheme.px(PORTRAIT)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	face.focus = Vector2(0.5, 0.3)
	face.radius = 14.0
	face.rim = HudTheme.RING
	row.add_child(face)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", roundi(HudTheme.px(2)))
	row.add_child(words)
	var head := HBoxContainer.new()
	words.add_child(head)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_name)
	# Skip is there for whoever wants it, without calling for attention.
	_skip.flat = true
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.custom_minimum_size = Vector2(HudTheme.px(UiKit.TAP + 12), HudTheme.px(34))
	_skip.add_theme_font_size_override("font_size", HudTheme.font(UiKit.SMALL + 1.0))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_skip.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_skip.add_theme_color_override("font_color", HudTheme.TEXT_SECOND)
	_skip.add_theme_color_override("font_pressed_color", HudTheme.GOLD)
	head.add_child(_skip)
	words.add_child(_title)
	words.add_child(_reason)
	column.add_child(_action)

func _refresh() -> void:
	var guide: Dictionary = _session.guide
	var stage := GuideModel.stage(guide)
	# The fight and its outcome come after the server has already finished the step.
	var active := GuideModel.is_active(guide) or _raiding
	if _was_active and not active:
		visible = false
		_was_active = false
		_scene.show_guide(guide, _session.levels, _infantry())
		finished.emit()
		return
	_was_active = active
	visible = _page_active and active
	if not visible:
		return
	var levels: Dictionary = _session.levels
	var waiting := _builders_on(GuideModel.target(guide, levels))
	_scene.show_guide(guide, levels, _infantry(), waiting)
	_show_steps(guide)
	# While the fight plays the card is away.
	_card.visible = not _sheet_open and (not _raiding or _outro or _scene.in_live())
	_skip.visible = not _raiding
	_skip.disabled = _busy
	var action := GuideModel.action_key(guide)
	if _outro:
		_say(GuideRaidModel.outcome_key(battle), GuideRaidModel.outcome_reason_key(battle), "guide.action.next")
	elif _raiding:
		_say("guide.raid.raiding", "", "")
	else:
		_say(GuideModel.title_key(guide, levels), "guide.building" if waiting else GuideModel.reason_key(guide, levels), action)
	_action.disabled = _busy
	# A build step the base already meets is passed without a tap: the server checks the step, the client only asks once.
	if not _busy and _auto_stage != stage and GuideModel.can_advance(guide, levels, GuideModel.infantry_coming(_session.state)):
		_auto_stage = stage
		_advance(guide)

## Asks the server to pass the step. Refused (a dropped connection, or a server older than this app that wants the recruits at home), it
## asks again after a while instead of leaving the player on a finished step.
func _advance(guide: Dictionary) -> void:
	var verdict := await _send(GuideModel.next_intent(guide))
	if verdict.get("ok", false) or not is_inside_tree():
		return
	await get_tree().create_timer(ASK_AGAIN_S).timeout
	_auto_stage = ""
	_refresh()

## Puts the words on the card; a card about something new fades in, so the change reads at a glance.
func _say(title_key: String, reason_key: String, action_key: String) -> void:
	_title.text = Loc.t(title_key)
	_reason.text = Loc.t(reason_key) if reason_key != "" else ""
	_reason.visible = reason_key != ""
	_action.visible = action_key != ""
	if action_key != "":
		_action.text = Loc.t(action_key)
	if title_key == _last_card:
		return
	_last_card = title_key
	if is_inside_tree():
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, 0.3)

## The builders are at work on `id` now.
func _builders_on(id: String) -> bool:
	return id != "" and Builders.at(_session.upgrades(), id) != null

func _show_steps(guide: Dictionary) -> void:
	# During the fight and after it every step is done.
	var lit := GuideModel.total() if _raiding else GuideModel.step_number(guide)
	for i in _steps.size():
		_steps[i].add_theme_stylebox_override("panel", HudTheme.flat(HudTheme.GOLD if i < lit else Color(1, 1, 1, 0.13), 2.5))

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
	if _busy or not GuideModel.can_tap_loot(_session.guide, item):
		return
	GameSound.play("crates")
	var before: Dictionary = _session.resources.duplicate()
	var verdict := await _send(GuideModel.loot_intent(item))
	if not verdict.get("ok", false):
		return
	for id: String in _session.resources:
		var gain := roundi(float(_session.resources[id]) - float(before.get(id, 0.0)))
		if gain > 0:
			_scene.show_gain(item, id, Fmt.amount(Fmt.lang(), gain))
			return

func _on_action() -> void:
	if _outro:
		_outro = false
		_raiding = false
		# The step is done on the server: the card goes, and the opening ends with `finished`.
		_refresh()
		return
	# The server fights the raid when the step is sent; the picture then plays the battle it answers with.
	if GuideModel.stage(_session.guide) != "raid" or _raiding:
		return
	_raiding = true
	battle = {}
	# The home soldiers before the fight: the picture draws them, and the battle takes some of them down.
	var home := _infantry()
	var verdict := await _send(GuideModel.next_intent(_session.guide))
	var raid: Variant = verdict.get("raid")
	if raid is Dictionary and GuideRaidModel.raiders(raid) > 0:
		battle = raid
		if _scene.in_live():
			_scene.play_live_raid(battle, home)
		else:
			raid_ready.emit(GuideRaidModel.report(battle, home, int((_session.state.get("wounded", {}) as Dictionary).get("infantry", 0))))
	else:
		# Refused or lost on the way: the raid stays on the card, so the player can try again.
		_raiding = false
		_refresh()

## The fight has been watched: the camp, and how it ended in Kaddour's words.
func raid_shown() -> void:
	if not _raiding or _outro:
		return
	_outro = true
	_scene.play_outcome(GuideRaidModel.held(battle))
	_refresh()

func _on_skip() -> void:
	_send(GuideModel.skip_intent())
