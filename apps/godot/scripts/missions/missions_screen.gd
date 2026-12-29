class_name MissionsScreen
extends PageFrame
## The Missions page: the current beginner quest (its step in the chain, goal, progress and reward) above today's daily missions, each
## with its progress, its reward and a Claim button once it is done, and when the daily missions reset. It draws MissionsModel from the Session's view.
## Claim announces `claim_requested` with what the reward is: the reward popup shows it and sends the claim through the Session on Collect
## (the server decides). Fetches the missions each time it opens. Back announces `closed`.

signal closed
## "Go" on a goal that is not done yet (GoalModel).
signal go_requested(where: Dictionary)
## A done row's Claim was pressed: `kind` "daily" or "quest", its id, the popup's title and subtitle (the goal), and the reward's items
## (MissionsModel.reward_items).
signal claim_requested(kind: String, id: String, title: String, subtitle: String, items: Array)

var _session: Session
var _key := ""
var _now := 0

func _init() -> void:
	super("goals", "board")
	body.add_theme_constant_override("separation", roundi(HudTheme.px(14)))

func _ready() -> void:
	back_pressed.connect(func() -> void: closed.emit())
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			_key = ""
			if _session != null:
				_session.load_missions()
			_render())
	_render()

## Connects the screen to the session it shows.
func setup(session: Session) -> void:
	_session = session
	session.missions_changed.connect(_render)
	_render()

## Call every frame while the screen shows, with the server time: the reset countdown follows it (redrawn once a minute).
func tick(now: int) -> void:
	_now = now
	_render()

## Draws the texts again (the language changed).
func refresh() -> void:
	_key = ""
	_render()

func _signature(view: Dictionary) -> String:
	var minutes := MissionsModel.reset_in(view, _now) / 60000
	return "|".join([TranslationServer.get_locale(), Loc.background_id, JSON.stringify(view.get("daily", [])), JSON.stringify(view.get("quest")), JSON.stringify(view.get("weekly")), str(minutes)])

func _render() -> void:
	if _session == null or not is_visible_in_tree():
		return
	set_title(Loc.t("missions.title"), Loc.t("settings.back"))
	var view := _session.missions
	var key := _signature(view) if MissionsModel.is_view(view) else "empty:%s:%s" % [TranslationServer.get_locale(), _session.online]
	if key == _key:
		return
	_key = key
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	if not MissionsModel.is_view(view):
		body.add_child(EmptyState.new("victory", Loc.t("missions.loading" if _session.online else "missions.offline")))
		return
	var quest := MissionsModel.quest_row(view)
	# The first steps, once done, make room.
	if not quest.is_empty():
		body.add_child(_quest_card(quest, view))
	body.add_child(_goals_card("clock", Loc.t("missions.daily"), "missions.resets", MissionsModel.reset_in(view, _now), view["daily"], MissionsModel.daily_rows(view)))
	var weekly := MissionsModel.weekly_rows(view)
	if not weekly.is_empty():
		body.add_child(_goals_card("hourglass", Loc.t("missions.weekly"), "missions.weekResets", MissionsModel.week_reset_in(view, _now), view["weekly"], weekly))
	# Each list is a paper pinned to the board.
	var tints := [Color(1.03, 1.02, 0.94), Color.WHITE, Color(0.97, 0.99, 1.0)]
	for i in body.get_child_count():
		Paper.dress(body.get_child(i), true, tints[i % tints.size()])
	var room := Control.new()
	room.custom_minimum_size.y = HudTheme.px(2)
	body.add_child(room)
	body.move_child(room, 0)

func _line(text: String, size: float, colour: Color) -> Label:
	var label := UiKit.label(text, size, colour, false, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

## A row's goal text, with the building's name (per background) for a building goal and the numbers in the player's language.
static func goal_text(r: Dictionary) -> String:
	var lang := Fmt.lang()
	var vars := {"count": Fmt.amount(lang, r["vars"]["count"])}
	if r["vars"].has("building"):
		vars["building"] = Loc.t("building.%s.name" % r["vars"]["building"])
	return Loc.t(r["key"], vars)

func _quest_card(r: Dictionary, view: Dictionary) -> Control:
	var lang := Fmt.lang()
	var card := UiKit.section("upgrade", Loc.t("missions.quests"))
	UiKit.section_value(card, Loc.t("missions.step", {"step": Fmt.amount(lang, r["step"]), "steps": Fmt.amount(lang, r["steps"])}))
	var v := UiKit.card_body(card)
	v.add_child(_line(goal_text(r), UiKit.BODY + 1.0, HudTheme.TEXT))
	_add_progress(v, r)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pays := _rewards(view["quest"].get("reward"), 0)
	pays.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pays.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(pays)
	if r["state"] == "progress" and view["quest"].get("goal") is Dictionary:
		_add_go(line, GoalModel.of_objective(view["quest"]["goal"]))
	v.add_child(line)
	_add_claim(v, r, "quest", MissionsModel.reward_items(view["quest"].get("reward"), 0))
	return card

## What each kind of goal is about, by the word in its id.
const ICONS := {"build": "hammer", "train": "train", "fight": "victory", "help": "hourglass", "tactic": "search", "harvest": "food", "village": "support", "hero": "heroes"}

static func icon_of(id: String) -> String:
	for word: String in ICONS:
		if id.ends_with(word):
			return ICONS[word]
	return "victory"

func _goals_card(icon_name: String, title: String, reset_key: String, left_ms: int, missions: Array, rows: Array) -> Control:
	var card := UiKit.section(icon_name, title)
	UiKit.section_end(card, UiKit.time_chip(Fmt.duration(left_ms)))
	UiKit.section_head(card).tooltip_text = Loc.t(reset_key, {"time": Fmt.duration(left_ms)})
	var v := UiKit.card_body(card)
	for i in rows.size():
		if i > 0:
			v.add_child(UiKit.divider())
		var r: Dictionary = rows[i]
		var colour := HudTheme.TEXT_SECOND if r["state"] == "claimed" else HudTheme.TEXT
		var m: Dictionary = missions[i]
		var goal := HBoxContainer.new()
		goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		goal.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
		var icon := HudIcon.new(icon_of(String(r["id"])), 42.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.set_dimmed(r["state"] == "claimed")
		goal.add_child(icon)
		var words := VBoxContainer.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", roundi(HudTheme.px(3)))
		words.add_child(_line(goal_text(r), UiKit.BODY, colour))
		# A collected goal is one short line: what is left to do stands out.
		if r["state"] != "claimed":
			_add_progress(words, r)
			words.add_child(_rewards(m.get("reward"), int(m.get("passXp", 0))))
		goal.add_child(words)
		v.add_child(goal)
		if r["state"] == "claimed":
			var done := UiKit.badge(Loc.t("missions.claimed"), Color("305561"))
			goal.add_child(done)
		elif r["state"] == "progress":
			_add_go(goal, GoalModel.of_mission(String(r["id"])))
		else:
			_add_claim(v, r, "daily", MissionsModel.reward_items(m.get("reward"), int(m.get("passXp", 0))))
	return card

func _add_go(row: HBoxContainer, where: Dictionary) -> void:
	if where.is_empty():
		return
	var go := UiKit.go_button(Loc.t("goto.go"))
	go.pressed.connect(func() -> void: go_requested.emit(where))
	row.add_child(go)

func _add_progress(v: VBoxContainer, r: Dictionary) -> void:
	var lang := Fmt.lang()
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	var bar := UiKit.progress_bar()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = float(r["fraction"])
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.label(Loc.t("missions.progress", {"have": Fmt.amount(lang, r["progress"]), "need": Fmt.amount(lang, r["target"])}), UiKit.SMALL, HudTheme.TEXT_SECOND))
	v.add_child(row)

## The reward on a quiet line: resources with their icons, then shards, tokens and pass XP.
func _rewards(reward: Variant, pass_xp: int) -> Control:
	var lang := Fmt.lang()
	var parts: Array = []
	for item: Dictionary in MissionsModel.reward_items(reward, pass_xp):
		match item["kind"]:
			"resource":
				parts.append([String(item["id"]), Fmt.amount(lang, item["amount"])])
			"shards":
				parts.append(["shards", Fmt.amount(lang, item["amount"])])
			"tokens":
				parts.append(["hourglass", Fmt.amount(lang, item["amount"])])
			"item":
				parts.append([ItemModel.icon(String(item["id"])), "%s ×%s" % [ItemModel.time_text(String(item["id"])), Fmt.amount(lang, item["amount"])]])
			"pass_xp":
				parts.append(["xp", Loc.t("missions.xpShort", {"count": Fmt.amount(lang, item["amount"])})])
	return UiKit.amounts(parts)

func _add_claim(v: VBoxContainer, r: Dictionary, kind: String, items: Array) -> void:
	if r["state"] == "claimed":
		v.add_child(UiKit.chips([UiKit.badge(Loc.t("missions.claimed"), Color("305561"))]))
		return
	# Unfinished rows show their bar only: a column of grey buttons would fill a phone screen with nothing to press.
	if r["state"] == "claim":
		var button := UiKit.primary_button(Loc.t("missions.claim"))
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		var title := Loc.t("reward.questDone" if kind == "quest" else "reward.missionDone")
		button.pressed.connect(func() -> void: claim_requested.emit(kind, String(r["id"]), title, goal_text(r), items))
		v.add_child(button)
