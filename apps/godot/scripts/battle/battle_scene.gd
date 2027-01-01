class_name BattleScene
extends Control
## The fight behind a battle report, played over the whole screen in about a quarter of a minute: a firefight from cover to cover, a
## charge, and who holds the ground (BattleModel says what happens, BattleStage draws it, BattleHud names and counts the two sides). Then
## what it cost, in words, and the way back to the camp, to the full report or to see it again. It can run twice as fast or be skipped.
## Rifles are drawn since 1 January 2027; never a wound or a face (GDD sections 6 and 7).

signal closed
signal report_requested(id: String)

## Longest wait for the pictures before it starts anyway, in seconds.
const WAIT_S := 2.5
const FAST := 2.0
## What is heard for each thing that happens, and how loud.
const RIFLES: Array[String] = ["rifle1", "rifle2", "rifle3"]
const FAR_RIFLES: Array[String] = ["far1", "far2"]

## Held from one fight to the next: who likes it fast, likes it fast.
static var _fast := false

var _plan: Dictionary = {}
var _id := ""
var _seconds := 0.0
var _waiting: Array[String] = []
var _waited := 0.0
var _said := 0
var _over := false
var _stage := BattleStage.new()
var _hud := BattleHud.new()
var _curtain := ColorRect.new()
var _card := PanelContainer.new()
var _title := UiKit.label("", UiKit.BIG + 6.0, HudTheme.BUTTON_TEXT, true)
var _words := UiKit.label("", UiKit.BODY + 1.0, HudTheme.TEXT, false, true)
var _loot := VBoxContainer.new()
var _home := UiKit.primary_button("")
var _more := Button.new()
var _again := Button.new()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(_stage)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color("1c120b")
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)
	add_child(_hud)
	_hud.skipped.connect(skip)
	_hud.sped.connect(func() -> void:
		_fast = not _fast
		_hud.set_fast(_fast))
	_card.add_theme_stylebox_override("panel", HudTheme.sheet())
	_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = 20.0
	_card.offset_right = -20.0
	_card.offset_bottom = -28.0
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
	_card.add_child(column)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	column.add_child(_words)
	column.add_child(_loot)
	_home.focus_mode = Control.FOCUS_NONE
	_home.pressed.connect(func() -> void:
		close()
		closed.emit())
	column.add_child(_home)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	for b: Button in [_again, _more]:
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		HudTheme.dress(b, "wood")
		row.add_child(b)
	_again.pressed.connect(_start)
	_more.pressed.connect(func() -> void:
		var id := _id
		close()
		report_requested.emit(id))
	column.add_child(row)

## Plays a report's fight on the land it was fought on (BattlePlaces.of's `land`). Returns false when it has none to show.
func open(report: Dictionary, land: Dictionary = {}) -> bool:
	var plan := BattleModel.plan(report, land)
	if plan.is_empty():
		return false
	_plan = plan
	_id = String(report["id"])
	_waiting = []
	_waited = 0.0
	for path in BattleStage.pictures(plan):
		if not ResourceLoader.has_cached(path) and ResourceLoader.load_threaded_request(path) == OK:
			_waiting.append(path)
	visible = true
	_start()
	return true

func _start() -> void:
	_seconds = 0.0
	_said = 0
	_over = false
	_card.visible = false
	_hud.open(_plan)
	_hud.set_fast(_fast)
	_hud.set_numbers(_plan, 0.0, 0.0)
	_curtain.color.a = 1.0
	_curtain.visible = true
	if _waiting.is_empty():
		_raise()

## Everything is there: the curtain goes up.
func _raise() -> void:
	_stage.show_plan(_plan)
	_stage.redraw()
	create_tween().tween_property(_curtain, "color:a", 0.0, 0.3)
	GameSound.play("march")

## Waits for the pictures (they load beside the game, so the screen never freezes). Returns whether they are all there.
func _loaded(delta: float) -> bool:
	if _waiting.is_empty():
		return true
	_waited += delta
	_waiting = _waiting.filter(func(path: String) -> bool:
		if _waited < WAIT_S and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return true
		ResourceLoader.load_threaded_get(path)
		return false)
	if _waiting.is_empty():
		_raise()
	return _waiting.is_empty()

## The phone's back button: to the end of the fight, then home.
func step_back() -> void:
	if _over:
		_home.pressed.emit()
	else:
		skip()

## Straight to who held the ground.
func skip() -> void:
	if not _over and not _plan.is_empty():
		_seconds = maxf(_seconds, float(_plan["end_at"]) + BattleModel.CARD_S - 0.5)
		_said = (_plan["shouts"] as Array).size()

func is_open() -> bool:
	return visible

func is_over() -> bool:
	return _over

func close() -> void:
	visible = false
	if not _plan.is_empty():
		for kind: String in BattleStage.kinds(_plan):
			FigureLibrary.release(kind)
	_plan = {}
	_stage.clear()

## The words under the result: what it cost, plainly.
static func words(plan: Dictionary) -> String:
	var lang := Fmt.lang()
	var out := PackedStringArray([Loc.t("battle.won" if plan["win"] else "battle.lost")])
	if int(plan["lost"]) > 0:
		out.append(Loc.t("battle.fallen", {"count": Fmt.amount(lang, plan["lost"])}))
	if int(plan["wounded"]) > 0:
		out.append(Loc.t("battle.wounded", {"count": Fmt.amount(lang, plan["wounded"])}))
	if int(plan["lost"]) == 0 and int(plan["wounded"]) == 0:
		out.append(Loc.t("battle.unhurt"))
	return "\n".join(out)

func _finish() -> void:
	_over = true
	_hud.end()
	_title.text = ReportsScreen.result_word("victory" if _plan["win"] else "defeat", String(_plan["sweep"]))
	_title.add_theme_color_override("font_color", HudTheme.GOLD if _plan["win"] else HudTheme.LACKING)
	_words.text = words(_plan)
	for old in _loot.get_children():
		old.queue_free()
	var got := []
	for id: String in _plan["loot"]:
		if int(_plan["loot"][id]) > 0:
			got.append([id, Fmt.amount(Fmt.lang(), int(_plan["loot"][id]))])
	_loot.visible = not got.is_empty()
	if _loot.visible:
		var line := UiKit.amounts(got)
		line.alignment = FlowContainer.ALIGNMENT_CENTER
		_loot.add_child(line)
	_home.text = Loc.t("battle.home")
	_more.text = Loc.t("battle.report")
	_again.text = Loc.t("battle.again")
	# The first fight has no report to open.
	_more.visible = _id != ""
	_card.visible = true
	_card.modulate.a = 0.0
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.35)
	GameSound.play("victory" if _plan["win"] else "defeat")
	Haptics.buzz(60, 0.4)

func _process(delta: float) -> void:
	if not visible or _plan.is_empty() or not _loaded(delta):
		return
	var before := _seconds
	_seconds += delta * BattleCamera.pace(_plan, _seconds) * (FAST if _fast and not _over else 1.0)
	_stage.seconds = _seconds
	if _seconds - before < 1.0:
		_hear(before, _seconds)
	while _said < (_plan["shouts"] as Array).size() and _seconds >= float(_plan["shouts"][_said][0]):
		var word := String(_plan["shouts"][_said][1])
		_said += 1
		_hud.shout(Loc.t("fight." + word))
		match word:
			"charge":
				GameSound.play("charge")
			"spotted", "ambush", "cover", "hold":
				GameSound.play("alert", -3.0)
	if not _over and _seconds >= float(_plan["end_at"]) + BattleModel.CARD_S:
		_finish()
	_hud.set_numbers(_plan, _seconds, delta)
	_stage.redraw()

## The sounds of what happened between two moments.
func _hear(from: float, to: float) -> void:
	for s: Dictionary in BattleModel.between(_plan["shots"], from, to):
		var n := int(float(s["at"]) * 613.0)
		if s["side"] == "ours":
			GameSound.play(RIFLES[n % RIFLES.size()], -7.0, 0.93 + 0.14 * GroundMath.hash01(n, 1, 7))
		else:
			GameSound.play(FAR_RIFLES[n % FAR_RIFLES.size()], -10.0, 0.9 + 0.2 * GroundMath.hash01(n, 2, 7))
		if s["what"] == "hit":
			GameSound.play("thud", -6.0, 0.9 + 0.2 * GroundMath.hash01(n, 3, 7))
		elif s["what"] == "chip" and n % 3 == 0:
			GameSound.play("ricochet", -14.0, 0.85 + 0.35 * GroundMath.hash01(n, 4, 7))
	for b: Dictionary in BattleModel.between(_plan["blows"], from, to):
		GameSound.play("blow", -5.0, 0.9 + 0.2 * GroundMath.hash01(int(float(b["at"]) * 613.0), 5, 7))
	for s: Dictionary in BattleModel.between(_plan["throws"], from, to):
		GameSound.play("whoosh", -8.0)
	for b: Dictionary in BattleModel.between(_plan["blasts"], from, to):
		var great: bool = b["gate"] or b.get("big", false)
		GameSound.play("blast", 0.0 if great else -8.0, 1.0 if great else 1.2)
		Haptics.buzz(110 if great else 35, 0.8 if great else 0.35)
	var end := float(_plan["end_at"]) + 0.7
	if from < end and to >= end and _plan["win"]:
		GameSound.play("cheer", -4.0)
