extends SceneTree
## The live 3D camp as the game draws it (CampLiveView), framed on one building, for checking the camp's models close up, a scaffold
## above all (docs/camp-3d-plan.md, phase 4). Needs a display:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1290 -s tools/camp_live_shot.gd -- <out.png> <building id> <level> [upgrading 0|1] [view size in m] [level of the others]
## Every other building stands at level 3 unless the last argument says otherwise (0: a new base, all plots). `upgrading` 1 puts the scaffold on the framed building. An id of `loot:<item>` (crates, sacks,
## strongbox) shows the guided opening's three loot piles and frames the one named.

const OTHERS_LEVEL := 3

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var id := args[1]
	var level := int(args[2])
	var upgrading := args.size() > 3 and args[3] == "1"
	var size := float(args[4]) if args.size() > 4 else 24.0
	var others := int(args[5]) if args.size() > 5 else OTHERS_LEVEL
	root.size = Vector2i(720, 1290)
	_run(out, id, level, upgrading, size, others)

func _run(out: String, id: String, level: int, upgrading: bool, size: float, others: int) -> void:
	await process_frame
	var view := CampLiveView.new()
	root.add_child(view)
	view.build()
	var levels := {}
	for b in CampLayout.BUILDINGS:
		levels[b] = others
	var loot := id.begins_with("loot:")
	if not loot:
		levels[id] = level
	view.apply(levels, id if upgrading and not loot else "")
	view.show_camp(true)
	var ground := Vector3.ZERO
	if loot:
		# All three of the guided opening's piles are shown; the view is framed on the one named.
		for item: String in (view.get("_loot_nodes") as Dictionary):
			view.set_loot_shown(item, true)
		ground = ((view.get("_loot_nodes") as Dictionary)[id.trim_prefix("loot:")]["node"] as Node3D).position
	else:
		ground = (view.get("_buildings") as Dictionary)[id]["ground"]
	view.set("_target", Vector2(ground.x, ground.z))
	view.set("_size", size)
	view.call("_place_camera")
	for i in 20:
		await process_frame
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(out)
	print("SHOT ", out, " ", image.get_size())
	if loot:
		# The tap path: a pick at the middle of the pile gives it back while it is shown, and nothing once it is hidden.
		var item := id.trim_prefix("loot:")
		var middle := ((view.get("_loot_nodes") as Dictionary)[item]["box"] as AABB).get_center()
		print("PICK ", item, " shown: '", view.pick(view.screen_of(middle)), "'")
		# How much of the pile's outline answers to it: a grid over the screen box of the pile, counting what each point picks.
		var rect := Rect2(view.screen_of(middle), Vector2.ZERO)
		for point in view.call("_box_points", (view.get("_loot_nodes") as Dictionary)[item]["box"]):
			rect = rect.expand(point)
		var counts := {}
		for i in 11:
			for j in 11:
				var at := rect.position + rect.size * Vector2(i, j) / 10.0
				var got: String = view.pick(at)
				counts[got] = int(counts.get(got, 0)) + 1
		print("PICKGRID ", item, " ", counts)
		view.set_loot_shown(item, false)
		print("PICK ", item, " hidden: '", view.pick(view.screen_of(middle)), "'")
	quit()
