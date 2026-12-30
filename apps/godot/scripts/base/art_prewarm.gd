class_name ArtPrewarm
extends RefCounted
## Starts loading the camp's pictures on worker threads while the session request is still on the wire, so the later blocking
## load() calls in CampArt and CampLife find them already in the resource cache.

const DIRS: Array[String] = ["ground", "buildings", "cards", "still"]

static func start() -> void:
	for dir in DIRS:
		var path := "%s%s/" % [CampArt.dir(LandLook.FIRST if dir == "still" else CampArt.stands_in if dir == "ground" else CampArt.home), dir]
		for file in ResourceLoader.list_directory(path):
			if file.ends_with(".webp"):
				ResourceLoader.load_threaded_request(path + file)
	for path in FigureLibrary.sheet_paths():
		ResourceLoader.load_threaded_request(path)
