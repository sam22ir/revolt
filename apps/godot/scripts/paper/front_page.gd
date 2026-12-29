class_name FrontPage
extends Control
## The front page itself, laid out once at its own size (SIZE px) from PaperModel.page: the paper's name, the headline, the fight's picture in
## the press's dots, the story, the hero who led and the numbers. It mirrors in Arabic. PaperScene shows it and turns it into a picture to share.

const SIZE := Vector2(1080.0, 1500.0)
const SHEET: Texture2D = preload("res://art/paper/news.webp")
const PRESS: Shader = preload("res://scripts/paper/halftone.gdshader")
const INK := Color("241a12")
const SOFT := Color("5b4a38")
const RED := Color("9c2a1a")
const EDGE := 58.0

static var _fonts := {}

func _init(page: Dictionary) -> void:
	# The whole of its viewport, whichever way the language runs.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	var lang := Fmt.lang()
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	column.offset_left = EDGE
	column.offset_right = -EDGE
	column.offset_top = 40.0
	column.offset_bottom = -44.0
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var ears := HBoxContainer.new()
	ears.add_child(_text(Loc.t("paper.motto"), 27, SOFT, false))
	var issue := _text(Loc.t("paper.issue", {"n": Fmt.amount(lang, page["issue"])}), 27, SOFT, false)
	issue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	issue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ears.add_child(issue)
	column.add_child(ears)
	column.add_child(_rule(3.0))
	var title := _text(Loc.t("paper.name"), 104, INK, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(_rule(8.0))
	column.add_child(_rule(2.0))
	# A long headline is set smaller, so the page always fits.
	var head := _text(page["head"], 88 if String(page["head"]).length() < 27 else 74, INK, true, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	if String(page["under"]) != "":
		var under := _text(page["under"], 38, RED, true, true)
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(under)
	var picture := _press(Picture.texture_of(page["picture"]), Vector2(SIZE.x - EDGE * 2.0, 280.0), Vector2(0.5, 0.45), 190.0)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(picture)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 26)
	column.add_child(foot)
	if String(page["hero"]) != "":
		foot.add_child(_hero(page["hero"]))
	var story := VBoxContainer.new()
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_theme_constant_override("separation", 6)
	story.add_child(_text(page["story"], 34, INK, false, true))
	foot.add_child(story)
	foot.add_child(_numbers(page, lang))
	column.add_child(_rule(3.0))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 22)
	for i: String in ["one", "two", "three"]:
		var side := _text(Loc.t("paper.side." + i), 25, SOFT, false, true)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sides.add_child(side)
	column.add_child(sides)

func _draw() -> void:
	draw_texture_rect(SHEET, Rect2(Vector2.ZERO, SIZE), false)

## The press's letters: Playfair Display, and Amiri for Arabic, each standing in for the other's script. Both leave much air above and below a
## line, which a newspaper does not.
static func font(heavy: bool, size_px: int) -> Font:
	var arabic_page := Fmt.lang() == "ar"
	var key := "%s%s%d" % [heavy, arabic_page, size_px]
	if not _fonts.has(key):
		var f := FontVariation.new()
		var latin: Font = load("res://fonts/PlayfairDisplay-%s.woff2" % ("Black" if heavy else "Bold"))
		var arabic: Font = load("res://fonts/Amiri-Bold.woff2")
		var first := arabic if arabic_page else latin
		f.base_font = first
		f.fallbacks = [latin if first == arabic else arabic, load("res://fonts/IBMPlexSansArabic-Bold.ttf")] as Array[Font]
		f.spacing_top = -roundi(size_px * (0.26 if arabic_page else 0.16))
		f.spacing_bottom = -roundi(size_px * (0.24 if arabic_page else 0.02))
		_fonts[key] = f
	return _fonts[key]

func _text(text: String, size_px: int, colour: Color, heavy: bool, wrap := false) -> Label:
	# Amiri is drawn small on its square.
	var real := size_px if Fmt.lang() != "ar" else roundi(size_px * 1.2)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(heavy, real))
	l.add_theme_font_size_override("font_size", real)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("line_spacing", 0)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _rule(thick: float) -> Control:
	var r := ColorRect.new()
	r.color = INK
	r.custom_minimum_size.y = thick
	return r

## A picture as the press prints it, in a thin frame.
func _press(tex: Texture2D, box: Vector2, focus: Vector2, dots: float) -> Control:
	var holder := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = INK
	frame.set_content_margin_all(4.0)
	holder.add_theme_stylebox_override("panel", frame)
	var shown := Control.new()
	shown.custom_minimum_size = box - Vector2.ONE * 8.0
	shown.clip_contents = true
	var shades := ShaderMaterial.new()
	shades.shader = PRESS
	shades.set_shader_parameter("dots", dots * tex.get_width() / maxf(1.0, Picture.crop(tex.get_size(), box, focus).size.x))
	shades.set_shader_parameter("aspect", tex.get_size().y / tex.get_size().x)
	shown.material = shades
	shown.draw.connect(func() -> void: shown.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, shown.size), Picture.crop(tex.get_size(), shown.size, focus)))
	holder.add_child(shown)
	return holder

func _hero(id: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(_press(Picture.texture_of("heroes/" + id), Vector2(236.0, 236.0), Vector2(0.5, 0.25), 62.0))
	var who := _text(Loc.t("hero.%s.name" % id), 28, INK, true, true)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.custom_minimum_size.x = 236.0
	v.add_child(who)
	var quote := _text(Loc.t("paper.quote"), 24, SOFT, false, true)
	quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quote.custom_minimum_size.x = 236.0
	v.add_child(quote)
	return v

func _numbers(page: Dictionary, lang: String) -> Control:
	var box := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(INK, 0.06)
	frame.border_color = INK
	frame.set_border_width_all(3)
	frame.set_content_margin_all(14.0)
	box.add_theme_stylebox_override("panel", frame)
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 226.0
	v.add_theme_constant_override("separation", 0)
	box.add_child(v)
	for row: Array in [["sent", page["sent"], INK], ["beaten", page["beaten"], INK], ["lost", page["lost"], RED]]:
		var h := HBoxContainer.new()
		h.add_child(_text(Loc.t("paper." + String(row[0])), 28, SOFT, false))
		var n := _text(Fmt.amount(lang, row[1]), 36, row[2], true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(n)
		v.add_child(h)
	var loot: Array = page["loot"]
	if not loot.is_empty():
		v.add_child(_rule(2.0))
		v.add_child(_text(Loc.t("paper.taken"), 28, SOFT, false))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		for item: Dictionary in loot.slice(0, 4):
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 4)
			var icon := TextureRect.new()
			icon.texture = HudIcon.load_texture(String(item["id"]))
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(38, 38)
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			h.add_child(icon)
			h.add_child(_text(Fmt.amount(lang, item["amount"]), 27, INK, true))
			grid.add_child(h)
		v.add_child(grid)
	return box
