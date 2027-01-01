class_name StepStrip
extends HBoxContainer
## The four steps of a building the alliance raises together, in a row: its place, its supplies, its soldiers, and standing. What is behind is
## green with a tick, what it waits for now is gold, and what comes later is grey, so a newcomer sees at a glance where it is.

const STEPS: Array[String] = ["place", "supplies", "soldiers", "done"]
const ICONS := {"place": "map", "supplies": "crate", "soldiers": "troop_infantry", "done": "victory"}
const BEHIND := Color("5f7a2c")
const NOW := Color("c98a2b")
const LATER := Color("453629")
const DISC := 36.0

## Which step is on now, from what the building wants (AllianceBuildingsModel.step_of; "" for an empty place). 4 when it stands.
static func at(step: String) -> int:
	return {"": 0, "supplies": 1, "soldiers": 2, "coming": 2, "building": 2, "done": 4}.get(step, 0)

func _init(step: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	var now := at(step)
	for i in STEPS.size():
		if i > 0:
			add_child(_line(i <= now))
		add_child(_step(i, now))

func _line(behind: bool) -> Control:
	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = BEHIND if behind else LATER
	line.custom_minimum_size = Vector2(HudTheme.px(8), HudTheme.px(3))
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# At the middle of the discs, over their words.
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var over := Control.new()
	over.custom_minimum_size.y = HudTheme.px(DISC * 0.5 - 1.5)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	box.add_child(over)
	box.add_child(line)
	return box

func _step(i: int, now: int) -> Control:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", roundi(HudTheme.px(2)))
	box.custom_minimum_size.x = HudTheme.px(58)
	var disc := PanelContainer.new()
	disc.name = STEPS[i]
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	disc.custom_minimum_size = Vector2.ONE * HudTheme.px(DISC)
	disc.add_theme_stylebox_override("panel", HudTheme.flat(BEHIND if i < now else (NOW if i == now else LATER), DISC * 0.5, HudTheme.RING if i == now else HudTheme.BUTTON_INK, 2.0))
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if i < now:
		middle.add_child(UiKit.label("✓", UiKit.BODY + 3.0, Color.WHITE, true))
	else:
		var icon := HudIcon.new(ICONS[STEPS[i]], 23.0)
		icon.modulate.a = 1.0 if i == now else 0.55
		middle.add_child(icon)
	disc.add_child(middle)
	box.add_child(disc)
	var word := UiKit.label(Loc.t("raising.steps." + STEPS[i]), UiKit.SMALL, HudTheme.RING if i == now else (HudTheme.TEXT if i < now else HudTheme.TEXT_SECOND), i == now)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(word)
	return box
