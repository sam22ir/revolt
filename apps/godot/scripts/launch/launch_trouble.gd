class_name LaunchTrouble
extends RefCounted
## What to tell a player when the game cannot start, from the last failed request ({result, status}, Api.last_failure). Pure.

const KINDS: Array[String] = ["offline", "server", "crowded", "refused"]

static func kind(status: int) -> String:
	if status == 0:
		return "offline"
	if status == 429:
		return "crowded"
	return "server" if status >= 500 else "refused"

## For a report from a player: what the phone and the server said, short enough to read out.
static func code(failure: Dictionary) -> String:
	return "%d-%d" % [int(failure.get("result", 0)), int(failure.get("status", 0))]

## The words for a Google sign-in that did not work: the server's reasons ("server:unreachable") and the phone's own codes.
static func sign_in_key(detail: String) -> String:
	return "launch.signInOffline" if detail == "server:unreachable" else "launch.signInFailed"
