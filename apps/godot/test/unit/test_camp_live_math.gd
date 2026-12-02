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
