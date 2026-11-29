extends SceneTree
## The real game (main.tscn, against the mock server on 8787) as it looks after `wait` seconds, for checking whole screens in en and ar.
## Needs a display:  godot --path . --resolution 720x1290 -s tools/game_shot.gd -- <out.png> <lang> [wait seconds] [screen]
## `screen` opens a page first ("heroes", "reports", "settings", "alliance"), taps the HQ ("hq") or opens the jump-day story ("jump", "jump3" for the 4th page).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var lang := args[1] if args.size() > 1 else "en"
	var wait := float(args[2]) if args.size() > 2 else 12.0
	var screen := args[3] if args.size() > 3 else ""
	root.size = Vector2i(720, 1290)
	_run(out, lang, wait, screen)

func _run(out: String, lang: String, wait: float, screen: String) -> void:
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(wait).timeout
	var main := current_scene
	main.call("_apply_language", lang)
	# The first-run name prompt covers the screen; a shot wants what is under it.
	(main.get("_name_dialog") as Control).visible = false
	if screen == "hq":
		(main.get("_base") as Object).call("open_card", "hq")
	elif screen.begins_with("jump"):
		# The jump-day story: "jump" opens it, "jump3" turns that many pages first.
		var jump := main.get("_era_jump") as Object
		jump.call("open", (main.get("_session") as Object).get("state"))
		for i in int(screen.trim_prefix("jump")) if screen != "jump" else 0:
			jump.call("_turn")
	elif screen != "":
		main.call("_show_screen", screen)
	await create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
