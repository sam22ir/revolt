class_name RanksModel
extends RefCounted
## The Rankings page's logic, with no scene: which boards each tab holds, the rows and the viewer's pinned place read from
## `GET /v1/leaderboard`, a row's card lines, and the Hall of Heroes (`GET /v1/hall`). The server ranks; this only reads.

const TAB_PLAYERS := "players"
const TAB_ALLIANCES := "alliances"
const TAB_HALL := "hall"
const TABS: Array[String] = [TAB_PLAYERS, TAB_ALLIANCES, TAB_HALL]
const PLAYER_BOARDS: Array[String] = ["power", "regions"]
const ALLIANCE_BOARDS: Array[String] = ["alliance", "territory"]
## The Hall's boards, in the order they are listed.
const HALL_BOARDS: Array[String] = ["power", "regions", "alliance", "territory"]

## The tabs shown for the server's era `timeline`. The Hall opens at the jump to the modern era, so a server with no jump date
## (the modern era is hidden, see apps/server/src/era.ts) shows no Hall.
static func tabs_of(timeline: Dictionary) -> Array[String]:
	var out := TABS.duplicate()
	if timeline.get("transitionAt") == null:
		out.erase(TAB_HALL)
	return out

static func boards_of(tab: String) -> Array[String]:
	return ALLIANCE_BOARDS if tab == TAB_ALLIANCES else PLAYER_BOARDS

## The locale key naming a board.
static func board_key(board: String) -> String:
	return "live.board." + board

static func is_alliance_board(board: String) -> bool:
	return ALLIANCE_BOARDS.has(board)

## Which tab holds a board.
static func tab_of(board: String) -> String:
	return TAB_ALLIANCES if is_alliance_board(board) else TAB_PLAYERS

## JSON numbers arrive as floats, and a test may hand over ints: both count.
static func _is_num(v: Variant) -> bool:
	return v is float or v is int

static func is_board(data: Variant) -> bool:
	return data is Dictionary and data.get("entries") is Array and data.get("me") is Dictionary

static func is_entry(e: Variant) -> bool:
	return e is Dictionary and e.get("name") is String and _is_num(e.get("rank")) and _is_num(e.get("score")) and e.get("card") is Dictionary

## The rows of a board reply: {rank, name, score, mine, badge, card}. A malformed row is dropped.
static func rows(data: Variant) -> Array:
	var out := []
	if not is_board(data):
		return out
	for e: Variant in data["entries"]:
		if is_entry(e):
			out.append({"rank": int(e["rank"]), "name": String(e["name"]), "score": int(e["score"]), "mine": bool(e.get("mine", false)),
				"badge": int(e.get("badge", 0)), "card": e["card"]})
	return out

## The viewer's own place: {rank (0 when unranked), score}.
static func my_place(data: Variant) -> Dictionary:
	if not is_board(data):
		return {"rank": 0, "score": 0}
	var me: Dictionary = data["me"]
	var rank: Variant = me.get("rank")
	return {"rank": int(rank) if _is_num(rank) else 0, "score": int(me.get("score", 0))}

## The card of a row as [locale key, value text] lines; `language` formats the numbers.
static func card_lines(entry: Dictionary, language: String) -> Array:
	var card: Dictionary = entry.get("card", {})
	var n := func(v: Variant) -> String: return Fmt.amount(language, float(v))
	if card.get("kind") == "alliance":
		return [["ranks.card.members", n.call(card.get("members", 0))], ["ranks.card.power", n.call(card.get("power", 0))],
			["ranks.card.zones", n.call(card.get("zones", 0))], ["ranks.card.buildings", n.call(card.get("buildings", 0))],
			["ranks.card.territory", n.call(card.get("territory", 0))]]
	return [["ranks.card.power", n.call(card.get("power", 0))], ["ranks.card.regions", n.call(card.get("regions", 0))]]

## The tile of an alliance card's HQ, or (-1, -1) without one (or for a player).
static func hq_tile(entry: Dictionary) -> Vector2i:
	var card: Dictionary = entry.get("card", {})
	var hq: Variant = card.get("hq")
	if card.get("kind") == "alliance" and hq is Dictionary and _is_num(hq.get("x")) and _is_num(hq.get("y")):
		return Vector2i(int(hq["x"]), int(hq["y"]))
	return Vector2i(-1, -1)

## The player's alliance name on a player card, "" without one.
static func alliance_name(entry: Dictionary) -> String:
	var card: Dictionary = entry.get("card", {})
	return String(card.get("alliance", "")) if card.get("kind") == "player" else ""

## The badge's locale key (1 gold, 2 silver, 3 bronze), or "" for none.
static func badge_key(badge: int) -> String:
	return "ranks.badge.%d" % badge if badge >= 1 and badge <= 3 else ""

## The rim colour of a badge place.
static func badge_colour(badge: int) -> Color:
	match badge:
		1:
			return Color("d9a82e")
		2:
			return Color("aab2b8")
		3:
			return Color("b7743a")
	return Color.TRANSPARENT

static func is_hall(data: Variant) -> bool:
	return data is Dictionary and data.get("open") is bool and data.get("boards") is Dictionary

static func hall_open(data: Variant) -> bool:
	return is_hall(data) and bool(data["open"])

## One Hall board's podium rows: {rank, name, score, mine}.
static func hall_rows(data: Variant, board: String) -> Array:
	var out := []
	if not hall_open(data):
		return out
	var list: Variant = data["boards"].get(board)
	for e: Variant in (list if list is Array else []):
		if e is Dictionary and _is_num(e.get("rank")) and e.get("name") is String:
			out.append({"rank": int(e["rank"]), "name": String(e["name"]), "score": int(e.get("score", 0)), "mine": bool(e.get("mine", false))})
	return out

## The viewer's badges, best first (1 to 3 only).
static func my_badges(data: Variant) -> Array:
	var out := []
	if is_hall(data) and data.get("myBadges") is Array:
		for b: Variant in data["myBadges"]:
			if _is_num(b) and int(b) >= 1 and int(b) <= 3:
				out.append(int(b))
	return out
