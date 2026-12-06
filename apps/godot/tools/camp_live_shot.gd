extends SceneTree
## The live 3D camp as the game draws it (CampLiveView), framed on one building, for checking the camp's models close up, a scaffold
## above all (docs/camp-3d-plan.md, phase 4). Needs a display:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1290 -s tools/camp_live_shot.gd -- <out.png> <building id> <level> [upgrading 0|1] [view size in m]
## Every other building stands at level 3. `upgrading` 1 puts the scaffold on the framed building.

const OTHERS_LEVEL := 3

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var id := args[1]
	var level := int(args[2])
	var upgrading := args.size() > 3 and args[3] == "1"
	var size := float(args[4]) if args.size() > 4 else 24.0
	root.size = Vector2i(720, 1290)
	_run(out, id, level, upgrading, size)

func _run(out: String, id: String, level: int, upgrading: bool, size: float) -> void:
	await process_frame
	var view := CampLiveView.new()
	root.add_child(view)
	view.build()
	var levels := {}
	for b in CampLayout.BUILDINGS:
		levels[b] = OTHERS_LEVEL
	levels[id] = level
	view.apply(levels, id if upgrading else "")
	view.show_camp(true)
	var ground: Vector3 = (view.get("_buildings") as Dictionary)[id]["ground"]
	view.set("_target", Vector2(ground.x, ground.z))
	view.set("_size", size)
	view.call("_place_camera")
	for i in 20:
		await process_frame
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(out)
	print("SHOT ", out, " ", image.get_size())
	quit()
