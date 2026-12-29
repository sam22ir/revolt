extends GutTest
## The bronze HUD's values (docs/godot-visuals-plan.md), scaled from mockup px to the viewport.

func test_the_palette() -> void:
	assert_eq(HudTheme.PANEL, Color(40.0 / 255.0, 39.0 / 255.0, 35.0 / 255.0, 0.92))
	assert_eq(HudTheme.BRASS, Color("a8834f"))
	assert_eq(HudTheme.TEXT, Color("e8d5b0"))
	assert_eq(HudTheme.TEXT_SECOND, Color("bfa77c"))
	assert_eq(HudTheme.TERRACOTTA, Color("b5532f"))
	assert_eq(HudTheme.RING, Color("e2c07a"))
	assert_eq(HudTheme.ALERT, Color("d9462b"))
	assert_eq(HudTheme.GOLD, Color("f0c060"))
	assert_eq(HudTheme.OLIVE, Color("6b7a3a"))

func test_mockup_px_scale_to_the_viewport_width() -> void:
	assert_almost_eq(HudTheme.px(375.0), 1080.0, 1e-6, "the whole phone width is the whole viewport")
	assert_almost_eq(HudTheme.px(HudTheme.SWITCH), 66.0 * 1080.0 / 375.0, 1e-6)

func test_every_framed_surface_has_a_material_and_corners_that_fit_its_frame() -> void:
	for box: FrameBox in [HudTheme.band(), HudTheme.sheet(), HudTheme.card(), HudTheme.panel(), HudTheme.panel(10.0, 6.0, true),
			HudTheme.inset(), HudTheme.progress_track()]:
		assert_not_null(box.fill)
		assert_lt(box.edge * 2.0, box.frame.get_size().x, "there is an edge to repeat between the corners")
		assert_gte(box.content_margin_left, 0.0, "margins are set, not taken from the corners")

func test_text_reads_on_every_material() -> void:
	# The brightest texels behind light text, the darkest behind ink (99th percentile), with each surface's own tint.
	for row: Array in [["cloth", HudTheme.TEXT_SECOND, true, 1.0], ["cloth", HudTheme.LACKING, true, 1.0], ["board", HudTheme.TEXT_SECOND, true, 1.0],
			["board", HudTheme.RING, true, 1.0], ["board", HudTheme.GOLD, true, 1.0]]:
		var image: Image = (load(HudTheme.KIT + "fill_%s.webp" % row[0]) as Texture2D).get_image()
		image.decompress()
		var light: Array = []
		for x in range(0, image.get_width(), 3):
			for y in range(0, image.get_height(), 3):
				light.append(_luminance(image.get_pixel(x, y) * float(row[3])))
		light.sort()
		var worst: float = light[int(light.size() * (0.95 if row[2] else 0.01))]
		var text := _luminance(row[1])
		assert_gt((maxf(text, worst) + 0.05) / (minf(text, worst) + 0.05), 4.5, "%s on %s" % [row[1], row[0]])

func test_every_button_kind_has_both_faces_and_its_text_reads_on_them() -> void:
	for kind in HudTheme.BUTTON_KINDS:
		for down in [false, true]:
			var box := HudTheme.button_box(kind, down)
			assert_not_null(box.texture, kind)
			var size := box.texture.get_size()
			assert_lt(box.texture_margin_top + box.texture_margin_bottom, size.y, kind)
			# The face's middle, where the text is; the text also has a dark outline.
			var image := box.texture.get_image()
			image.decompress()
			var face := _luminance(image.get_pixel(int(size.x * 0.5), int(size.y * 0.5)))
			var text := _luminance(Color("c9bda3") if kind == "grey" else HudTheme.BUTTON_TEXT)
			assert_gt((text + 0.05) / (face + 0.05), 3.0, "%s %s" % [kind, down])

func test_a_pressed_button_keeps_its_height_and_its_text_sinks() -> void:
	for compact in [false, true]:
		var up := HudTheme.button_box("green", false, compact)
		var down := HudTheme.button_box("green", true, compact)
		assert_eq(up.content_margin_top + up.content_margin_bottom, down.content_margin_top + down.content_margin_bottom)
		assert_gt(down.content_margin_top, up.content_margin_top)

func test_a_toggled_button_shows_its_chosen_kind_and_nothing_is_drawn_over_it() -> void:
	var button: Button = autofree(Button.new())
	HudTheme.dress(button, "wood", "amber")
	assert_eq(button.get_theme_stylebox("pressed"), HudTheme.button_box("amber"))
	assert_eq(button.get_theme_stylebox("hover_pressed"), HudTheme.button_box("amber"))
	assert_is(button.get_theme_stylebox("focus"), StyleBoxEmpty)

func after_each() -> void:
	HudTheme.use_era("")

func _luminance(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b

func test_the_switch_is_terracotta_with_a_sand_ring() -> void:
	var box := HudTheme.round_style(HudTheme.TERRACOTTA, HudTheme.RING, HudTheme.SWITCH)
	assert_eq(box.bg_color, HudTheme.TERRACOTTA)
	assert_eq(box.border_color, HudTheme.RING)
	assert_eq(box.corner_radius_top_left, roundi(HudTheme.px(HudTheme.SWITCH) * 0.5), "a circle")

func test_every_painted_piece_loads_and_its_nine_slice_fits_it() -> void:
	for box: StyleBoxTexture in [HudTheme.round_face(), HudTheme.round_face("round_big"), HudTheme.round_face("round_red", true), HudTheme.pill(), HudTheme.progress_fill()]:
		assert_not_null(box.texture)
		var size := box.texture.get_size()
		assert_lt(box.texture_margin_left + box.texture_margin_right, size.x)
		assert_lt(box.texture_margin_top + box.texture_margin_bottom, size.y)

func test_the_theme_styles_panels_and_buttons() -> void:
	var theme := HudTheme.build()
	assert_true(theme.has_stylebox("panel", "PanelContainer"))
	assert_true(theme.has_stylebox("normal", "Button"))
	assert_eq(theme.get_color("font_color", "Label"), HudTheme.TEXT)

func test_every_icon_of_the_set_loads() -> void:
	for id in HudIcon.NAMES:
		assert_not_null(HudIcon.load_texture(id), id)

func test_the_modern_kit_has_every_piece_of_the_camp_kit() -> void:
	for file: String in DirAccess.get_files_at(HudTheme.KIT_CAMP):
		if file.ends_with(".svg") or file.ends_with(".webp"):
			assert_true(ResourceLoader.exists(HudTheme.KIT_MODERN + file), file)

func test_the_modern_era_takes_its_pieces_from_its_kit() -> void:
	HudTheme.use_era("modern")
	assert_eq(HudTheme.sheet().frame.resource_path, HudTheme.KIT_MODERN + "frame_sheet.svg")
	assert_eq(HudTheme.button_box("green").texture.resource_path, HudTheme.KIT_MODERN + "btn_green.svg")
	HudTheme.use_era("liberation")
	assert_eq(HudTheme.button_box("green").texture.resource_path, HudTheme.KIT_CAMP + "btn_green.svg", "the cached boxes are dropped")

func test_text_reads_on_the_modern_materials() -> void:
	for row: Array in [["cloth", HudTheme.TEXT_SECOND], ["board", HudTheme.TEXT_SECOND], ["board", HudTheme.RING], ["cloth", HudTheme.LACKING]]:
		var image: Image = (load(HudTheme.KIT_MODERN + "fill_%s.webp" % row[0]) as Texture2D).get_image()
		image.decompress()
		var light: Array = []
		for x in range(0, image.get_width(), 3):
			for y in range(0, image.get_height(), 3):
				light.append(_luminance(image.get_pixel(x, y)))
		light.sort()
		var worst: float = light[int(light.size() * 0.95)]
		var text := _luminance(row[1])
		assert_gt((maxf(text, worst) + 0.05) / (minf(text, worst) + 0.05), 4.5, "%s on modern %s" % [row[1], row[0]])

func test_the_modern_era_shows_its_painted_icons() -> void:
	for camp: String in HudIcon.MODERN:
		assert_true(ResourceLoader.exists(HudIcon.MODERN_DIR + String(HudIcon.MODERN[camp]) + ".webp"), camp)
	for later: String in ["water", "fuel", "bag"]:
		assert_true(ResourceLoader.exists(HudIcon.MODERN_DIR + later + ".webp"), later)
	assert_eq(HudIcon.path_of("food"), HudIcon.DIR + "food.webp", "the camp keeps its icons")
	HudTheme.use_era("modern")
	assert_eq(HudIcon.path_of("food"), HudIcon.MODERN_DIR + "wheat.webp")
	assert_eq(HudIcon.path_of("funds"), HudIcon.DIR + "funds.webp", "an icon with no modern picture keeps the camp's")
	assert_eq(HudIcon.load_texture("food").resource_path, HudIcon.MODERN_DIR + "wheat.webp")
