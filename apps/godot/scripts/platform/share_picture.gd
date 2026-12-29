class_name SharePicture
extends RefCounted
## Hands a picture to the phone's own share menu (Android), the browser's (web), or saves it in the player's pictures. Nothing is sent anywhere by
## the game: the player picks the app.

const PATH := "user://share/front-page.png"
const SEND := "android.intent.action.SEND"
const READ := 1 # Intent.FLAG_GRANT_READ_URI_PERMISSION

## "shared" when a share menu opened, "saved" when the picture was put in a folder, "" when neither worked.
static func share(image: Image, text: String) -> String:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	if image.save_png(PATH) != OK:
		return ""
	if OS.has_feature("android"):
		return "shared" if _android(ProjectSettings.globalize_path(PATH), text) else ""
	if OS.has_feature("web"):
		_web(FileAccess.get_file_as_bytes(PATH), text)
		return "shared"
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if folder == "" or image.save_png(folder.path_join("front-page.png")) != OK:
		return ""
	return "saved"

## The system's chooser, with the picture lent through the app's own FileProvider (the export template declares it).
static func _android(path: String, text: String) -> bool:
	var runtime: Object = Engine.get_singleton("AndroidRuntime") if Engine.has_singleton("AndroidRuntime") else null
	if runtime == null:
		return false
	var activity: Object = runtime.getActivity()
	var intents: Object = JavaClassWrapper.wrap("android.content.Intent")
	var files: Object = JavaClassWrapper.wrap("java.io.File")
	var provider: Object = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	if activity == null or intents == null or files == null or provider == null:
		return false
	var uri: Object = provider.getUriForFile(activity, String(activity.getPackageName()) + ".fileprovider", files.File(path))
	if uri == null:
		return false
	var send: Object = intents.Intent(SEND)
	send.setType("image/png")
	send.putExtra("android.intent.extra.STREAM", uri)
	send.putExtra("android.intent.extra.TEXT", text)
	send.addFlags(READ)
	# The chooser shows the picture only when the clip carries the permission too.
	var clips: Object = JavaClassWrapper.wrap("android.content.ClipData")
	if clips != null:
		send.setClipData(clips.newRawUri("", uri))
	var chooser: Object = intents.createChooser(send, text)
	chooser.addFlags(READ)
	activity.startActivity(chooser)
	return JavaClassWrapper.get_exception() == null

static func _web(png: PackedByteArray, text: String) -> void:
	var code := """(function(b64, text) {
		var raw = atob(b64), a = new Uint8Array(raw.length);
		for (var i = 0; i < raw.length; i++) a[i] = raw.charCodeAt(i);
		var file = new File([a], "front-page.png", {type: "image/png"});
		var save = function() { var l = document.createElement("a"); l.href = URL.createObjectURL(file); l.download = file.name; l.click(); };
		if (navigator.canShare && navigator.canShare({files: [file]})) navigator.share({files: [file], text: text}).catch(function(e) { if (e.name !== "AbortError") save(); });
		else save();
	})(%s, %s)""" % [JSON.stringify(Marshalls.raw_to_base64(png)), JSON.stringify(text)]
	JavaScriptBridge.eval(code, true)
