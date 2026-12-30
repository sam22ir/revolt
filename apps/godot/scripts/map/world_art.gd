class_name WorldArt
extends RefCounted
## The pictures of what stands on the world map (tools/blender/world_props.py): one atlas of all lands, art/world/props.webp, whose frames
## data/world-art.json lists by land and name (tools/pack_lands.py). A name is a group and a number ("vietnam/pines_2"); LandPlan asks for a
## group, and gets the land's own picture of it.

## As SpriteBatch takes it: {"texture", "size", "frames": [{x, y, w, h, ax, ay}]}.
var atlas := {}
## World px per picture px.
var scale := 0.5
## "<land>/<group>" to its frames' indices.
var groups := {}

static func load_art() -> WorldArt:
	var art := WorldArt.new()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world-art.json"))
	var frames: Array = []
	var names: Array = (data["frames"] as Dictionary).keys()
	names.sort()
	for n: String in names:
		var group := n.left(n.rfind("_"))
		if not art.groups.has(group):
			art.groups[group] = PackedInt32Array()
		var list: PackedInt32Array = art.groups[group]
		list.append(frames.size())
		art.groups[group] = list
		frames.append(data["frames"][n])
	art.scale = 1.0 / float(data["px"])
	art.atlas = {"texture": load("res://art/world/props.webp"), "size": Vector2(float(data["w"]), float(data["h"])), "frames": frames}
	return art

## The frames of `group` as `land` has it, or as the first land does.
func frames_of(group: String, land := LandLook.FIRST) -> PackedInt32Array:
	return groups.get(land + "/" + group, groups.get(LandLook.FIRST + "/" + group, PackedInt32Array()))

## The frame a prop of `group` takes for `pick` (0..1).
func frame_of(group: String, pick: float, land := LandLook.FIRST) -> int:
	var list := frames_of(group, land)
	return list[mini(int(pick * list.size()), list.size() - 1)]
