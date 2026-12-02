extends GutTest
## The camp's figures (docs/camp-3d-plan.md, phase 3): every role has a model that was exported with the shared actions, unknown roles
## fall back to the infantryman, and a figure walks while it moves and stands still otherwise.

func test_every_role_has_an_exported_model() -> void:
	for role in FigureModel.ROLES:
		assert_true(FileAccess.file_exists(FigureModel.path_of(role)), role)

func test_an_unknown_role_is_an_infantryman() -> void:
	assert_eq(FigureModel.path_of("scout"), FigureModel.path_of(FigureModel.INFANTRY))
	assert_eq(FigureModel.path_of(""), FigureModel.path_of(FigureModel.INFANTRY))

func test_the_troop_people_are_roles() -> void:
	assert_true(FigureModel.ROLES.has("infantry"))
	assert_true(FigureModel.ROLES.has("sniper"))

func test_a_moving_figure_walks_and_a_still_one_idles() -> void:
	assert_eq(FigureModel.action_for(true), "walk")
	assert_eq(FigureModel.action_for(false), "idle")

func test_the_shared_actions_are_all_named() -> void:
	for action in ["idle", "walk", "run", "carry", "cheer", "attack", "fall"]:
		assert_true(FigureModel.has_action(action), action)
	assert_false(FigureModel.has_action("crouch"))

func test_the_fall_does_not_loop_and_the_others_do() -> void:
	assert_false(FigureModel.LOOPING.has("fall"))
	assert_false(FigureModel.LOOPING.has("attack"))
	assert_true(FigureModel.LOOPING.has("walk"))
