extends SceneTree
## Saves a picture of every kind of world-map object on one patch of ground, for checking the era's art. Needs a display:
##   godot --path . -s tools/map_pieces_shot.gd -- <out.png> <liberation|modern> [zoom] [width] [height] [lang]
## Camps (own and another player's), Ash Legion posts, villages, resource sites at levels 1 to 3 and an alliance HQ.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var era := args[1]
	var zoom := float(args[2]) if args.size() > 2 else 0.8
	var size := Vector2i(int(args[3]) if args.size() > 3 else 1200, int(args[4]) if args.size() > 4 else 1000)
	var lang := args[5] if args.size() > 5 else "en"
	TranslationServer.set_locale(lang)
	CampArt.use_era(era)
	root.size = size
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	RenderingServer.set_default_clear_color(Color("1d120a"))
	var map := WorldMap.new()
	view.add_child(map)
	var centre := Vector2(32, 32)
	var camera := Camera2D.new()
	camera.position = Iso.tile_to_world(centre.x + 3, centre.y + 3)
	camera.zoom = Vector2(zoom, zoom)
	view.add_child(camera)
	await process_frame
	camera.make_current()
	var npcs: Array = []
	var kinds := ["outpost", "patrol", "convoy", "fortified_line"]
	for i in kinds.size():
		npcs.append({"id": "n%d" % i, "x": 26 + i * 4, "y": 26, "kind": kinds[i], "level": i + 1})
	var villages: Array = []
	var vk := ["shepherds", "smiths", "healers", "weavers", "messengers"]
	for i in vk.size():
		villages.append({"id": "v%d" % i, "kind": vk[i], "x": 26 + i * 3, "y": 31, "need": "food", "day": 1})
	var sites: Array = []
	for lv in 3:
		sites.append({"id": "f%d" % lv, "kind": "farmland", "x": 26 + lv * 3, "y": 35, "level": lv + 1})
		sites.append({"id": "q%d" % lv, "kind": "quarry", "x": 36 + lv * 3, "y": 35, "level": lv + 1, "mine": lv == 1})
	await map.build({
		"size": 64, "terrainSeed": 1954, "now": 0, "liberations": [], "marches": [], "sites": sites, "villages": villages,
		"hqs": [{"x": 26, "y": 39, "tag": "WLV", "mine": true}, {"x": 30, "y": 39, "tag": "EGL", "mine": false}],
		"bases": [{"x": 26, "y": 21, "tag": "Samir", "mine": true, "alliance": null}, {"x": 31, "y": 21, "tag": "Rival", "mine": false, "alliance": null}],
		"npcs": npcs,
	})
	map.set_view_zoom(maxf(zoom, 0.1))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out)
	print("SAVED ", out)
	quit()
