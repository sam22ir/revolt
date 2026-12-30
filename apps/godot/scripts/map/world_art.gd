class_name WorldArt
extends RefCounted
## The pictures of what stands on the world map (tools/blender/world_props.py): one atlas a land (LandLook), art/world/props.webp for the
## first, whose frames data/world-art.json lists by name. A name is a group and a number ("pines_2"); LandPlan asks for a group.

## As SpriteBatch takes it: {"texture", "size", "frames": [{x, y, w, h, ax, ay}]}.
var atlas := {}
## The land it is of (LandLook).
var land := LandLook.FIRST
## World px per picture px.
var scale := 0.5
## Group name to its frames' indices.
var groups := {}

static func load_art(land := LandLook.FIRST) -> WorldArt:
	var art := WorldArt.new()
	art.land = land
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LandLook.props_data(land)))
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
	art.atlas = {"texture": load(LandLook.dir(land) + "props.webp"), "size": Vector2(float(data["w"]), float(data["h"])), "frames": frames}
	return art

## The frame a prop of `group` takes for `pick` (0..1).
func frame_of(group: String, pick: float) -> int:
	var list: PackedInt32Array = groups[group]
	return list[mini(int(pick * list.size()), list.size() - 1)]
