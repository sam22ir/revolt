class_name VillageGuide
extends PanelContainer
## How an alliance builds, in four lines, for whoever opens the village for the first time. "Got it" puts it away for good on this phone; the
## round "?" of the village's card brings it back.

signal closed

const SEEN := "village_guide"
const LINES: Array[String] = ["place", "supplies", "soldiers", "sooner"]
const ICONS := {"place": "map", "supplies": "crate", "soldiers": "troop_infantry", "sooner": "hourglass"}

static func was_read() -> bool:
	return EraSeen.load_seen(SEEN) != ""

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override("panel", HudTheme.sheet(14.0, 12.0))
	draw_words()

func draw_words() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation", roundi(HudTheme.px(8)))
	box.add_child(UiKit.label(Loc.t("raising.title"), UiKit.TITLE, HudTheme.RING, true, true))
	for i in LINES.size():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", roundi(HudTheme.px(10)))
		var icon := HudIcon.new(ICONS[LINES[i]], 34.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var words := UiKit.label(Loc.t("raising.guide." + LINES[i]), UiKit.BODY, HudTheme.TEXT, false, true)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)
		box.add_child(row)
	var ok := UiKit.primary_button(Loc.t("raising.ok"))
	ok.mouse_filter = Control.MOUSE_FILTER_PASS
	ok.pressed.connect(func() -> void:
		EraSeen.save_seen("1", SEEN)
		visible = false
		closed.emit())
	box.add_child(ok)
	add_child(box)
