extends "res://scripts/dev/iso_test.gd"
## The real camp as live 3D in the dev scene (docs/camp-3d-plan.md, phase 2a): the terrain, every building at its look, the plots,
## the HQ house and the camp's props, placed from data/camp_live_layout.json (written by tools/blender/camp_live_export.py). The
## base state is fake (DEV_LEVELS) to show looks 1 to 4, unbuilt plots and the house. Reached with `?scene=iso_test` like the
## stress scene. Dev only: nothing here is user-facing text.

const CAMP_LAYOUT := "res://data/camp_live_layout.json"
const DEV_LEVELS := {"hq": 0, "barracks": 1, "armory": 3, "academy": 6, "hero_hall": 9, "treasury": 0, "farm": 9, "watchtower": 0, "infirmary": 0}
const CAMP_MAX_SIZE := 130.0
const VIEW_AT := Vector3(-15.0, 0.0, -10.0)  # the camera opens over the barracks yard, between the barracks and the armory

func _ready() -> void:
	super._ready()
	_target = VIEW_AT
	_place_camera()

## The whole camp is about 120 m high on the ground, so this view zooms out past the stress scene's limit.
func _max_size() -> float:
	return CAMP_MAX_SIZE

func _read_layout() -> Dictionary:
	var camp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMP_LAYOUT))
	var objects: Array = []
	for t in camp["terrain"]:
		objects.append({"id": String(t["model"]).get_file(), "model": t["model"], "pos": t["pos"], "y": t["y"], "rot": 0.0})
	for id in camp["buildings"]:
		var level := int(DEV_LEVELS.get(id, 1))
		var model := CampLiveModel.building_model(id, level)
		var spot: Dictionary = camp["house"] if model == CampLiveModel.ROOT + "house/hq" else (camp["plots"][id] if level < 1 else camp["buildings"][id])
		objects.append({"id": id, "model": model, "pos": spot["pos"], "y": spot["y"], "rot": 0.0})
	for kind in camp["props"]:
		for item in camp["props"][kind]:
			objects.append({"model": CampLiveModel.ROOT + "props/" + kind, "pos": item["pos"], "y": item["y"], "rot": item["rot"], "scale": item["scale"]})
	return {"objects": objects, "loops": camp["loops"]}

func _model_path(model: String) -> String:
	if model.begins_with(CampLiveModel.ROOT):
		return CampLiveModel.path(model)
	return super._model_path(model)

func _is_multi(model: String) -> bool:
	return model.begins_with(CampLiveModel.ROOT + "props/") or super._is_multi(model)

func _is_earth(model: String) -> bool:
	return model.begins_with(CampLiveModel.ROOT + "terrain/") or super._is_earth(model)
