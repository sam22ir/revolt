class_name Haptics
extends RefCounted
## A tremble in the hand for the few moments that deserve one (a gate blown open, a battle decided). It follows the Effects switch in
## Settings, and does nothing where there is no motor.

static func buzz(ms: int, strength := 0.5) -> void:
	if OS.has_feature("mobile") and SoundSettings.is_on("effects"):
		Input.vibrate_handheld(ms, strength)
