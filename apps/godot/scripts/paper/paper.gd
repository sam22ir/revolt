class_name Paper
extends RefCounted
## Paper on the pages that are places: notes pinned to the board, reports on the table, the pages of the book. A section built with the kit is
## turned into one by `dress`: its board becomes paper and its light words ink; dark pills, badges and buttons on it stay as they are.

const NOTE: Texture2D = preload("res://art/paper/note.webp")
const PIN: Texture2D = preload("res://art/paper/pin.webp")
const INK := Color("37230f")
const SOFT := Color("6a4c2c")
const RUST := Color("8a3a12")
const GREEN := Color("3f6a17")
const RED := Color("a3241a")
## A light word's colour, and the ink it becomes.
const INKS := {
	HudTheme.TEXT: INK, HudTheme.BUTTON_TEXT: INK, HudTheme.TEXT_SECOND: SOFT, HudTheme.RING: RUST, HudTheme.GOLD: RUST, HudTheme.LACKING: RED, Color("9cc25a"): GREEN,
}

## A sheet of paper as a panel's box; margins in mockup px. `tint` colours it a little.
static func box(margin_x := 15.0, margin_y := 13.0, tint := Color.WHITE) -> StyleBoxTexture:
	var b := StyleBoxTexture.new()
	b.texture = NOTE
	b.set_texture_margin_all(46.0)
	b.modulate_color = tint
	b.content_margin_left = HudTheme.px(margin_x)
	b.content_margin_right = HudTheme.px(margin_x)
	b.content_margin_top = HudTheme.px(margin_y)
	b.content_margin_bottom = HudTheme.px(margin_y)
	return b

## Turns a card of the kit into a paper. `pinned` puts a pin at the middle of its top edge.
static func dress(card: Control, pinned := false, tint := Color.WHITE) -> void:
	if card is ListRow:
		(card as ListRow).on_paper(tint)
	elif card is PanelContainer:
		card.add_theme_stylebox_override("panel", box(15.0, 17.0 if pinned else 13.0, tint))
	elif card is Button:
		for state in ["normal", "hover", "disabled"]:
			card.add_theme_stylebox_override(state, box(12.0, 10.0, tint))
		for state in ["pressed", "hover_pressed"]:
			card.add_theme_stylebox_override(state, box(12.0, 10.0, tint.darkened(0.12)))
	ink(card, true)
	if pinned:
		card.draw.connect(_draw_pin.bind(card))

static func _draw_pin(card: Control) -> void:
	var side := HudTheme.px(23.0)
	card.draw_texture_rect(PIN, Rect2(card.size.x * 0.5 - side * 0.5, -side * 0.32, side, side), false)

## Every light word under `root` that stands on the paper itself, in ink.
static func ink(root: Node, first := false) -> void:
	if root is Label:
		var l := root as Label
		if l.has_theme_constant_override("outline_size") and l.get_theme_constant("outline_size") > 0:
			return
		var now := l.get_theme_color("font_color")
		for light: Color in INKS:
			if now.is_equal_approx(light):
				l.add_theme_color_override("font_color", INKS[light])
				break
		return
	# What carries its own ground keeps its own colours.
	if not first and (root is PanelContainer or root is BaseButton):
		return
	for c in root.get_children():
		ink(c)
