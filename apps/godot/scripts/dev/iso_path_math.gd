class_name IsoPathMath
extends RefCounted
## Walking on a round path, as pure functions of the time: the isometric test's soldiers use them. Ground points are Vector2 (x, z).

## The angle on the loop after `time` seconds from `phase`, at `speed` metres a second along a circle of `radius`.
static func angle_at(phase: float, speed: float, radius: float, time: float, clockwise: bool) -> float:
	if radius <= 0.0:
		return phase
	var sign := -1.0 if clockwise else 1.0
	return phase + sign * speed * time / radius

## The ground point on the circle at `angle` (radians, from +x towards +z).
static func point_on_loop(centre: Vector2, radius: float, angle: float) -> Vector2:
	return centre + Vector2(cos(angle), sin(angle)) * radius

## The direction of travel at `angle`, unit length.
static func heading(angle: float, clockwise: bool) -> Vector2:
	var sign := -1.0 if clockwise else 1.0
	return Vector2(-sin(angle), cos(angle)) * sign

## The Node3D yaw (about Y) that turns its forward (-Z) to face `direction` on the ground.
static func yaw_for_direction(direction: Vector2) -> float:
	return atan2(-direction.x, -direction.y)
