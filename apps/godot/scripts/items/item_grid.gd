class_name ItemGrid
extends HFlowContainer
## The speed-ups in the bag as tiles that can be tapped, by kind and then by length.

signal tapped(id: String)

func _init(bag: Dictionary) -> void:
	add_theme_constant_override("h_separation", roundi(HudTheme.px(11)))
	add_theme_constant_override("v_separation", roundi(HudTheme.px(12)))
	for id: String in ItemModel.ids():
		if int(bag.get(id, 0)) <= 0:
			continue
		var tile := ItemTile.new(id, int(bag[id]), 62.0, true)
		tile.tapped.connect(func(item: String) -> void: tapped.emit(item))
		add_child(tile)
