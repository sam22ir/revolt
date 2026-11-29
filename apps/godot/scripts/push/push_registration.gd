class_name PushRegistration
extends RefCounted
## Push notifications for the era jump (era plan). The native part is an Android plugin registered as the engine singleton
## "RevoltPush" with `get_token() -> String` ("" until Firebase has one) and a `token_changed(token: String)` signal. Without it
## (the web build, or an APK built before the Firebase project exists) nothing happens and the game plays as before.

const SINGLETON := "RevoltPush"

## The native plugin, or null when this build has none.
static func plugin() -> Object:
	return Engine.get_singleton(SINGLETON) if Engine.has_singleton(SINGLETON) else null

## Whether `token` is worth sending to the server.
static func usable(token: Variant) -> bool:
	return token is String and not (token as String).is_empty() and (token as String).length() <= 4096
