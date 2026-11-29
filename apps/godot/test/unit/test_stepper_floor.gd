extends GutTest
## Stepper: counts keep at least 1 by default; a donation's stepper may be set to 0 (set_floor(0)), so Give stays off until something is picked.

func test_a_count_stepper_keeps_at_least_one() -> void:
	var s: Stepper = add_child_autofree(Stepper.new())
	s.set_maximum(5)
	s.set_value(0.0)
	assert_eq(s.value, 1)

func test_a_donation_stepper_may_be_zero() -> void:
	var s: Stepper = add_child_autofree(Stepper.new())
	s.set_floor(0)
	s.set_maximum(5)
	s.set_value(0.0)
	assert_eq(s.value, 0, "nothing picked")
	s.set_value(3.0)
	assert_eq(s.value, 3)
	s.set_value(-2.0)
	assert_eq(s.value, 0, "a negative pick is nothing")
	s.set_value(99.0)
	assert_eq(s.value, 5, "bounded by the maximum")
