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
## Sign-in did not give a token: `cancelled` is true when the player backed out (nothing to report), else "<type>|<message>"
## from Credential Manager (or "timeout" / "unavailable" from here). Every failure is also logged with push_error, which the
## Sentry reporter sends when the player allowed crash reports.
signal failed(cancelled: bool, code: String)

## How long to wait for the plugin to answer before reporting "timeout" (the account sheet needs the player's taps, so it is long).
const TIMEOUT_SEC := 90.0

var _plugin: Object = null
## Counts answers and presses, so a late timeout from an earlier press does nothing.
var _attempt := 0

func setup() -> void:
	if not OS.has_feature("android") or not Engine.has_singleton(SINGLETON) or client_id() == "":
		return
	use_plugin(Engine.get_singleton(SINGLETON))

## Takes the plugin object (the engine singleton, or a fake in tests) and listens to its two signals.
func use_plugin(plugin: Object) -> void:
	_plugin = plugin
	_plugin.connect("signInSuccess", func(id_token: String) -> void:
		_attempt += 1
		print("[GoogleSignIn] token received")
		id_token_received.emit(id_token))
	_plugin.connect("signInFailure", func(code: String) -> void:
		_attempt += 1
		_report_failure(code))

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
	_attempt += 1
	var mine := _attempt
	print("[GoogleSignIn] signIn called")
	_plugin.call("signIn", client_id())
	await get_tree().create_timer(TIMEOUT_SEC).timeout
	if _attempt == mine:
		_attempt += 1
		_report_failure("timeout|no answer from the sign-in plugin")

func _report_failure(code: String) -> void:
	var cancelled := code.begins_with("cancelled")
	if not cancelled:
		push_error("[GoogleSignIn] sign-in failed: " + code)
	failed.emit(cancelled, code)

## Tells Credential Manager to forget the signed-in state (after a sign-out), so the next sign-in starts clean.
func sign_out() -> void:
	if _plugin != null:
		_plugin.call("signOut")
