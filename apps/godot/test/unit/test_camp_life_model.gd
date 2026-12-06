extends GutTest
## The camp's people (docs/camp-3d-plan.md, phase 3b): who is in the camp at which levels, where each walks or stands (its path or
## point must exist in the layout), how a path is walked (out, back, the drill's halt) and which action a person plays.

const LAYOUT_PATH := "res://data/camp_live_layout.json"

func _levels(hq: int, farm := 0, armory := 0, barracks := 0, watchtower := 0) -> Dictionary:
	return {"hq": hq, "farm": farm, "armory": armory, "barracks": barracks, "watchtower": watchtower}

func _roles(plan: Array, role: String) -> int:
	var n := 0
	for e in plan:
		if e["role"] == role:
			n += 1
	return n

func test_an_empty_camp_has_its_drill_the_fire_and_the_road() -> void:
	var plan := CampLifeModel.plan(_levels(0))
	assert_eq(_roles(plan, FigureModel.INFANTRY), CampLifeModel.MIN_DRILL + CampLifeModel.FIRE_PEOPLE + 0, "drill and fire")
	assert_eq(_roles(plan, FigureModel.GUARD), 0, "no guard without the HQ")
	assert_eq(_roles(plan, FigureModel.FARMER), 0, "no farmers without the farm")
	assert_eq(_roles(plan, FigureModel.MULE), 1)
	assert_eq(_roles(plan, "cart"), 1)

func test_the_drill_grows_with_the_hq_and_is_capped() -> void:
	assert_eq(_roles(CampLifeModel.plan(_levels(4)), FigureModel.INFANTRY) - CampLifeModel.FIRE_PEOPLE, 5, "3 + 4/2")
	assert_eq(_roles(CampLifeModel.plan(_levels(10)), FigureModel.INFANTRY) - CampLifeModel.FIRE_PEOPLE, CampLifeModel.MAX_DRILL, "capped")

func test_the_guards_follow_the_hq_and_the_watchtower() -> void:
	var with_hq := CampLifeModel.plan(_levels(1))
	var keys := []
	for e in with_hq:
		keys.append(e["key"])
	assert_true(keys.has("guard_hq"))
	assert_false(keys.has("guard_tower"))
	assert_false(keys.has("sniper"))
	var with_tower := CampLifeModel.plan(_levels(1, 0, 0, 0, 1))
	keys.clear()
	for e in with_tower:
		keys.append(e["key"])
	assert_true(keys.has("guard_tower"))
	assert_true(keys.has("sniper"))

func test_the_farmers_follow_the_farm_and_are_capped() -> void:
	assert_eq(_roles(CampLifeModel.plan(_levels(0, 1)), FigureModel.FARMER), 1)
	assert_eq(_roles(CampLifeModel.plan(_levels(0, 3)), FigureModel.FARMER), 2)
	assert_eq(_roles(CampLifeModel.plan(_levels(0, 10)), FigureModel.FARMER), CampLifeModel.MAX_FARMERS)

func test_the_porters_need_the_armory_and_the_barracks() -> void:
	var count := func(plan: Array) -> int:
		var n := 0
		for e in plan:
			if e["key"] == "porter":
				n += 1
		return n
	assert_eq(count.call(CampLifeModel.plan(_levels(0, 0, 1, 0))), 0, "armory alone")
	assert_eq(count.call(CampLifeModel.plan(_levels(0, 0, 0, 1))), 0, "barracks alone")
	assert_eq(count.call(CampLifeModel.plan(_levels(0, 0, 1, 1))), 1)
	assert_eq(count.call(CampLifeModel.plan(_levels(8, 0, 1, 1))), CampLifeModel.MAX_PORTERS, "capped")
	for e in CampLifeModel.plan(_levels(8, 0, 1, 1)):
		if e["key"] == "porter":
			assert_eq(e["moving"], "carry")

func test_the_whole_camp_stays_within_the_people_cap() -> void:
	var plan := CampLifeModel.plan(_levels(10, 10, 10, 10, 10))
	var people := 0
	for e in plan:
		if e["role"] != "cart" and e["role"] != FigureModel.MULE:
			people += 1
	assert_lte(people, 6 + 2 + 3 + 2 + 3 + 1 + 1, "drill, guards, farmers, porters, fire, sniper")

func test_every_plan_key_is_in_the_layout() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	var life: Dictionary = layout["life"]
	for e in CampLifeModel.plan(_levels(10, 10, 10, 10, 10)):
		if e["motion"] == "stand":
			assert_true(life["points"].has(e["key"]), "point " + e["key"])
		else:
			assert_true(life["paths"].has(e["key"]), "path " + e["key"])
			assert_gt(float(life["paths"][e["key"]]["speed"]), 0.0)

func test_an_open_path_goes_out_and_back() -> void:
	var a := Vector3(0, 0, 0)
	var b := Vector3(10, 0, 0)
	var c := Vector3(10, 0, 10)
	assert_eq(CampLifeModel.loop_of([a, b, c], false), [a, b, c, b])
	assert_eq(CampLifeModel.loop_of([a, b, c], true), [a, b, c])
	assert_eq(CampLifeModel.loop_of([a, b], false), [a, b])

func test_a_closed_path_halts_at_its_start() -> void:
	var square := [Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(2, 0, 2), Vector3(0, 0, 2)]
	# 8 m at 2 m/s is a 4 s lap, then a 1 s halt: the cycle is 5 s.
	var walking := CampLifeModel.march_at(square, true, 2.0, 1.0, 0.0, 0.0)
	assert_true(walking["moving"])
	assert_eq(walking["at"], Vector3(0, 0, 0))
	assert_almost_eq(walking["heading"].x, 1.0, 1e-6)
	var second_side := CampLifeModel.march_at(square, true, 2.0, 1.0, 0.0, 2.0)
	assert_eq(second_side["at"], Vector3(2, 0, 2), "the second side, 2 m along")
	var halted := CampLifeModel.march_at(square, true, 2.0, 1.0, 0.0, 4.5)
	assert_false(halted["moving"], "halted at the start")
	assert_eq(halted["at"], Vector3(0, 0, 0))
	var again := CampLifeModel.march_at(square, true, 2.0, 1.0, 0.0, 5.5)
	assert_true(again["moving"], "marches again after the halt")

func test_an_open_path_walks_to_the_end_and_back() -> void:
	var line := [Vector3(0, 0, 0), Vector3(10, 0, 0)]
	assert_almost_eq((CampLifeModel.march_at(line, false, 1.0, 0.0, 0.0, 5.0)["at"] as Vector3).x, 5.0, 1e-6)
	assert_almost_eq((CampLifeModel.march_at(line, false, 1.0, 0.0, 0.0, 12.0)["at"] as Vector3).x, 8.0, 1e-6, "back from the end")
	var heading: Vector2 = CampLifeModel.march_at(line, false, 1.0, 0.0, 0.0, 12.0)["heading"]
	assert_almost_eq(heading.x, -1.0, 1e-6, "walking back")

func test_an_offset_puts_a_person_behind() -> void:
	var line := [Vector3(0, 0, 0), Vector3(10, 0, 0)]
	var behind := CampLifeModel.march_at(line, false, 1.0, 0.0, -2.0, 5.0)
	assert_almost_eq((behind["at"] as Vector3).x, 3.0, 1e-6)

func test_a_person_plays_walk_or_carry_while_moving_and_idles_otherwise() -> void:
	var farmer := CampLifeModel._march(FigureModel.FARMER, "farm_a", 0.0)
	assert_eq(CampLifeModel.action_at(farmer, true, 0.0), "walk")
	assert_eq(CampLifeModel.action_at(farmer, false, 0.0), "idle")
	var porter := CampLifeModel._march(FigureModel.INFANTRY, "porter", 0.0, "carry")
	assert_eq(CampLifeModel.action_at(porter, true, 0.0), "carry")

func test_the_fire_people_cheer_now_and_then() -> void:
	var fire := CampLifeModel._stand(FigureModel.INFANTRY, "fire_0")
	fire["cheer_every"] = 15.0
	fire["cheer_for"] = 3.0
	fire["phase"] = 0.0
	assert_eq(CampLifeModel.action_at(fire, false, 1.0), "cheer")
	assert_eq(CampLifeModel.action_at(fire, false, 5.0), "idle")
	assert_eq(CampLifeModel.action_at(fire, false, 16.0), "cheer", "the next window")

func test_every_role_in_the_plan_has_a_figure_or_is_the_cart() -> void:
	for e in CampLifeModel.plan(_levels(10, 10, 10, 10, 10)):
		assert_true(e["role"] == "cart" or FigureModel.ROLES.has(e["role"]), e["role"])

func test_the_mule_walks_and_idles_and_the_cart_loads() -> void:
	var mule := (load(FigureModel.path_of(FigureModel.MULE)) as PackedScene).instantiate()
	var player := mule.find_children("*", "AnimationPlayer", true, false)
	assert_eq(player.size(), 1, "one animation player")
	var anim := player[0] as AnimationPlayer
	assert_true(anim.has_animation("walk"))
	assert_true(anim.has_animation("idle"))
	mule.free()
	assert_not_null(load("res://art/camp_live/props/cart.glb") as PackedScene)

func test_the_mule_and_the_cart_have_geometry_of_a_mule_and_a_cart() -> void:
	var mule := (load(FigureModel.path_of(FigureModel.MULE)) as PackedScene).instantiate() as Node3D
	var meshes := mule.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 0, "the mule has meshes")
	var cart := (load("res://art/camp_live/props/cart.glb") as PackedScene).instantiate() as Node3D
	var cart_meshes := cart.find_children("*", "MeshInstance3D", true, false)
	assert_gt(cart_meshes.size(), 0, "the cart has meshes")
	var box := AABB()
	for m in cart_meshes:
		box = box.merge((m as MeshInstance3D).get_aabb())
	gut.p("cart aabb %s; mule meshes %d" % [str(box.size), meshes.size()])
	mule.free()
	cart.free()
