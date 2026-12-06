extends GutTest
## The live 3D camp's pure math (docs/camp-3d-plan.md, phase 2b): the pan and zoom limits, the pick ray against a building's box, the
## fit from the 2D camp to the ground, and the overlay's scale.

func test_the_target_stays_inside_the_bounds_shrunk_by_the_reach() -> void:
	var bounds := Rect2(0.0, 0.0, 100.0, 80.0)
	assert_eq(CampLiveMath.clamp_target(Vector2(-50.0, 500.0), bounds, 10.0), Vector2(10.0, 70.0))
	assert_eq(CampLiveMath.clamp_target(Vector2(40.0, 40.0), bounds, 10.0), Vector2(40.0, 40.0))

func test_a_view_wider_than_the_bounds_is_centred() -> void:
	var bounds := Rect2(0.0, 0.0, 100.0, 80.0)
	assert_eq(CampLiveMath.clamp_target(Vector2(0.0, 0.0), bounds, 60.0), bounds.get_center())

func test_zoom_out_stops_before_the_view_shows_past_the_terrain() -> void:
	var bounds := Rect2(0.0, 0.0, 120.0, 90.0)
	assert_almost_eq(CampLiveMath.max_size_within(bounds, 130.0), 45.0 / CampLiveMath.REACH_PER_SIZE, 1e-6)
	assert_eq(CampLiveMath.max_size_within(bounds, 30.0), 30.0)
	assert_almost_eq(CampLiveMath.reach_of(60.0), 60.0 * CampLiveMath.REACH_PER_SIZE, 1e-6)

func test_the_ray_hits_a_box_at_its_near_face() -> void:
	var box := AABB(Vector3(-1.0, 0.0, -1.0), Vector3(2.0, 3.0, 2.0))
	assert_almost_eq(CampLiveMath.ray_box_distance(Vector3(0.0, 1.0, 10.0), Vector3(0.0, 0.0, -1.0), box), 9.0, 1e-6)

func test_a_ray_that_misses_or_points_away_gets_no_hit() -> void:
	var box := AABB(Vector3(-1.0, 0.0, -1.0), Vector3(2.0, 3.0, 2.0))
	assert_eq(CampLiveMath.ray_box_distance(Vector3(5.0, 1.0, 10.0), Vector3(0.0, 0.0, -1.0), box), -1.0)
	assert_eq(CampLiveMath.ray_box_distance(Vector3(0.0, 1.0, 10.0), Vector3(0.0, 0.0, 1.0), box), -1.0)

func test_a_ray_starting_inside_a_box_hits_at_zero() -> void:
	var box := AABB(Vector3(-1.0, 0.0, -1.0), Vector3(2.0, 3.0, 2.0))
	assert_eq(CampLiveMath.ray_box_distance(Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0), box), 0.0)

func test_the_pick_is_the_nearest_building_the_ray_meets() -> void:
	var boxes := {
		"far": AABB(Vector3(-1.0, 0.0, -20.0), Vector3(2.0, 3.0, 2.0)),
		"near": AABB(Vector3(-1.0, 0.0, -5.0), Vector3(2.0, 3.0, 2.0)),
		"aside": AABB(Vector3(6.0, 0.0, -20.0), Vector3(2.0, 3.0, 2.0)),
	}
	assert_eq(CampLiveMath.pick(Vector3(0.0, 1.0, 10.0), Vector3(0.0, 0.0, -1.0), boxes), "near")
	assert_eq(CampLiveMath.pick(Vector3(0.0, 1.0, 10.0), Vector3(1.0, 0.0, 0.0), boxes), "")

func test_a_loot_pile_wins_over_a_building_in_front_of_it() -> void:
	# The guided opening's crates stand beside the barracks: the barracks' box is met first along the ray through the pile, and must
	# not take the tap (found in the real view: 119 of 121 points over the crates picked the barracks).
	var boxes := {
		"barracks": AABB(Vector3(-1.0, 0.0, -5.0), Vector3(2.0, 3.0, 2.0)),
		"loot:crates": AABB(Vector3(-0.5, 0.0, -12.0), Vector3(1.0, 1.0, 1.0)),
	}
	assert_eq(CampLiveMath.pick(Vector3(0.0, 0.5, 10.0), Vector3(0.0, 0.0, -1.0), boxes), "loot:crates")

func test_a_ray_that_misses_the_loot_still_picks_the_building() -> void:
	var boxes := {
		"barracks": AABB(Vector3(-1.0, 0.0, -5.0), Vector3(2.0, 3.0, 2.0)),
		"loot:crates": AABB(Vector3(4.0, 0.0, -12.0), Vector3(1.0, 1.0, 1.0)),
	}
	assert_eq(CampLiveMath.pick(Vector3(0.0, 0.5, 10.0), Vector3(0.0, 0.0, -1.0), boxes), "barracks")

func test_the_nearer_of_two_loot_piles_is_picked() -> void:
	var boxes := {
		"loot:far": AABB(Vector3(-1.0, 0.0, -20.0), Vector3(2.0, 1.0, 2.0)),
		"loot:near": AABB(Vector3(-1.0, 0.0, -8.0), Vector3(2.0, 1.0, 2.0)),
	}
	assert_eq(CampLiveMath.pick(Vector3(0.0, 0.5, 10.0), Vector3(0.0, 0.0, -1.0), boxes), "loot:near")

func test_the_fit_recovers_an_affine_map_exactly() -> void:
	# dst = M src + t with a rotation and a squash, the way the ground foreshortens.
	var src := [Vector2(0.0, 0.0), Vector2(100.0, 0.0), Vector2(0.0, 200.0), Vector2(120.0, 180.0)]
	var dst: Array = []
	for p: Vector2 in src:
		dst.append(Vector2(0.5 * p.x + 0.3 * p.y + 7.0, -0.2 * p.x + 0.9 * p.y - 3.0))
	var xf := CampLiveMath.fit_affine(src, dst)
	for i in src.size():
		var got: Vector2 = xf * (src[i] as Vector2)
		assert_almost_eq(got.x, (dst[i] as Vector2).x, 1e-3)
		assert_almost_eq(got.y, (dst[i] as Vector2).y, 1e-3)

func test_the_fit_is_least_squares_over_noisy_points() -> void:
	var src := [Vector2(0.0, 0.0), Vector2(100.0, 0.0), Vector2(0.0, 100.0), Vector2(100.0, 100.0)]
	var dst := [Vector2(1.0, 1.0), Vector2(101.0, 0.0), Vector2(-1.0, 101.0), Vector2(101.0, 99.0)]
	var xf := CampLiveMath.fit_affine(src, dst)
	var err := 0.0
	for i in src.size():
		err += ((xf * (src[i] as Vector2)) as Vector2).distance_to(dst[i] as Vector2)
	assert_lt(err / 4.0, 2.0)

func test_the_scale_of_an_affine_is_the_root_of_its_area_factor() -> void:
	var xf := Transform2D(Vector2(2.0, 0.0), Vector2(0.0, 8.0), Vector2.ZERO)
	assert_almost_eq(CampLiveMath.scale_of(xf), 4.0, 1e-6)

func test_the_overlay_scales_with_the_view_and_the_metres_per_unit() -> void:
	# A 30 m view on a 900 px screen: 30 px a metre; 0.05 m a world unit: 1.5 px a unit.
	var px := CampLiveMath.px_per_metre(900.0, 30.0)
	assert_almost_eq(px, 30.0, 1e-6)
	assert_almost_eq(CampLiveMath.overlay_scale(px, 0.05), 1.5, 1e-6)
	assert_almost_eq(CampLiveMath.px_per_metre(900.0, 60.0), 15.0, 1e-6)

## The kit's projection (phase 2c): a painting point at height 0 maps to the metres of `Kit.ground`, with no fit.
func _proj() -> Dictionary:
	return {"centre": [768.0, 1376.0], "up": cos(deg_to_rad(30.0)), "s45": sqrt(0.5), "px": 1.0 / 25.0}

func test_the_projection_of_the_painting_origin_is_the_world_origin() -> void:
	assert_almost_eq(CampLiveMath.ground_of(Vector2(768.0, 1376.0), 0.0, _proj()), Vector3.ZERO, Vector3.ONE * 1e-6)

func test_a_painting_point_to_the_right_goes_along_x_and_minus_z() -> void:
	# 25 painting px to the right, at height 0: right = 25, back = 0, so x = 25 * s45 / 25 m and z = -25 * s45 / 25 m.
	var g := CampLiveMath.ground_of(Vector2(793.0, 1376.0), 0.0, _proj())
	assert_almost_eq(g.x, sqrt(0.5), 1e-5)
	assert_almost_eq(g.z, -sqrt(0.5), 1e-5)

func test_the_painting_transform_is_the_projection_derivative() -> void:
	var proj := _proj()
	var xf := CampLiveMath.painting_transform(proj)
	var p := Vector2(500.0, 900.0)
	var d := Vector2(12.0, -7.0)
	var moved := CampLiveMath.ground_of(p + d, 0.0, proj) - CampLiveMath.ground_of(p, 0.0, proj)
	var mapped := xf * d
	assert_almost_eq(moved.x, mapped.x, 1e-5)
	assert_almost_eq(moved.z, mapped.y, 1e-5)
	# The overlay's scale is the metres per painting px: 2 * s45 * px.
	assert_almost_eq(CampLiveMath.scale_of(xf), 2.0 * sqrt(0.5) / 25.0, 1e-6)

func test_the_height_grid_is_bilinear_and_clamped_to_its_edges() -> void:
	var grid := {"origin": [0.0, 0.0], "step": 10.0, "cols": 2, "rows": 2, "values": [[0.0, 10.0], [20.0, 30.0]]}
	assert_almost_eq(CampLiveMath.height_at(grid, Vector2(5.0, 5.0)), 15.0, 1e-6)
	assert_almost_eq(CampLiveMath.height_at(grid, Vector2(10.0, 0.0)), 10.0, 1e-6)
	assert_almost_eq(CampLiveMath.height_at(grid, Vector2(-50.0, 500.0)), 20.0, 1e-6)

## The layout the export wrote: every loot pile's 3D position is the projection of its painting point on the height grid (the
## exporter's own sums, checked here by the game's code), so the piles stand where the 2D camp's points are.
func test_the_layout_loot_piles_are_the_projection_of_their_painting_points() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/camp_live_layout.json"))
	var proj: Dictionary = layout["projection"]
	var grid: Dictionary = layout["heights"]
	for item in layout["guide"]["loot"]:
		var pile: Dictionary = layout["guide"]["loot"][item]
		var painting := Vector2(float(pile["painting"][0]), float(pile["painting"][1]))
		var g := CampLiveMath.ground_of(painting, CampLiveMath.height_at(grid, painting), proj)
		assert_almost_eq(g.x, float(pile["pos"][0]), 0.01, item)
		assert_almost_eq(g.z, float(pile["pos"][1]), 0.01, item)
		assert_almost_eq(g.y, float(pile["y"]), 0.01, item)
