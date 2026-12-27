extends SceneTree
## Films the camp as the game draws it, frame by frame (so a slow machine still gives smooth film), to judge how things move. Needs a display:
##   godot --path . -s tools/camp_film.gd -- <folder> <zoom> <world x,y> <w> <h> [seconds] [fps] [state of camp2d_shot.gd]
## Then: ffmpeg -framerate 30 -i <folder>/%04d.jpg -pix_fmt yuv420p film.mp4

const Shot := preload("res://tools/camp2d_shot.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var size := Vector2i(int(args[3]), int(args[4]))
	var seconds := float(args[5]) if args.size() > 5 else 6.0
	var fps := int(args[6]) if args.size() > 6 else 30
	var preset: Array = Shot.STATES[args[7] if args.size() > 7 else "busy"]
	root.size = size
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var layer := CanvasLayer.new()
	view.add_child(layer)
	var base := BaseView.new()
	base.layer = layer
	layer.add_child(base)
	var levels: Dictionary = preset[0]
	var caps := Balance.storage_cap(int(levels["hq"]))
	var amounts := {}
	for id: String in preset[3]:
		amounts[id] = float(caps[id]) * float(preset[3][id])
	var summary := CampSummary.build(levels, preset[1], preset[2], amounts)
	summary["people"] = true
	base.build()
	base.apply_fit(Vector2(size), 0.0, 0.0)
	base.set_labels_shown(false)
	base.set_state(levels, preset[1], Shot.NOW, summary)
	var xy := args[2].split(",")
	base.zoom_about(float(args[1]), layer.offset + Vector2(float(xy[0]), float(xy[1])) * layer.scale)
	for i in 3:
		await process_frame
	DirAccess.make_dir_recursive_absolute(args[0])
	for i in int(seconds * fps):
		base.set_state(levels, preset[1], Shot.NOW + roundi(i * 1000.0 / fps), summary)
		await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_jpg("%s/%04d.jpg" % [args[0], i], 0.92)
	quit()
