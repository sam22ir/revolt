class_name MapDay
extends RefCounted
## The time of day over the world map, from the camp's (CampDay.light): days a little lighter than the camp's, nights a deep moonlit blue
## that the lamps stand out against, and mist in the low land at daybreak. Pure.

const MOONLIGHT := Color(0.41, 0.52, 0.86)
## Mist: it comes with the end of the night and is gone soon after sunrise (shares of the day).
const MIST_FROM := 0.93
const MIST_TO := 0.07

## What the map is multiplied by, for CampDay.light's {tint, night}. The chart of the country is read by a lamp: `far` (WarMap.share) takes
## the evening off it.
static func tint(light: Dictionary, far := 0.0) -> Color:
	var night := float(light["night"])
	return Color.WHITE.lerp(light["tint"], 0.7).lerp(MOONLIGHT, smoothstep(0.3, 1.0, night)).lerp(Color.WHITE, far)

## 0 to 1: how much mist lies at `phase` of the day (CampDay.phase).
static func mist(phase: float) -> float:
	if phase >= MIST_FROM:
		return smoothstep(MIST_FROM, 0.985, phase)
	return 1.0 - smoothstep(0.02, MIST_TO, phase)
