class_name EraJumpModel
extends RefCounted
## The jump-day story (era plan): four panels shown once after the server's jump to the modern era. Pure: built from the base
## state the server sent, which carries `eraJump {at, veterans, catchUp}` once the jump was applied to it.

## Each panel: a picture, a title and a body (locale keys). The last panel names the gifts.
const PANELS := [
	{"image": "res://art/camp_modern/cards/hq_1.webp", "title": "era.jump.p1Title", "body": "era.jump.p1Body"},
	{"image": "res://art/map/patrol_modern.webp", "title": "era.jump.p2Title", "body": "era.jump.p2Body"},
	{"image": "res://art/icons_modern/army.webp", "title": "era.jump.p3Title", "body": "era.jump.p3Body"},
	{"image": "res://art/icons_modern/water.webp", "title": "era.jump.p4Title", "body": "era.jump.p4Body"},
]
const BODY_NO_VETERANS := "era.jump.p4BodyNone"

## How many veterans the jump made, or 0 when the base has no jump record.
static func veterans(state: Dictionary) -> int:
	var jump: Variant = state.get("eraJump")
	return int(jump.get("veterans", 0)) if jump is Dictionary else 0

static func count() -> int:
	return PANELS.size()

## The text of panel `i`: {title, body, image}. The last panel says how many soldiers became veterans.
static func panel(i: int, state: Dictionary) -> Dictionary:
	var p: Dictionary = PANELS[clampi(i, 0, PANELS.size() - 1)]
	var body_key: String = p["body"]
	var vars := {}
	if i == PANELS.size() - 1:
		var n := veterans(state)
		if n > 0:
			vars["count"] = n
		else:
			body_key = BODY_NO_VETERANS
	return {"image": p["image"], "title": Loc.t(p["title"]), "body": Loc.t(body_key, vars)}

## "2 of 4" under the picture.
static func page_text(i: int) -> String:
	return Loc.t("era.jump.page", {"n": i + 1, "total": PANELS.size()})

## The button's text: Next, then the last panel's own.
static func button_text(i: int) -> String:
	return Loc.t("era.jump.begin") if i >= PANELS.size() - 1 else Loc.t("era.jump.next")
