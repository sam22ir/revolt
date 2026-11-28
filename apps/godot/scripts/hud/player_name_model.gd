class_name PlayerNameModel
extends RefCounted
## The player's chosen name: what the top bar and Settings show, the quick check before a name is sent, and the texts for the
## server's refusals. The server decides (validatePlayerName in packages/rules/src/player-name.ts); this only spares a round trip
## for a name that is plainly too short or too long, using the lengths in data/balance.json.

const DAY_MS := 24 * 3600 * 1000
const REASONS: Array[String] = ["bad_name", "name_blocked", "name_taken", "too_soon"]

## The name to show: the chosen one, or the random handle as a tag ("#BAF466") until the player picks one; "" before the server said.
static func display(account: Dictionary) -> String:
	var handle: Variant = account.get("handle")
	if not handle is String or handle == "":
		return ""
	return handle if account.get("nameChosen") == true else "#" + handle

## True once the server has said who the player is and they have not picked a name yet.
static func should_prompt(account: Dictionary) -> bool:
	return account.get("handle") is String and account["handle"] != "" and account.get("nameChosen") == false

## The text as the server will read it: trimmed, runs of spaces made one.
static func normalise(text: String) -> String:
	var out := text.strip_edges()
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out

static func min_length() -> int:
	return int(Balance.data()["playerName"]["min"])

static func max_length() -> int:
	return int(Balance.data()["playerName"]["max"])

## "" when the name is worth sending, else the reason the server would give ("bad_name" for the length).
static func quick_check(text: String) -> String:
	var n := normalise(text).length()
	return "" if n >= min_length() and n <= max_length() else "bad_name"

## How long until `next_at` (server ms) as the refusal says it: whole days from three days on (Arabic counts 3 to 10 with one
## plural form), hours and minutes below that.
static func wait_text(next_at: int, now: int) -> String:
	var ms := maxi(0, next_at - now)
	if ms > 2 * DAY_MS:
		return Loc.t("playerName.days", {"count": ceili(float(ms) / DAY_MS)})
	return Fmt.duration(ms)

## The text for a refusal: one of REASONS, or anything else (no answer, a server error) as "failed".
static func error_text(reason: String, next_at: int, now: int) -> String:
	if reason == "too_soon":
		return Loc.t("playerName.error.too_soon", {"time": wait_text(next_at, now)})
	return Loc.t("playerName.error." + (reason if REASONS.has(reason) else "failed"))
