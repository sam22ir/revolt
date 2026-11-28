extends SceneTree
## The liberation countdown and its story card as the game draws them, for checking en and ar. Needs a display:
##   godot --path . -s tools/era_notice_shot.gd -- <out.png> <lang> [card: 1 shows the notice, 2 the welcome after the jump]

const DAY := 86_400_000
const NOW := 1_793_800_000_000

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	TranslationServer.set_locale(args[1] if args.size() > 1 else "en")
	var card_kind := args[2] if args.size() > 2 else "0"
	root.size = Vector2i(720, 1290)
	var hud := Control.new()
	hud.theme = HudTheme.build()
	hud.layout_direction = Control.LAYOUT_DIRECTION_LOCALE
	root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("6b5a3a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(bg)
	var timeline := {"era": "liberation", "openedAt": NOW - 11 * DAY - 7_200_000, "noticeAt": NOW - 7_200_000, "transitionAt": NOW + 3 * DAY - 7_200_000, "noticeActive": true}
	var banner := EraBanner.new()
	banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	banner.offset_bottom = -HudTheme.px(150.0)
	hud.add_child(banner)
	banner.show_for(timeline, NOW)
	var card := EraNotice.new()
	hud.add_child(card)
	if card_kind == "1":
		card.open(timeline, NOW)
	elif card_kind == "2":
		banner.visible = false
		card.open_welcome()
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
