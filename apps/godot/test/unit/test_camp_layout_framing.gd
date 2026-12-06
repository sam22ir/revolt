extends GutTest
## Framing the 2D camp on a point (the guided opening pans to its loot and to the plot to build): the pure maths in CampLayout.

const VIEW := Vector2(720, 1290)
const TOP := 180.0
const NAV := 165.0

func _fit() -> Dictionary:
	return CampLayout.fit(VIEW, TOP, NAV, 1.0)

func test_a_point_is_centred_in_the_clear_part_of_the_view() -> void:
	var fit_ := _fit()
	var zoom := float(fit_["zoom"])
	# The camp is as wide as the view at its covering zoom, so x cannot move: the point is on the view's middle line already.
	var at := Vector2(VIEW.x * 0.5 / zoom, 600.0)
	var covered := NAV + 270.0
	var offset := CampLayout.offset_to_centre(PackedVector2Array([at]), fit_, VIEW, TOP, covered)
	var shown := offset + at * zoom
	var clear_middle_y := TOP + (VIEW.y - TOP - covered) * 0.5
	assert_almost_eq(shown.y, clear_middle_y, 0.5, "in the middle of what is left clear")
	assert_almost_eq(shown.x, VIEW.x * 0.5, 0.5)

func test_the_offset_never_leaves_the_camp() -> void:
	var fit_ := _fit()
	var top_left := CampLayout.offset_to_centre(PackedVector2Array([Vector2.ZERO]), fit_, VIEW, TOP, NAV)
	assert_eq(top_left, (fit_["high"] as Vector2), "a point at the camp's corner stops at the top left limit")
	var far := CampLayout.world() * 3.0
	var bottom_right := CampLayout.offset_to_centre(PackedVector2Array([far]), fit_, VIEW, TOP, NAV)
	assert_eq(bottom_right, (fit_["low"] as Vector2), "and one past the far corner at the bottom right limit")

func test_the_middle_of_several_points_is_what_is_centred() -> void:
	var fit_ := _fit()
	var a := Vector2(400.0, 900.0)
	var b := Vector2(700.0, 1100.0)
	var both := CampLayout.offset_to_centre(PackedVector2Array([a, b]), fit_, VIEW, TOP, NAV + 270.0)
	var mid := CampLayout.offset_to_centre(PackedVector2Array([(a + b) * 0.5]), fit_, VIEW, TOP, NAV + 270.0)
	assert_eq(both, mid)

func test_no_points_gives_no_offset() -> void:
	assert_eq(CampLayout.offset_to_centre(PackedVector2Array(), _fit(), VIEW, TOP, NAV), Vector2.INF)

func test_points_in_view_are_told_from_points_out_of_it() -> void:
	var fit_ := _fit()
	var zoom := float(fit_["zoom"])
	var offset: Vector2 = fit_["start"]
	var covered := NAV + 270.0
	var near_top := Vector2(360.0 / zoom, 60.0)
	assert_true(CampLayout.all_in_view(PackedVector2Array([near_top + Vector2(0, 300.0)]), offset, zoom, VIEW, TOP, covered, 40.0))
	assert_false(CampLayout.all_in_view(PackedVector2Array([Vector2(300.0, 5000.0)]), offset, zoom, VIEW, TOP, covered, 40.0), "far below the screen")
	assert_false(CampLayout.all_in_view(PackedVector2Array([near_top, Vector2(300.0, 5000.0)]), offset, zoom, VIEW, TOP, covered, 40.0), "one out is not all in")
