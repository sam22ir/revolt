class_name BaseScreen
extends Node
## The base screen as the shell sees it: the picture (BaseView in its own CanvasLayer), the round action buttons over a tapped
## building (ActionRing) and the building card they open (BuildingPanel on a dimmed backdrop, `card_layer`), both put in the HUD
## by the shell, and the upgrade request. It reads the Session and never decides anything: the button sends the
## intent, the server's answer replaces the state, and a refusal's reason is shown under the button.

## The hero hall sheet asked for the Heroes screen.
## The player wants what is missing: the map, with its search open.
signal map_requested
## "Go to the command post" under something it holds back, and "Show me a village" on an academy with nothing to teach.
signal goto_requested(building: String)
signal village_requested
signal heroes_requested
## Kaddour was tapped while he had news of the story.
signal story_requested
## Someone who waits with a camp story was tapped.
signal tale_requested
## "Speed up" under a job that runs (ItemModel.FIELDS): the shell opens its sheet.
signal speed_requested(job: String)
## The building card (sheet) opened or closed: the guide's card steps aside while a sheet is up.
signal sheet_changed(open: bool)

## Space kept between the building sheet and the top box or nav bar, in viewport px.
const SHEET_GAP := 16.0

var view := BaseView.new()
var panel := BuildingPanel.new()
## The board of the tapped building, over the tab bar.
var dock := BuildingDock.new()
## The building card's layer: a dim backdrop that closes the card on a tap and keeps taps off the camp, with the card centred on it.
var card_layer := Control.new()
var _backdrop := ColorRect.new()
## Where the free part of the screen starts, in viewport px (from `refit`).
var _band_top := 0.0
var layer := CanvasLayer.new()
## The live 3D camp (docs/camp-3d-plan.md, phase 2b), when the setting is on and the liberation camp is shown; null is the 2D camp.
var live: CampLiveView

var _session: Session
var _built := false
## What the story has for the player now ("", "news" or "ready", set by the shell) and since when, on the server's clock.
var story := ""
var _story_since := 0
## Who waits with today's camp story ("" for nobody), set by the shell.
var tale := ""
## What waits in the camp (CampMarks), set by the shell: reports not read, fighters just trained, news on the radio.
var letters := 0
var recruits := 0
var news := 0
## Set by the shell while the guided opening runs: the camp keeps its painted day and nobody speaks up.
var opening := false
## The building the opening points at now ("" for none), and how its card opens. A tap on it goes straight to the card; the others wait.
var opening_target := ""
var opening_mode := "upgrade"
## Which team works on the building whose card is open ("upgrade" or "upgrade2"), for its speed-up.
var _job_kind := "upgrade"

func setup(session: Session) -> void:
	_session = session

func _ready() -> void:
	# Below the HUD layer (1), above the map's default canvas, which is hidden while this screen shows.
	layer.layer = 0
	add_child(layer)
	view.layer = layer
	layer.add_child(view)
	view.building_tapped.connect(select)
	view.ground_tapped.connect(deselect)
	view.story_tapped.connect(func() -> void: story_requested.emit())
	view.tale_tapped.connect(func() -> void: tale_requested.emit())
	panel.upgrade_pressed.connect(_on_upgrade_pressed)
	panel.train_pressed.connect(_on_train_pressed)
	panel.training.help_pressed.connect(_on_training_help_pressed)
	panel.healing.heal_pressed.connect(_on_heal_pressed)
	panel.studies.study_pressed.connect(_on_study_pressed)
	panel.speed_requested.connect(func(job: String) -> void: speed_requested.emit(_job_kind if job == "upgrade" else job))
	panel.map_requested.connect(func() -> void:
		deselect()
		map_requested.emit())
	panel.closed.connect(deselect)
	panel.goto_requested.connect(func(building: String) -> void: goto_requested.emit(building))
	panel.village_requested.connect(func() -> void: village_requested.emit())
	dock.action.connect(_on_dock_action)
	dock.faster.connect(func(job: String) -> void: speed_requested.emit(job))
	dock.closed.connect(deselect)
	_backdrop.color = Color(0, 0, 0, 0.45)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			deselect())
	card_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layer.visible = false
	card_layer.add_child(_backdrop)

## Loads the art. Called once, when the first state is in.
func build() -> void:
	if _built:
		return
	if CampLiveView.enabled() and not CampArt.modern:
		live = CampLiveView.new()
		live.name = "CampLive"
		add_child(live)
		live.build()
		view.attach_live(live)
	view.build()
	_built = true

func is_built() -> bool:
	return _built

## Shows or hides the screen. A hidden base takes no input and closes its sheet.
func set_active(active: bool) -> void:
	layer.visible = active
	if live != null:
		live.show_camp(active)
	view.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if not active:
		deselect()

## A tapped building: the camp goes dark round it and its board comes up. The card opens from a button.
func select(id: String) -> void:
	if opening:
		if id == opening_target:
			open_card(id, opening_mode)
		return
	view.set_selected(id)
	panel.close()
	_set_card_open(false)
	if not dock.visible:
		GameSound.play("tap")
	dock.show_for(id)
	_bring_into_view.call_deferred(id)

## The board's height is known a moment after it is filled.
func _bring_into_view(id: String) -> void:
	for i in 2:
		if is_inside_tree():
			await get_tree().process_frame
	if is_inside_tree() and dock.shown_id == id and dock.is_inside_tree():
		view.glide_to(id, _band_top + HudTheme.px(64.0), view.get_viewport_rect().size.y - dock.get_global_rect().position.y)


## Opens building `id`'s card on `mode` ("upgrade", "info" or "train"); the board makes way for it.
func open_card(id: String, mode := "upgrade") -> void:
	view.set_selected(id)
	dock.hide_dock()
	panel.open_for(id, mode)
	_set_card_open(true)

## Closing the card, a tap on empty ground or leaving the screen: nothing selected, no board, no card.
func deselect() -> void:
	view.set_selected("")
	dock.hide_dock()
	view.settle()
	panel.close()
	_set_card_open(false)

## Shows or hides the card layer, and tells listeners when it changes.
func _set_card_open(open: bool) -> void:
	if card_layer.visible == open:
		return
	card_layer.visible = open
	GameSound.play("open" if open else "close")
	sheet_changed.emit(open)

func _on_dock_action(kind: String) -> void:
	var id := dock.shown_id
	if kind == "heroes":
		deselect()
		heroes_requested.emit()
	elif kind == "upgrade_now":
		_upgrade_at_once(id)
	else:
		open_card(id, kind)

## Fits the picture between the HUD above (`top` px) and the nav bar below (`nav` px) of a `viewport` px screen.
func refit(viewport: Vector2, top: float, nav: float) -> void:
	view.apply_fit(viewport, top, nav)
	_band_top = top
	# The sheet keeps a gap to the top box and the nav bar; a sheet taller than that scrolls.
	panel.set_max_height(viewport.y - top - nav - SHEET_GAP * 2.0)

## Call every frame while the screen shows. `resources` are the amounts accrued to `now_ms`, as the counters show them.
func update(now_ms: int, resources: Dictionary) -> void:
	if not _built or _session.levels.is_empty():
		return
	var queue := _session.upgrades()
	view.background = _session.background
	view.quiet = opening
	view.set_state(_session.levels, queue, now_ms, _summary(queue, now_ms, resources))
	if dock.visible:
		dock.update_model(BuildingPanelModel.build(dock.shown_id, _session.levels, resources, queue, now_ms, HudModel.rates(_session.levels, _session.liberations, now_ms)), CampJobs.list(_session.state, now_ms), _session.background)
	if panel.is_open():
		panel.update_model(BuildingPanelModel.build(panel.shown_id(), _session.levels, resources, queue, now_ms, HudModel.rates(_session.levels, _session.liberations, now_ms)), _session.background)
		panel.update_training({
			"barracks": int(_session.levels["barracks"]),
			"troops": _session.state.get("troops", {}),
			"wounded": _session.state.get("wounded", {}),
			"training": _session.state.get("training"),
			"amounts": resources,
			"now_ms": now_ms,
			"lang": Fmt.lang(),
			"can_help": HelpModel.can_ask(_session.alliance, _session.help, "training", now_ms),
		})
		panel.update_healing({
			"infirmary": int(_session.levels.get("infirmary", 1)),
			"wounded": _session.state.get("wounded", {}),
			"healing": _session.state.get("healing"),
			"amounts": resources,
			"now_ms": now_ms,
			"lang": Fmt.lang(),
		})
		panel.update_study({
			"academy": int(_session.levels.get("academy", 1)),
			"taught": _session.state.get("lessonsTaught", []),
			"studied": _session.state.get("lessons", []),
			"study": _session.state.get("study"),
			"amounts": resources,
			"now_ms": now_ms,
			"lang": Fmt.lang(),
		})
		var here: Variant = Builders.at(queue, panel.shown_id())
		_job_kind = String(here.get("kind", "upgrade")) if here is Dictionary else "upgrade"

## Upgrade on the board, with everything there: sent at once. If the server says no, the card opens and says why.
func _upgrade_at_once(id: String) -> void:
	if panel.is_pending():
		return
	dock.set_pending(true)
	panel.set_pending(true)
	var verdict := await _session.send_intent({"type": "upgrade", "building": id})
	panel.set_pending(false)
	dock.set_pending(false)
	if not verdict["ok"] and dock.shown_id == id:
		open_card(id, "upgrade")
		panel.set_notice(String(verdict["reason"]))

func _on_upgrade_pressed(id: String) -> void:
	# A second press before the sheet is rebuilt (one frame) must not send a second intent.
	if panel.is_pending():
		return
	panel.set_pending(true)
	var verdict := await _session.send_intent({"type": "upgrade", "building": id})
	panel.set_pending(false)
	if not verdict["ok"]:
		panel.set_notice(String(verdict["reason"]))
	elif opening:
		deselect() # the camp is the thing to watch now

## The training intent: the same flow as an upgrade (one request at a time; a refusal's reason is shown under the button).
func _on_train_pressed(troop: String, count: int) -> void:
	if panel.is_pending():
		return
	panel.set_pending(true)
	panel.training.set_pending(true)
	var verdict := await _session.send_intent({"type": "train", "troop": troop, "count": count})
	panel.set_pending(false)
	panel.training.set_pending(false)
	panel.training.set_notice("" if verdict["ok"] else String(verdict["reason"]))
	if verdict["ok"] and opening:
		deselect()

## The heal intent: one request at a time; a refusal's reason is shown under the button.
func _on_heal_pressed() -> void:
	if panel.is_pending():
		return
	panel.set_pending(true)
	panel.healing.set_pending(true)
	var verdict := await _session.send_intent({"type": "heal"})
	panel.set_pending(false)
	panel.healing.set_pending(false)
	panel.healing.set_notice("" if verdict["ok"] else String(verdict["reason"]))

## The study intent: one request at a time; a refusal's reason is shown under that lesson.
func _on_study_pressed(lesson: String) -> void:
	if panel.is_pending():
		return
	panel.set_pending(true)
	panel.studies.set_pending(true)
	var verdict := await _session.send_intent({"type": "study", "lesson": lesson})
	panel.set_pending(false)
	panel.studies.set_pending(false)
	panel.studies.set_notice(lesson, "" if verdict["ok"] else String(verdict["reason"]))

## Asks the alliance for help with the running batch; a refusal's reason shows under the batch for a moment.
func _on_training_help_pressed() -> void:
	var verdict := await _session.request_help("training")
	if not verdict["ok"] and verdict["reason"] != "":
		panel.training.show_help_note(String(verdict["reason"]))

## The camp's summary, with what only this screen knows: whether the camp's own people live here (the first country's camp of the first era) and what
## the story has for the player.
func _summary(queue: Variant, now_ms: int, resources: Dictionary) -> Dictionary:
	var summary := CampSummary.build(_session.levels, queue, _session.state, resources)
	summary["jobs"] = CampJobs.list(_session.state, now_ms)
	if CampArt.modern or live != null or not (_session.background in ["", "algeria"]) or opening:
		return summary
	summary["people"] = true
	if story == "":
		_story_since = now_ms
	else:
		summary["story"] = story
		summary["story_since"] = _story_since
	summary["tale"] = tale
	summary["letters"] = letters
	summary["recruits"] = recruits
	summary["news"] = news
	summary["care"] = int(summary["wounded"]) > 0 and _session.state.get("healing") == null
	return summary

## What the camp sounds like now (SoundModel.beds' `scene`).
func sound_scene(now_ms: int) -> Dictionary:
	var out := {"night": 0.0, "people": 1.0, "fire": CampLayout.built(_session.levels, "farm") and not CampArt.modern}
	if not CampArt.modern and not opening:
		out["night"] = CampDay.light(now_ms)["night"]
	var sites := Builders.sites(_session.upgrades())
	if not sites.is_empty():
		out["hammer_at"] = CampLayout.plot_centre(sites[0])
	for f: Dictionary in view.column_figures():
		out["column_at"] = f["at"]
	return out
