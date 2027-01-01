class_name BattlePlaces
extends RefCounted
## Where a fight is shown: seven painted grounds (art/battle), picked by what was fought and on what land, each with the lines the two sides
## hold, what they take cover behind, what can be blown open, where the winner's flag goes up and what is in the air. We fight up the
## picture, they down it. In units of the picture, 768 wide. Pure.

const DIR := "res://art/battle/%s.webp"
const WIDE := 768.0
const MID_X := 384.0
## How far from the middle a tall phone shows, and how much a line falls towards the right (the fronts lie square to the way they aim).
const REACH := 205.0
const TILT := 0.19

## `theirs`, `mid`, `ours`: how far down the picture their line, the line we move up to and our first line are. `cover`: what stands on
## each. `blast`: what gives way when it is won (none: nothing). `gate`: it is a gate, and how large its `hole` is. `flag`: the foot of the
## winner's flag. `air`: what drifts ("dust", "embers", "leaves", "sand"). `tint`: the light.
const PLACES := {
	"pass": {"file": "field", "high": 1336.0, "theirs": 606.0, "mid": 790.0, "ours": 944.0, "flag": Vector2(330, 540), "air": "dust",
		"cover": {"theirs": ["boulders_tan", "boulder_tan"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["boulders_tan", "boulder_tan"]}},
	"road": {"file": "road", "high": 1152.0, "theirs": 462.0, "mid": 670.0, "ours": 842.0, "blast": Vector2(590, 322), "flag": Vector2(330, 392), "air": "dust",
		"cover": {"theirs": ["crates", "boulder_tan"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["boulders_tan", "logs"]}},
	"post": {"file": "post", "high": 1152.0, "theirs": 470.0, "mid": 680.0, "ours": 850.0, "blast": Vector2(556, 300), "flag": Vector2(300, 400), "air": "dust",
		"cover": {"theirs": ["sandbags", "sandbags_short"], "mid": ["boulder_tan", "crates"], "ours": ["boulders_tan", "boulder_tan"]}},
	"fort": {"file": "fort", "high": 1152.0, "theirs": 500.0, "mid": 712.0, "ours": 880.0, "blast": Vector2(532, 294), "gate": true, "hole": 1.06, "flag": Vector2(300, 400), "air": "dust",
		"cover": {"theirs": ["sandbags", "sandbags_short"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["boulders_tan", "logs"]}},
	"fortress": {"file": "fortress", "high": 1152.0, "theirs": 560.0, "mid": 765.0, "ours": 935.0, "blast": Vector2(424, 368), "gate": true, "hole": 1.22, "flag": Vector2(270, 450), "air": "embers", "tint": Color(1.0, 0.86, 0.84),
		"cover": {"theirs": ["stakes", "sandbags_short"], "mid": ["boulder_dark", "boulders_dark"], "ours": ["boulders_dark", "boulder_dark"]}},
	"camp": {"file": "field", "high": 1336.0, "theirs": 606.0, "mid": 770.0, "ours": 940.0, "flag": Vector2(214, 990), "air": "dust", "home": true,
		"cover": {"theirs": ["boulders_tan", "boulder_tan"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["wall", "crates"]}},
	"forest": {"file": "forest", "high": 1152.0, "theirs": 436.0, "mid": 625.0, "ours": 790.0, "flag": Vector2(470, 352), "air": "leaves", "tint": Color(0.94, 1.0, 0.94),
		"cover": {"theirs": ["logs", "boulder_moss"], "mid": ["boulder_moss", "boulders_moss"], "ours": ["boulders_moss", "logs"]}},
	"desert": {"file": "desert", "high": 1152.0, "theirs": 470.0, "mid": 690.0, "ours": 870.0, "flag": Vector2(300, 380), "air": "sand", "tint": Color(1.0, 0.98, 0.93),
		"cover": {"theirs": ["boulders_red", "crates"], "mid": ["boulder_red", "boulders_red"], "ours": ["boulders_red", "boulder_red"]}},
}
## Past this share of the way to the lower corner of the map the land is dunes (GroundField's dry end).
const DUNES_FROM := 0.76

static func ids() -> Array:
	return PLACES.keys()

static func path(place: String) -> String:
	return DIR % String(PLACES[place]["file"])

static func world(place: String) -> Vector2:
	return Vector2(WIDE, float(PLACES[place]["high"]))

## A point on a line across the field, `u` from -1 (left) to 1.
static func on_line(y: float, u: float) -> Vector2:
	return Vector2(MID_X + u * REACH, y + u * REACH * TILT)

## How large things are there: nearer ones are larger.
static func depth(place: String, y: float) -> float:
	var ground: Dictionary = PLACES[place]
	return clampf(remap(y, float(ground["theirs"]), float(ground["ours"]), 0.9, 1.16), 0.74, 1.34)

## The ground of a report's fight. `land` is {terrain, down (0 at the sea to 1 at the far desert)}, or {} where the map is not known.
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
	return "desert" if float(land.get("down", 0.0)) >= DUNES_FROM else "pass"
