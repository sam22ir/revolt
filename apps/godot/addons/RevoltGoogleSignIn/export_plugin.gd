@tool
extends EditorPlugin
## Adds the compiled plugin (bin/RevoltGoogleSignIn.aar, built by android-plugin/README.md) to Android exports.

var _export_plugin := _Export.new()

func _enter_tree() -> void:
	add_export_plugin(_export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(_export_plugin)

class _Export extends EditorExportPlugin:
	const AAR := "res://addons/RevoltGoogleSignIn/bin/RevoltGoogleSignIn.aar"

	func _get_name() -> String:
		return "RevoltGoogleSignIn"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray([AAR]) if FileAccess.file_exists(AAR) else PackedStringArray()

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not FileAccess.file_exists(AAR):
			return PackedStringArray()
		return PackedStringArray([
			"org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1",
			"androidx.credentials:credentials:1.3.0",
			"androidx.credentials:credentials-play-services-auth:1.3.0",
			"com.google.android.libraries.identity.googleid:googleid:1.1.1",
		])
