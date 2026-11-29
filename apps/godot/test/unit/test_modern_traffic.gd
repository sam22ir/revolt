extends GutTest
## The modern town's traffic (ModernTraffic): the vehicles follow what the player owns, stay on their routes, face the way they go
## and are a pure function of the time.

const T0 := 1_793_800_000_000

func before_each() -> void:
	CampArt.use_era("modern")

func after_each() -> void:
	CampArt.use_era("liberation")

func test_a_flatbed_is_always_there() -> void:
	assert_eq(ModernTraffic.fleet({}), ["flatbed"])

func test_the_fleet_follows_what_is_owned() -> void:
	assert_eq(ModernTraffic.fleet({"tank": 1}).count("tank"), 1)
	assert_eq(ModernTraffic.fleet({"tank": 60}).count("tank"), 2)
	assert_eq(ModernTraffic.fleet({"tank": 500}).count("tank"), 3)
	assert_eq(ModernTraffic.fleet({"truck": 1}).count("truck"), 1)
	assert_eq(ModernTraffic.fleet({"truck": 60}).count("hauler"), 1)
	assert_eq(ModernTraffic.fleet({"infantry": 900, "sniper": 90}), ["flatbed"], "foot troops do not drive")

func test_the_fleet_is_capped() -> void:
	assert_eq(ModernTraffic.fleet({"tank": 999, "truck": 999}).size(), ModernTraffic.MAX_VEHICLES)

func test_every_route_goes_down_the_screen_inside_the_town() -> void:
	var world := Rect2(Vector2.ZERO, CampLayout.WORLD_MODERN)
	for id: String in ModernTraffic.ROUTES:
		var route: Array = ModernTraffic.ROUTES[id]
		for i in route.size():
			assert_true(world.has_point(route[i]), "%s %d" % [id, i])
			if i > 0:
				assert_gt((route[i] as Vector2).y, (route[i - 1] as Vector2).y, "%s %d goes down" % [id, i])
	for id: String in ModernTraffic.ROUTE_ORDER:
		assert_true(ModernTraffic.ROUTES.has(id), id)

func test_pose_follows_the_route_and_faces_the_way_it_goes() -> void:
	var route := [Vector2(0, 0), Vector2(100, 50), Vector2(50, 100)]
	var start := ModernTraffic.pose(route, 0.0)
	assert_eq(start["at"], Vector2(0, 0))
	assert_false(start["flip"], "down and right")
	var later := ModernTraffic.pose(route, ModernTraffic.length(route) - 1.0)
	assert_true(later["flip"], "down and left")
	assert_eq(ModernTraffic.pose(route, -50.0)["at"], Vector2(0, 0))
	assert_eq(ModernTraffic.pose(route, 9999.0)["at"], Vector2(50, 100))

func test_a_nearly_straight_step_keeps_the_facing() -> void:
	var route := [Vector2(0, 0), Vector2(-50, 50), Vector2(-52, 100)]
	assert_true(ModernTraffic.pose(route, ModernTraffic.length(route) - 5.0)["flip"])

func test_vehicles_fade_at_the_ends() -> void:
	assert_eq(ModernTraffic.alpha(0.0, 300.0), 0.0)
	assert_eq(ModernTraffic.alpha(150.0, 300.0), 1.0)
	assert_eq(ModernTraffic.alpha(300.0, 300.0), 0.0)
	assert_between(ModernTraffic.alpha(15.0, 300.0), 0.4, 0.6)

func test_the_same_time_gives_the_same_picture() -> void:
	var summary := {"troops": {"tank": 60, "truck": 250}}
	assert_eq(ModernTraffic.figures(T0 + 12000, summary), ModernTraffic.figures(T0 + 12000, summary))

func test_vehicles_move_and_a_clock_stepping_back_only_moves_them_back() -> void:
	var summary := {}
	var seen := false
	for s in range(0, 120, 3):
		var now := ModernTraffic.figures(T0 + s * 1000, summary)
		var then := ModernTraffic.figures(T0 + (s + 1) * 1000, summary)
		if now.size() == 1 and then.size() == 1:
			seen = true
			assert_gt((then[0]["at"] as Vector2).y, (now[0]["at"] as Vector2).y)
	assert_true(seen)
	assert_eq(ModernTraffic.figures(T0 - 5000, summary), ModernTraffic.figures(T0 - 5000, summary))

func test_everyone_is_on_their_route_and_visible() -> void:
	var summary := {"troops": {"tank": 500, "truck": 500}}
	for s in range(0, 300, 7):
		for f: Dictionary in ModernTraffic.figures(T0 + s * 1000, summary):
			assert_between(float(f["alpha"]), 0.0, 1.0)
			assert_true(Rect2(Vector2.ZERO, CampLayout.WORLD_MODERN).has_point(f["at"]))
			assert_true(ModernTraffic.KINDS.has(f["kind"]))

func test_every_kind_has_a_picture_and_a_rect_around_its_feet() -> void:
	for kind in ModernTraffic.KINDS:
		assert_not_null(ModernTraffic.picture(kind), kind)
		var at := Vector2(100, 100)
		for flip in [false, true]:
			var r := ModernTraffic.rect(kind, at, flip).abs()
			assert_true(r.has_point(at), kind)
			assert_lt(r.size.x, 80.0, "a vehicle is not bigger than a building")

func test_the_summary_carries_the_troops() -> void:
	var summary := CampSummary.build({"hq": 1}, null, {"troops": {"tank": 3.0}}, {})
	assert_eq(summary["troops"], {"tank": 3})

func test_the_liberation_camp_has_no_vehicles() -> void:
	CampArt.use_era("liberation")
	for f: Dictionary in CampLife.figures(T0, {"troops": {"tank": 500}}):
		assert_false(f.get("vehicle", false))
