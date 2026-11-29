class_name EraSkyModel
extends RefCounted
## The darkening sky of the final push (era plan): in the last 24 hours before the jump a navy veil grows over the world, slowly
## at first and faster toward the end. Pure: from the server's timeline and `now`.

const MAX_DARKNESS := 0.5
const TINT := Color("0b1030")

## How dark the veil is at `now_ms`: 0 outside the final push, up to MAX_DARKNESS just before the jump.
static func darkness(timeline: Dictionary, now_ms: int) -> float:
	if not EraModel.final_push_active(timeline, now_ms):
		return 0.0
	var gone := 1.0 - float(EraModel.ms_to_transition(timeline, now_ms)) / float(EraModel.DAY_MS)
	return MAX_DARKNESS * gone * gone
