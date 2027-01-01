class_name MapPlaces
extends RefCounted
## Everything that stands on the map with the picture it is drawn as and the ground that picture takes: one description that the drawing
## order, a tap, the outline of what is selected and the clear ground round a place all read. Pure.
##
## A place is {kind, it (its entry in the snapshot), tile (the one that names it), centre (world px), piece, depth}.

static func _place(kind: String, it: Dictionary, tile: Vector2i, centre: Vector2, piece: String, depth: float) -> Dictionary:
	return {"kind": kind, "it": it, "tile": tile, "centre": centre, "piece": piece, "depth": depth}

## A place in the middle of its squares (MapGround).
static func _on(kind: String, it: Dictionary, piece: String) -> Dictionary:
	var squares := MapGround.of(kind, it)
	return _place(kind, it, Vector2i(int(it["x"]), int(it["y"])), MapGround.middle(squares), piece, squares.position.x + squares.position.y + squares.size.x)

static func _camp(kind: String, it: Dictionary, look: int) -> Dictionary:
	return _on(kind, it, "expedition" if it.has("tents") and MapArt.has("expedition") else MapArt.camp_piece(look, LandLook.of_camp(it)))

## Every place of the snapshot, the farthest first; `ally` holds the buildings of the player's own alliance (WorldMap.set_alliance_zone). `own_look` is how far the player's own camp has come.
static func all(snapshot: Dictionary, sights: Array = [], own_look := 1) -> Array:
	var out: Array = []
	for v: Dictionary in VillageModel.villages(snapshot):
		out.append(_on("village", v, MapArt.era_piece("village_" + String(v["kind"]), LandLook.under(v))))
	for s: Dictionary in SitesModel.sites(snapshot):
		out.append(_on("site", s, MapArt.site(String(s["kind"]), int(s["level"]), LandLook.under(s))))
	for b: Dictionary in snapshot.get("bases", []):
		out.append(_camp("base", b, own_look if b["mine"] else int(b.get("look", 1))))
	for c: Dictionary in NeighbourModel.camps(snapshot):
		out.append(_camp("neighbour", c, int(c.get("look", 1))))
	for n: Dictionary in snapshot.get("npcs", []):
		out.append(_on("npc", n, MapArt.npc_piece(String(n["kind"]), int(n["level"]))))
	for l: Dictionary in freed(snapshot):
		out.append(_on("freed", {"x": l["at"]["x"], "y": l["at"]["y"], "region": l["region"], "liberation": l}, "fortress_free"))
	for h: Dictionary in snapshot.get("hqs", []):
		out.append(_on("hq", h, MapArt.hq_piece(int(h.get("level", 1)))))
	for a: Dictionary in alliance_buildings(snapshot):
		out.append(_on("ally", a, MapArt.ally_piece(String(a["building"]), int(a.get("level", 0)))))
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

## Half the width of what a place shows, in world px: its squares, or its picture where that is wider.
static func half_width(place: Dictionary) -> float:
	var least := Iso.TILE_W * 0.5 * maxi(1, MapGround.span_of(place["kind"], place["it"]))
	return maxf(least, MapArt.rect(place["piece"], Vector2.ZERO).size.x * 0.47) if MapArt.has(place["piece"]) else least

## Whether `world` is on the place: on its ground, or on what rises over it.
static func hit(place: Dictionary, world: Vector2) -> bool:
	var d: Vector2 = world - place["centre"]
	var half := half_width(place)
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

## The squares a place stands on. Nothing else is to grow there.
static func ground(place: Dictionary) -> Rect2i:
	if place["kind"] == "sight":
		return Rect2i(place["tile"] - Vector2i.ONE * (Sights.SPAN / 2), Vector2i.ONE * Sights.SPAN) if not place["it"]["edge"] else Rect2i(place["tile"], Vector2i.ONE)
	return MapGround.of(place["kind"], place["it"])
