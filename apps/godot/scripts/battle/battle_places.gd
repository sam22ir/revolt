class_name BattlePlaces
extends RefCounted
## Where a fight is shown: eight battlegrounds picked by what was fought and on what land. Each is real land, sculpted, lit and drawn like the
## camp and the world map by tools/blender/battle_land.py, which also writes what the fight must know of it (data/battle-grounds.json): the
## lines the two sides hold, what they take cover behind, what can be blown open, where trees and grass stand, where the winner's flag goes
## up and what is in the air. We fight up the picture, they down it. In units of the picture, 768 wide. Pure.

const GROUNDS := "res://data/battle-grounds.json"
const DIR := "res://art/battle/ground/%s.webp"
const WIDE := 768.0
const MID_X := 384.0
## How far from the middle a tall phone shows, and how much a line falls towards the right (the fronts lie square to the way they aim).
const REACH := 205.0
const TILT := 0.22

static var _grounds: Dictionary = {}

## Every ground by its key (`key`): {high, theirs, mid, ours (how far down the picture their line, the line we move up to and our first line
## are), cover (what stands on each), blast (what gives way when it is won), gate (it is a gate), home (we hold it), flag (the foot of the
## winner's), after (the part of the picture that a blast changes), water, trees [[name, foot, size]], grass [[foot, which, size]], lights
## [[at, how far]], smokes [at], air ("dust", "embers", "leaves", "sand"), tint}.
static func grounds() -> Dictionary:
	if _grounds.is_empty():
		_grounds = JSON.parse_string(FileAccess.get_file_as_string(GROUNDS))
		for g: Dictionary in _grounds.values():
			for name: String in ["flag", "blast"]:
				if g.has(name):
					g[name] = Vector2(g[name][0], g[name][1])
			if g.has("after"):
				g["after"] = Rect2(g["after"][0], g["after"][1], g["after"][2], g["after"][3])
			if g.has("tint"):
				g["tint"] = Color(g["tint"][0], g["tint"][1], g["tint"][2])
			g["trees"] = (g["trees"] as Array).map(func(t: Array) -> Array: return [t[0], Vector2(t[1], t[2]), float(t[3])])
			g["grass"] = (g["grass"] as Array).map(func(t: Array) -> Array: return [Vector2(t[0], t[1]), int(t[2]), float(t[3])])
			g["lights"] = (g.get("lights", []) as Array).map(func(t: Array) -> Array: return [Vector2(t[0], t[1]), float(t[2])])
			g["smokes"] = (g.get("smokes", []) as Array).map(func(t: Array) -> Vector2: return Vector2(t[0], t[1]))
	return _grounds

## The kinds of ground there are, each of which has its name in the locales.
static func ids() -> Array:
	return grounds().keys().filter(func(k: String) -> bool: return not "_" in k)

## The ground of a place in a land: its own where that land has one (LandLook.IDS), else the first land's.
static func key(place: String, land := "") -> String:
	var own := "%s_%s" % [place, land]
	return own if grounds().has(own) else place

static func facts(ground: String) -> Dictionary:
	return grounds()[ground]

## The land's own trees and grass, for the pictures of a ground ("" the first land's).
static func land_of(ground: String) -> String:
	return ground.get_slice("_", 1) if "_" in ground else ""

## A ground's picture; `part`: "" the land, "_after" what a blast changes of it, "_water" where its water is.
static func path(ground: String, part := "") -> String:
	return DIR % (ground + part)

static func world(ground: String) -> Vector2:
	return Vector2(WIDE, float(facts(ground)["high"]))

## Past this share of the way to the lower corner of the map the land is dunes (GroundField's dry end).
const DUNES_FROM := 0.76

## A point on a line across the field, `u` from -1 (left) to 1.
static func on_line(y: float, u: float) -> Vector2:
	return Vector2(MID_X + u * REACH, y + u * REACH * TILT)

## How large things are there: nearer ones a little larger. The land is built to the size of the people on it, so no more than that.
static func depth(ground: String, y: float) -> float:
	var g := facts(ground)
	return clampf(remap(y, float(g["theirs"]), float(g["ours"]), 0.95, 1.08), 0.86, 1.16)

## The ground of a report's fight. `land` is {terrain, down (0 at the sea to 1 at the far desert)}, or {} where the map is not known;
## {land} is whose look the ground has (`key`).
static func of(report: Dictionary, land: Dictionary = {}) -> String:
	if report.get("sweep") is Dictionary or bool(report.get("atCamp", false)):
		return "camp"
	if report.get("raid") is Dictionary:
		return "pass"
	var target: Variant = report.get("target")
	match String(target.get("kind", "")) if target is Dictionary and target.get("kind") != null else "":
		"convoy":
			return "road"
		"outpost":
			return "post"
		"garrison":
			return "fort"
		"fortified_line":
			return "fortress"
	if String(land.get("terrain", "")) == "forest":
		return "forest"
	return "desert" if float(land.get("down", 0.0)) >= DUNES_FROM and String(land.get("land", LandLook.FIRST)) == LandLook.FIRST else "pass"
