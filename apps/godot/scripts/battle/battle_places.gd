class_name BattlePlaces
extends RefCounted
## Where a fight is shown: eight painted grounds (art/battle), picked by what was fought and on what land, each with the ground the two sides
## stand on, what can be blown open, where the winner's flag goes up and what is in the air. In units of the picture, 768 wide. Pure.

const DIR := "res://art/battle/%s.webp"
const WIDE := 768.0

## `y`: the ground from the back row to the front. `look`: the middle of the view. `zoom`: how close. `blast`: what gives way when it is won
## (none: nothing). `gate`: it is a gate, and how large its `hole` is. `flag`: the foot of the winner's flag. `air`: what drifts ("dust", "embers", "leaves", "sand"). `tint`: the light.
const PLACES := {
	"pass": {"file": "field", "high": 1336.0, "y": Vector2(690, 1000), "look": Vector2(384, 815), "zoom": 1.36, "flag": Vector2(400, 610), "air": "dust"},
	"road": {"file": "road", "high": 1152.0, "y": Vector2(475, 815), "look": Vector2(384, 590), "zoom": 1.16, "blast": Vector2(660, 330), "flag": Vector2(400, 372), "air": "dust"},
	"post": {"file": "post", "high": 1152.0, "y": Vector2(480, 825), "look": Vector2(384, 590), "zoom": 1.16, "blast": Vector2(556, 300), "flag": Vector2(440, 372), "air": "dust"},
	"fort": {"file": "fort", "high": 1152.0, "y": Vector2(480, 830), "look": Vector2(396, 590), "zoom": 1.14, "blast": Vector2(532, 294), "gate": true, "hole": 1.06, "flag": Vector2(330, 372), "air": "dust"},
	"fortress": {"file": "fortress", "high": 1152.0, "y": Vector2(500, 860), "look": Vector2(396, 600), "zoom": 1.12, "blast": Vector2(424, 368), "gate": true, "hole": 1.22, "flag": Vector2(296, 420), "air": "embers", "tint": Color(1.0, 0.86, 0.84)},
	"camp": {"file": "camp", "high": 1152.0, "y": Vector2(470, 830), "look": Vector2(384, 590), "zoom": 1.14, "flag": Vector2(232, 372), "air": "dust"},
	"forest": {"file": "forest", "high": 1152.0, "y": Vector2(450, 780), "look": Vector2(384, 575), "zoom": 1.16, "flag": Vector2(400, 372), "air": "leaves", "tint": Color(0.94, 1.0, 0.94)},
	"desert": {"file": "desert", "high": 1152.0, "y": Vector2(450, 860), "look": Vector2(384, 590), "zoom": 1.14, "flag": Vector2(300, 372), "air": "sand", "tint": Color(1.0, 0.98, 0.93)},
}
## Past this share of the way to the lower corner of the map the land is dunes (GroundField's dry end).
const DUNES_FROM := 0.76

static func ids() -> Array:
	return PLACES.keys()

static func path(place: String) -> String:
	return DIR % String(PLACES[place]["file"])

static func world(place: String) -> Vector2:
	return Vector2(WIDE, float(PLACES[place]["high"]))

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
