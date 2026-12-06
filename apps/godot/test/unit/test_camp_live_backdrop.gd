extends GutTest
## The live camp's sky and mountains (tools/iso/make_backdrop.py): the picture exists and is a tall one, because the view scales it to
## cover a portrait phone screen and crops the sides.

func test_the_backdrop_picture_loads_and_is_taller_than_wide() -> void:
	var tex := load(CampLiveView.BACKDROP) as Texture2D
	assert_not_null(tex, "the backdrop is imported")
	if tex == null:
		return
	assert_gt(tex.get_height(), tex.get_width())
	assert_gte(tex.get_width(), 512)

func test_the_backdrop_layer_sits_behind_the_game_layers() -> void:
	assert_lt(CampLiveView.BACKDROP_LAYER, 0, "layers above 0 and the default 0 are the game's, drawn over the 3D scene")
