class_name CampLiveModel
extends RefCounted
## Which live 3D model shows a camp building at its level (docs/camp-3d-plan.md, phase 2a). Pure: the look comes from CampArt, the
## same level-to-look mapping the 2D camp uses, and the unbuilt picture from CampLayout. The files are the ones
## tools/blender/camp_live_export.py writes under art/camp_live/.

const ROOT := "camp_live/"

## The model a building shows at `level`: the house for the HQ before it is built, an empty plot for any other building at
## level 0, and its look's model from level 1 up.
static func building_model(id: String, level: int) -> String:
	if level < 1:
		return ROOT + ("house/hq" if CampLayout.unbuilt_picture(id) == "house" else "plots/" + id)
	return "%sbuildings/%s_%d" % [ROOT, id, CampArt.look_for(level)]

## The scaffold that stands round a building being upgraded (phase 4): the one built for the look it shows now, or for the first look
## while it is still a plot (or the HQ's house), since that first build raises the first look.
static func scaffold_model(id: String, level: int) -> String:
	return "%sscaffolds/%s_%d" % [ROOT, id, CampArt.look_for(level) if level >= 1 else 1]

## The model's file, as the scene loads it.
static func path(model: String) -> String:
	return "res://art/" + model + ".glb"

## Every scaffold a building can need, at every look: what camp_scaffold_export.py must have written.
static func all_scaffold_models() -> Array[String]:
	var out: Array[String] = []
	for id in CampLayout.BUILDINGS:
		for look in range(1, 5):
			out.append("%sscaffolds/%s_%d" % [ROOT, id, look])
	return out

## Every model a building can show, at every look: what the export must have written.
static func all_building_models() -> Array[String]:
	var out: Array[String] = []
	for id in CampLayout.BUILDINGS:
		out.append(ROOT + "plots/" + id)
		for look in range(1, 5):
			out.append("%sbuildings/%s_%d" % [ROOT, id, look])
	out.append(ROOT + "house/hq")
	return out
