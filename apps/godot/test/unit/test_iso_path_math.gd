extends GutTest

const CENTRE := Vector2(2, -3)

func test_angle_advances_with_time_and_speed() -> void:
	# Speed 2 m/s on radius 2 m turns one radian a second.
	assert_almost_eq(IsoPathMath.angle_at(0.0, 2.0, 2.0, 1.0, false), 1.0, 0.0001)
	assert_almost_eq(IsoPathMath.angle_at(0.5, 2.0, 2.0, 1.0, false), 1.5, 0.0001)

func test_clockwise_turns_the_other_way() -> void:
	assert_almost_eq(IsoPathMath.angle_at(0.0, 2.0, 2.0, 1.0, true), -1.0, 0.0001)

func test_zero_radius_stays_on_phase() -> void:
	assert_eq(IsoPathMath.angle_at(0.7, 2.0, 0.0, 9.0, false), 0.7)

func test_points_stay_on_the_circle() -> void:
	for i in range(12):
		var a := TAU * i / 12.0
		var p := IsoPathMath.point_on_loop(CENTRE, 7.0, a)
		assert_almost_eq(p.distance_to(CENTRE), 7.0, 0.0001)

func test_heading_is_unit_and_tangent() -> void:
	for i in range(12):
		var a := TAU * i / 12.0
		var h := IsoPathMath.heading(a, false)
		assert_almost_eq(h.length(), 1.0, 0.0001)
		# Tangent: perpendicular to the radius.
		var radius_dir := (IsoPathMath.point_on_loop(CENTRE, 1.0, a) - CENTRE).normalized()
		assert_almost_eq(h.dot(radius_dir), 0.0, 0.0001)

func test_heading_flips_for_clockwise() -> void:
	var a := 0.4
	assert_almost_eq(IsoPathMath.heading(a, true).dot(IsoPathMath.heading(a, false)), -1.0, 0.0001)

func test_yaw_turns_forward_to_the_direction() -> void:
	# Godot's forward is -Z; a Y rotation by yaw maps it to (-sin yaw, 0, -cos yaw).
	for i in range(8):
		var dir := Vector2.from_angle(TAU * i / 8.0)
		var yaw := IsoPathMath.yaw_for_direction(dir)
		var forward := Vector2(-sin(yaw), -cos(yaw))
		assert_almost_eq(forward.x, dir.x, 0.0001)
		assert_almost_eq(forward.y, dir.y, 0.0001)
