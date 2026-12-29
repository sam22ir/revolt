class_name SpeedButton
extends Button
## "Speed up", under anything that runs on a clock: it opens the speed-up sheet (SpeedSheet) on that job.

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = HudTheme.px(UiKit.TAP)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_font_size_override("font_size", HudTheme.font(UiKit.BODY + 1.0))
	icon = HudIcon.load_texture("hourglass")
	expand_icon = false
	add_theme_constant_override("icon_max_width", roundi(HudTheme.px(24)))
	icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HudTheme.dress(self, "blue")
	refresh()

func refresh() -> void:
	text = Loc.t("speed.button")

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		refresh()
