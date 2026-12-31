class_name CampPlaces
extends RefCounted
## Where everything stands and walks in a camp that is not a building: each land has its own ground (tools/blender/camp_valley.py and the
## camp_plan_*.py), so each has its own table here. World units, on open ground, clear of every building's outline and name plate
## (test_one_world.gd and test_camp_life.gd check it). CampArt.use_land picks the table; everything else reads it through these.

const FIRST := {
	"order": ["hq", "watchtower", "barracks", "armory", "academy", "hero_hall", "treasury", "farm", "infirmary"],
	"routes": {
		"road": [Vector2(768, 544), Vector2(700, 577), Vector2(600, 629), Vector2(540, 655), Vector2(500, 680), Vector2(400, 726), Vector2(305, 772), Vector2(235, 813), Vector2(200, 862), Vector2(231, 914), Vector2(280, 955), Vector2(335, 986), Vector2(362, 1000)],
		"yard": [Vector2(396, 470), Vector2(400, 520), Vector2(325, 578), Vector2(215, 545)],
		"cave": [Vector2(380, 438), Vector2(396, 462), Vector2(405, 505), Vector2(385, 565)],
	},
	"standing": [
		{"kind": "guard", "at": Vector2(199, 238), "dir": 6},
		{"kind": "guard", "at": Vector2(668, 290), "dir": 5},
		{"kind": "farmer", "at": Vector2(600, 1112), "dir": 1},
		{"kind": "fisher", "at": Vector2(458, 1174), "dir": 0},
	],
	"piles": {"food": Vector2(505, 1070), "materiel": Vector2(686, 497), "funds": Vector2(700, 905)},
	"tents": [
		{"hq": 2, "at": Vector2(110, 910)},
		{"hq": 4, "at": Vector2(290, 1302)},
		{"hq": 6, "at": Vector2(165, 1265)},
		{"hq": 8, "at": Vector2(600, 290)},
	],
	"drill": [Vector2(330, 575), Vector2(362, 583), Vector2(394, 591)],
	"wounded": [Vector2(396, 1144), Vector2(420, 1138), Vector2(440, 1126)],
	"way_out": [Vector2(200, 862), Vector2(235, 813), Vector2(305, 772), Vector2(400, 726), Vector2(500, 680), Vector2(540, 655), Vector2(600, 629), Vector2(700, 577), Vector2(768, 544)],
	"meeting": [Vector2(384, 440), Vector2(398, 470), Vector2(420, 520)],
	"run": [Vector2(768, 544), Vector2(700, 577), Vector2(600, 629), Vector2(540, 655), Vector2(500, 680), Vector2(400, 726), Vector2(305, 772), Vector2(235, 813), Vector2(200, 862)],
	"water_way": [Vector2(262, 1066), Vector2(272, 1040), Vector2(304, 1014), Vector2(330, 1004), Vector2(350, 1000), Vector2(335, 986), Vector2(280, 955), Vector2(231, 914), Vector2(196, 872)],
	"child_way": [Vector2(36, 842), Vector2(96, 836), Vector2(172, 852)],
	"child_two": [Vector2(24, 818), Vector2(74, 824), Vector2(150, 846), Vector2(200, 880)],
	"tea": [Vector2(570, 1096), Vector2(612, 1060)],
	"welcome": [Vector2(158, 842), Vector2(146, 862), Vector2(170, 884), Vector2(178, 836), Vector2(262, 834)],
	"line": [Vector2(300, 566), Vector2(330, 575), Vector2(362, 583), Vector2(394, 591), Vector2(426, 599)],
	"lanterns": [Vector2(286, 216), Vector2(426, 207), Vector2(156, 201), Vector2(571, 253), Vector2(326, 456), Vector2(456, 481), Vector2(171, 486), Vector2(379, 397), Vector2(266, 817), Vector2(456, 718), Vector2(671, 586), Vector2(126, 691), Vector2(416, 1011), Vector2(536, 1046), Vector2(706, 1011)],
	"water": [Vector2(505, 420), Vector2(545, 590), Vector2(490, 800), Vector2(430, 930), Vector2(485, 1120)],
	"fire": Vector2(580, 1070),
	"yamina": Vector2(538, 1090),
	"zohra": Vector2(350, 1132),
	"salah": Vector2(80, 876),
	"kaddour": Vector2(424, 480),
	"kaddour_night": Vector2(600, 1098),
	"letter": Vector2(340, 756),
}

## The river camp: the road crosses the bamboo bridge to the hall inside the bend.
const RIVER := {
	"order": ["hq", "academy", "watchtower", "armory", "barracks", "treasury", "hero_hall", "infirmary", "farm"],
	"routes": {
		"road": [Vector2(768, 590), Vector2(700, 608), Vector2(635, 641), Vector2(545, 648), Vector2(460, 618), Vector2(390, 611), Vector2(345, 636), Vector2(328, 665), Vector2(325, 714), Vector2(310, 740), Vector2(295, 797), Vector2(298, 860), Vector2(322, 905), Vector2(344, 938), Vector2(368, 968), Vector2(400, 1004), Vector2(446, 1026), Vector2(505, 1034)],
		"yard": [Vector2(395, 514), Vector2(392, 560), Vector2(400, 600), Vector2(470, 606)],
		"cave": [Vector2(85, 676), Vector2(150, 668), Vector2(240, 672), Vector2(320, 668)],
	},
	"standing": [
		{"kind": "guard", "at": Vector2(440, 292), "dir": 6},
		{"kind": "guard", "at": Vector2(192, 290), "dir": 5},
		{"kind": "farmer", "at": Vector2(500, 1140), "dir": 1},
		{"kind": "fisher", "at": Vector2(160, 874), "dir": 4},
		{"kind": "buffalo", "at": Vector2(652, 692), "dir": 5},
		{"kind": "buffalo", "at": Vector2(676, 1262), "dir": 5},
	],
	"piles": {"food": Vector2(552, 1148), "materiel": Vector2(732, 578), "funds": Vector2(610, 925)},
	"tents": [
		{"hq": 2, "at": Vector2(398, 1122)},
		{"hq": 4, "at": Vector2(585, 622)},
		{"hq": 6, "at": Vector2(215, 700)},
		{"hq": 8, "at": Vector2(560, 700)},
	],
	"drill": [Vector2(250, 634), Vector2(282, 638), Vector2(314, 643)],
	"wounded": [Vector2(384, 1060), Vector2(408, 1066), Vector2(362, 1072)],
	"way_out": [Vector2(446, 1026), Vector2(400, 1004), Vector2(368, 968), Vector2(344, 938), Vector2(322, 905), Vector2(298, 860), Vector2(295, 797), Vector2(310, 740), Vector2(325, 714), Vector2(328, 665), Vector2(345, 636), Vector2(390, 611), Vector2(460, 618), Vector2(545, 648), Vector2(635, 641), Vector2(700, 608), Vector2(768, 590)],
	"meeting": [Vector2(88, 668), Vector2(180, 662), Vector2(300, 655)],
	"run": [Vector2(768, 590), Vector2(700, 608), Vector2(635, 641), Vector2(545, 648), Vector2(460, 618), Vector2(390, 611), Vector2(345, 636), Vector2(328, 665), Vector2(325, 714), Vector2(310, 740), Vector2(295, 797), Vector2(298, 860), Vector2(322, 905), Vector2(344, 938), Vector2(368, 968), Vector2(400, 1004), Vector2(446, 1026)],
	"water_way": [Vector2(250, 880), Vector2(290, 872), Vector2(300, 900), Vector2(330, 925), Vector2(350, 946), Vector2(372, 974), Vector2(420, 1030)],
	"child_way": [Vector2(300, 700), Vector2(420, 696), Vector2(520, 700)],
	"child_two": [Vector2(310, 835), Vector2(275, 850), Vector2(285, 895), Vector2(292, 906)],
	"tea": [Vector2(518, 1010), Vector2(552, 962)],
	"welcome": [Vector2(396, 980), Vector2(388, 1036), Vector2(412, 1046), Vector2(504, 1042), Vector2(490, 1022)],
	"line": [Vector2(396, 655), Vector2(424, 650), Vector2(452, 648), Vector2(480, 652), Vector2(508, 657)],
	"lanterns": [Vector2(486, 279), Vector2(621, 279), Vector2(340, 270), Vector2(176, 271), Vector2(366, 521), Vector2(566, 546), Vector2(171, 601), Vector2(741, 566), Vector2(306, 631), Vector2(286, 806), Vector2(326, 921), Vector2(546, 971), Vector2(746, 881), Vector2(536, 1126), Vector2(386, 1036)],
	"water": [Vector2(470, 755), Vector2(160, 800), Vector2(130, 900), Vector2(200, 1080), Vector2(400, 1200), Vector2(480, 1330)],
	"fire": Vector2(535, 990),
	"yamina": Vector2(556, 966),
	"zohra": Vector2(352, 1046),
	"salah": Vector2(270, 912),
	"kaddour": Vector2(120, 660),
	"kaddour_night": Vector2(520, 1016),
	"letter": Vector2(352, 628),
}

## The cove camp: the road follows the street and goes down between the palms to the hall and the beach.
const COVE := {
	"order": ["hq", "farm", "academy", "barracks", "armory", "watchtower", "treasury", "hero_hall", "infirmary"],
	"routes": {
		"road": [Vector2(768, 634), Vector2(700, 653), Vector2(630, 678), Vector2(540, 688), Vector2(430, 678), Vector2(404, 684), Vector2(403, 720), Vector2(403, 776), Vector2(403, 850), Vector2(400, 930), Vector2(345, 1006), Vector2(270, 1022)],
		"yard": [Vector2(40, 686), Vector2(140, 683), Vector2(220, 673), Vector2(320, 668)],
		"cave": [Vector2(235, 294), Vector2(300, 292), Vector2(358, 305), Vector2(386, 340), Vector2(376, 385), Vector2(338, 423), Vector2(303, 460), Vector2(291, 500), Vector2(292, 540), Vector2(292, 600), Vector2(312, 660)],
	},
	"standing": [
		{"kind": "guard", "at": Vector2(330, 285), "dir": 5},
		{"kind": "guard", "at": Vector2(660, 850), "dir": 6},
		{"kind": "farmer", "at": Vector2(500, 462), "dir": 1},
		{"kind": "fisher", "at": Vector2(416, 1252), "dir": 4},
		{"kind": "zebu", "at": Vector2(204, 424), "dir": 5},
		{"kind": "zebu", "at": Vector2(146, 392), "dir": 3},
	],
	"piles": {"food": Vector2(594, 466), "materiel": Vector2(652, 650), "funds": Vector2(552, 875)},
	"tents": [
		{"hq": 2, "at": Vector2(92, 466)},
		{"hq": 4, "at": Vector2(356, 464)},
		{"hq": 6, "at": Vector2(385, 1078)},
		{"hq": 8, "at": Vector2(28, 262)},
	],
	"drill": [Vector2(236, 655), Vector2(264, 650), Vector2(292, 646)],
	"wounded": [Vector2(420, 1012), Vector2(408, 1000), Vector2(452, 1036)],
	"way_out": [Vector2(270, 1022), Vector2(345, 1006), Vector2(400, 930), Vector2(403, 850), Vector2(403, 776), Vector2(403, 720), Vector2(404, 684), Vector2(430, 678), Vector2(540, 688), Vector2(630, 678), Vector2(700, 653), Vector2(768, 634)],
	"meeting": [Vector2(448, 650), Vector2(430, 690), Vector2(404, 704)],
	"run": [Vector2(768, 634), Vector2(700, 653), Vector2(630, 678), Vector2(540, 688), Vector2(430, 678), Vector2(404, 684), Vector2(403, 720), Vector2(403, 776), Vector2(403, 850), Vector2(400, 930), Vector2(345, 1006), Vector2(270, 1022)],
	"water_way": [Vector2(456, 640), Vector2(440, 676), Vector2(403, 690), Vector2(403, 776), Vector2(403, 850), Vector2(398, 930), Vector2(340, 1010)],
	"child_way": [Vector2(230, 1085), Vector2(330, 1100), Vector2(400, 1098)],
	"child_two": [Vector2(420, 1095), Vector2(500, 1070), Vector2(540, 1030)],
	"tea": [Vector2(305, 1060), Vector2(356, 1036)],
	"welcome": [Vector2(364, 954), Vector2(350, 972), Vector2(336, 990), Vector2(416, 905), Vector2(310, 1026)],
	"line": [Vector2(170, 702), Vector2(200, 702), Vector2(230, 700), Vector2(260, 699), Vector2(290, 697)],
	"lanterns": [Vector2(176, 286), Vector2(316, 279), Vector2(66, 276), Vector2(546, 461), Vector2(716, 446), Vector2(121, 646), Vector2(286, 631), Vector2(436, 636), Vector2(611, 646), Vector2(736, 606), Vector2(391, 791), Vector2(366, 961), Vector2(536, 841), Vector2(156, 976), Vector2(436, 1011), Vector2(651, 811)],
	"water": [Vector2(100, 1180), Vector2(280, 1230), Vector2(460, 1230), Vector2(640, 1080), Vector2(720, 1000)],
	"fire": Vector2(330, 1048),
	"yamina": Vector2(300, 1040),
	"zohra": Vector2(568, 992),
	"salah": Vector2(314, 1108),
	"kaddour": Vector2(448, 650),
	"kaddour_night": Vector2(345, 1072),
	"letter": Vector2(340, 680),
}

const LANDS := {"algeria": FIRST, "vietnam": RIVER, "island": COVE}

static var _now: Dictionary = FIRST
## The lists already handed out, typed: they are asked for on every frame.
static var _lists := {}

static func use_land(land: String) -> void:
	_now = LANDS.get(land, FIRST)
	_lists = {}

## The buildings, farthest first, so the nearer one is drawn over it.
static func order() -> Array[String]:
	var out: Array[String] = []
	out.assign(_now["order"])
	return out

## A way people walk ("road", "yard" or "cave").
static func route(name: String) -> Array[Vector2]:
	return _points("way:" + name, _now["routes"][name])

static func routes() -> Array:
	return (_now["routes"] as Dictionary).keys()

## Those who only stand, facing a direction (CampLife.WAYS).
static func standing() -> Array:
	return _now["standing"]

## Where a full or nearly full producer piles its stock, by resource.
static func piles() -> Dictionary:
	return _now["piles"]

## Tents go up as the HQ grows, one at each level here, with someone sitting by each.
static func tents() -> Array:
	return _now["tents"]

## A list of places: "drill", "wounded", "way_out" (from the hall to where the road leaves the picture), "meeting" (where Kaddour comes with
## news), "run" (Rabah's), "water_way", "child_way", "child_two", "tea", "welcome", "line" (the new fighters), "lanterns", "water" (its sound).
static func spots(name: String) -> Array[Vector2]:
	return _points(name, _now[name])

## One place: "fire", "letter", or where one of the five is: "yamina", "zohra", "salah", "kaddour", "kaddour_night".
static func spot(name: String) -> Vector2:
	return _now[name]

static func _points(name: String, list: Array) -> Array[Vector2]:
	if not _lists.has(name):
		var typed: Array[Vector2] = []
		typed.assign(list)
		_lists[name] = typed
	return _lists[name]
