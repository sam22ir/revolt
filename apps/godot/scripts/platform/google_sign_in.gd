class_name GoogleSignIn
extends Node
## Google sign-in on Android through the RevoltGoogleSignIn plugin (android-plugin/google-signin, built with Android's
## Credential Manager: Google blocks its sign-in pages inside WebViews). It only fetches a Google ID token; the server
## verifies it and links the account (Session.link_google). Without the plugin (desktop, web, tests) or without the web
## client ID, `available()` is false and the Settings button stays on "Later".

const SINGLETON := "RevoltGoogleSignIn"
## Project setting holding the Google *web* client ID (public: the same value as the server's GOOGLE_CLIENT_IDS).
const CLIENT_ID_SETTING := "revolt/google/web_client_id"
## Used when the project setting is empty or unreadable in an export: the same public web client ID.
const FALLBACK_CLIENT_ID := "254207355743-i8htv25144bqa2ftf1m2g1jif8e5bka8.apps.googleusercontent.com"

## An ID token arrived; send it to the server.
signal id_token_received(id_token: String)
## Sign-in did not give a token: `cancelled` is true when the player backed out (nothing to report), else a short code.
signal failed(cancelled: bool, code: String)

var _plugin: Object = null

func setup() -> void:
	if not OS.has_feature("android") or not Engine.has_singleton(SINGLETON) or client_id() == "":
		return
	_plugin = Engine.get_singleton(SINGLETON)
	_plugin.connect("signInSuccess", func(id_token: String) -> void: id_token_received.emit(id_token))
	_plugin.connect("signInFailure", func(code: String) -> void: failed.emit(code == "cancelled", code))

static func client_id() -> String:
	var configured := String(ProjectSettings.get_setting(CLIENT_ID_SETTING, ""))
	return configured if configured != "" else FALLBACK_CLIENT_ID

## Why `available()` is false, as a short code for debug builds (Settings shows it next to "Later"): "no-android", "no-client-id",
## or "no-plugin:<names>" with the singletons the engine does have.
func why_unavailable() -> String:
	if _plugin != null:
		return ""
	if not OS.has_feature("android"):
		return "no-android"
	if client_id() == "":
		return "no-client-id"
	return "no-plugin:" + ",".join(Engine.get_singleton_list())

func available() -> bool:
	return _plugin != null

## Opens Google's account chooser. The answer arrives as `id_token_received` or `failed`.
func sign_in() -> void:
	if _plugin == null:
		failed.emit(false, "unavailable")
		return
	_plugin.call("signIn", client_id())
