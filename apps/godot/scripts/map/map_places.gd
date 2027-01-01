class_name MapPlaces
extends RefCounted
## Everything that stands on the map with the picture it is drawn as and the ground that picture takes: one description that the drawing
## order, a tap, the outline of what is selected and the clear ground round a place all read. Pure.
##
## A place is {kind, it (its entry in the snapshot), tile (the one that names it), centre (world px), piece, depth}.

const CAMP_SPAN := 2

static func _place(kind: String, it: Dictionary, tile: Vector2i, centre: Vector2, piece: String, depth: float) -> Dictionary:
	return {"kind": kind, "it": it, "tile": tile, "centre": centre, "piece": piece, "depth": depth}

static func _one(kind: String, it: Dictionary, piece: String) -> Dictionary:
	var t := Vector2i(int(it["x"]), int(it["y"]))
	return _place(kind, it, t, Iso.tile_center(t.x, t.y), piece, t.x + t.y + 1.0)

## A place that stands on more squares than the one that names it: its picture is in their middle.
static func _wide(kind: String, it: Dictionary, piece: String, squares: Rect2i) -> Dictionary:
	return _place(kind, it, Vector2i(int(it["x"]), int(it["y"])), AllianceBuildingsModel.middle_of(squares), piece, squares.position.x + squares.position.y + (squares.size.x + squares.size.y) * 0.5)

static func _camp(kind: String, it: Dictionary, look: int) -> Dictionary:
	var t := Vector2i(int(it["x"]), int(it["y"]))
	return _place(kind, it, t, Iso.tile_to_world(t.x + 1.0, t.y + 1.0), MapArt.camp_piece(look, LandLook.of_camp(it)), t.x + t.y + float(CAMP_SPAN))

## Every place of the snapshot, the farthest first; `ally` holds the buildings of the player's own alliance (WorldMap.set_alliance_zone). `own_look` is how far the player's own camp has come.
static func all(snapshot: Dictionary, sights: Array = [], own_look := 1) -> Array:
	var out: Array = []
	for v: Dictionary in VillageModel.villages(snapshot):
		out.append(_one("village", v, MapArt.era_piece("village_" + String(v["kind"]), LandLook.under(v))))
	for s: Dictionary in SitesModel.sites(snapshot):
		out.append(_one("site", s, MapArt.site(String(s["kind"]), int(s["level"]), LandLook.under(s))))
	for b: Dictionary in snapshot.get("bases", []):
		out.append(_camp("base", b, own_look if b["mine"] else int(b.get("look", 1))))
	for c: Dictionary in NeighbourModel.camps(snapshot):
		out.append(_camp("neighbour", c, int(c.get("look", 1))))
	for n: Dictionary in snapshot.get("npcs", []):
		out.append(_one("npc", n, MapArt.npc_piece(String(n["kind"]), int(n["level"]))))
	for l: Dictionary in freed(snapshot):
		out.append(_one("freed", {"x": l["at"]["x"], "y": l["at"]["y"], "region": l["region"], "liberation": l}, "fortress_free"))
	for h: Dictionary in snapshot.get("hqs", []):
		out.append(_wide("hq", h, MapArt.hq_piece(int(h.get("level", 1))), AllianceBuildingsModel.hq_ground(Vector2i(int(h["x"]), int(h["y"])))))
	for a: Dictionary in alliance_buildings(snapshot):
		out.append(_wide("ally", a, MapArt.ally_piece(String(a["building"]), int(a.get("level", 0))), AllianceBuildingsModel.ground_of(String(a["building"]), Vector2i(int(a["x"]), int(a["y"])))))
	return sorted(out + of_sights(sights))

## The buildings of every alliance: the player's own as the alliance page knows them, the others' as the map tells everyone.
static func alliance_buildings(snapshot: Dictionary) -> Array:
	return (snapshot.get("ally", []) as Array) + AllianceSpotModel.others_of(snapshot)

static func of_sights(sights: Array) -> Array:
	var out: Array = []
	for s: Dictionary in sights:
		out.append(_place("sight", s, Vector2i(int(s["x"]), int(s["y"])), Iso.tile_to_world(s["x"], s["y"]), "sight_" + String(s["id"]), float(s["x"]) + float(s["y"]) + 1.6))
	return out

## The places by how far down the map they are, the farthest first. Numbers are sorted, not places: that takes no call for each comparison.
static func sorted(places: Array) -> Array:
	var order: Array = []
	for i in places.size():
		order.append([places[i]["depth"], i])
	order.sort()
	return order.map(func(o: Array) -> Dictionary: return places[o[1]])

## The regions held now whose fortress the server says the place of.
static func freed(snapshot: Dictionary) -> Array:
	return (snapshot.get("liberations", []) as Array).filter(func(l: Dictionary) -> bool: return l.get("until") == null and l.get("at") is Dictionary)

## Half the width of the ground a place takes, in world px: as wide as its picture, and never less than its own tiles.
static func half_width(place: Dictionary) -> float:
	var least := Iso.TILE_W * 0.5
	match place["kind"]:
		"base", "neighbour":
			least = Iso.TILE_W * 0.98
		"hq":
			least = Iso.TILE_W * 1.3
		"ally":
			least = Iso.TILE_W * 0.5 * ground(place).size.x
		"npc":
			least = Iso.TILE_W * 0.5 * MapOverlay.NPC_SIZE
	return maxf(least, MapArt.rect(place["piece"], Vector2.ZERO).size.x * 0.47) if MapArt.has(place["piece"]) else least

## Whether `world` is on the place: on its ground, or on what rises over it.
static func hit(place: Dictionary, world: Vector2) -> bool:
	var d: Vector2 = world - place["centre"]
	var half := half_width(place)
	# A sight spreads over all its tiles, wider than its stones.
	if place["kind"] == "sight" and not place["it"]["edge"]:
		var t := Iso.world_to_tile(world) - Vector2(float(place["it"]["x"]), float(place["it"]["y"]))
		if t.x >= -2.0 and t.x < 2.0 and t.y >= -2.0 and t.y < 2.0:
			return true
	if absf(d.x) / half + absf(d.y) / (half * Iso.TILE_H / Iso.TILE_W) < 1.0:
		return true
	if place["kind"] == "npc" and world.distance_to(place["centre"] + MapOverlay.badge_offset(place["it"])) <= MapPicker.BADGE_RADIUS:
		return true
	if not MapArt.has(place["piece"]):
		return false
	# The walls and roofs: the middle of the picture above its ground.
	var box := MapArt.rect(place["piece"], place["centre"])
	return d.y < 0.0 and absf(d.x) < half * 0.56 and world.y > box.position.y + box.size.y * 0.1

## The place that `tile` names, or {}.
static func named(places: Array, tile: Vector2i) -> Dictionary:
	for i in range(places.size() - 1, -1, -1):
		if places[i]["tile"] == tile:
			return places[i]
	return {}

## The tiles a place's picture stands on, as a square: its first corner and how many across. Nothing else is to grow there.
static func ground(place: Dictionary) -> Rect2i:
	var t: Vector2i = place["tile"]
	match place["kind"]:
		"base", "neighbour":
			return Rect2i(t, Vector2i(CAMP_SPAN, CAMP_SPAN))
		"freed":
			return _fortress(t)
		"hq":
			return AllianceBuildingsModel.hq_ground(t)
		"ally":
			return AllianceBuildingsModel.ground_of(String(place["it"]["building"]), t)
		"npc":
			if String(place["it"]["kind"]) == "fortified_line":
				return _fortress(t)
			if String(place["it"]["kind"]) == "garrison" and MapArt.tier(int(place["it"]["level"])) == 3:
				return Rect2i(t, Vector2i(2, 2))
	return Rect2i(t, Vector2i.ONE)

static func _fortress(middle: Vector2i) -> Rect2i:
	var span := int(Balance.data()["map"]["strongholdSpan"])
	return Rect2i(middle - Vector2i.ONE * (span / 2), Vector2i(span, span))
