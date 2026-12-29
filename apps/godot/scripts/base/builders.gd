class_name Builders
extends RefCounted
## The camp's teams of builders (src/builders.ts in the rules): the second comes with the command post's level. Everything that shows an
## upgrade takes "the upgrades under way": null, one job ({building, toLevel, startedAt, endsAt}), or an Array of them, each with the `kind`
## the server knows it by ("upgrade" for the first team, "upgrade2" for the second).

static func second_from() -> int:
	return int(Balance.data()["secondBuilderHq"])

static func count(levels: Dictionary) -> int:
	return 2 if int(levels.get("hq", 0)) >= second_from() else 1

## The jobs in the server's base state, first team first.
static func of_state(state: Dictionary) -> Array:
	var out: Array = []
	for pair: Array in [["queue", "upgrade"], ["queue2", "upgrade2"]]:
		var job: Variant = state.get(pair[0])
		if job is Dictionary:
			out.append((job as Dictionary).merged({"kind": pair[1]}))
	return out

## Any of the forms above as an Array.
static func jobs(upgrades: Variant) -> Array:
	if upgrades is Array:
		return upgrades
	return [upgrades] if upgrades is Dictionary else []

## The job at `building`, or null.
static func at(upgrades: Variant, building: String) -> Variant:
	for job: Dictionary in jobs(upgrades):
		if String(job["building"]) == building:
			return job
	return null

## The buildings being worked on.
static func sites(upgrades: Variant) -> Array[String]:
	var out: Array[String] = []
	for job: Dictionary in jobs(upgrades):
		out.append(String(job["building"]))
	return out

## The job that is done first, or null.
static func soonest(upgrades: Variant) -> Variant:
	var best: Variant = null
	for job: Dictionary in jobs(upgrades):
		if best == null or float(job["endsAt"]) < float(best["endsAt"]):
			best = job
	return best
