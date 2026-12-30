class_name CampJobs
extends RefCounted
## The work that goes on inside the camp's buildings, for the bars over them: the barracks' batch, the infirmary's patients and the academy's
## lesson (an upgrade has its own, Builders). Pure.

## Where each kind of work in the base state goes on, its picture and its colour.
const PLACES := {
	"training": ["barracks", "train", Color("9cc24a")],
	"healing": ["infirmary", "wounded", Color("e0705a")],
	"study": ["academy", "book", Color("6fb4e0")],
}

## [{kind, building, icon, colour, share (0 to 1), left (ms)}] for a base `state` at `now_ms`; work that is over is left out.
static func list(state: Dictionary, now_ms: float) -> Array:
	var out: Array = []
	for kind: String in PLACES:
		var job: Variant = state.get(kind)
		if not job is Dictionary or float(job["endsAt"]) <= now_ms:
			continue
		var place: Array = PLACES[kind]
		out.append({"kind": kind, "building": place[0], "icon": place[1], "colour": place[2], "share": share_of(job, now_ms), "left": float(job["endsAt"]) - now_ms})
	return out

static func share_of(job: Dictionary, now_ms: float) -> float:
	return clampf((now_ms - float(job["startedAt"])) / maxf(1.0, float(job["endsAt"]) - float(job["startedAt"])), 0.0, 1.0)
