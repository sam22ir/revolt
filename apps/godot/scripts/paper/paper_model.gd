class_name PaperModel
extends RefCounted
## What the movement's secret newspaper writes about a battle: which wins make its front page, the headline, the story and the numbers. Pure:
## a report as the server sent it goes in. The words are templates about an invented war (GDD section 6): no wound, no weapon, no real name.

## The picture of a kind of place; an empty one is told by how it was fought (scenes/<tactic>).
const PICTURES := {"patrol": "", "convoy": "scenes/convoy_hunt", "outpost": "", "garrison": "scenes/fort", "fortified_line": "scenes/fort", "camp": "scenes/sweep"}

static func _count(troops: Variant) -> int:
	return SweepModel.total(troops) if troops is Dictionary else 0

## Why a report makes the front page: "camp" (the camp was held against the army), "first" (a level beaten for the first time), "boss" (a
## garrison or a fortress), "odds" (won against more than there were of us), or "" when it does not.
static func worth(report: Dictionary) -> String:
	if String(report.get("result", "")) != "victory" or report.get("raid") is Dictionary:
		return ""
	if report.get("sweep") is Dictionary:
		return "camp" if String(report["sweep"].get("choice", "")) == "defend" else ""
	var target: Variant = report.get("target")
	if not target is Dictionary or target.get("kind") == null or not PICTURES.has(String(target["kind"])):
		return ""
	if String(target["kind"]) in ["garrison", "fortified_line"]:
		return "boss"
	if bool(report.get("firstWin", false)):
		return "first"
	return "odds" if _count(report.get("defenders")) > _count(report.get("sent")) else ""

## {"why", "kind", "picture", "head", "under", "story", "hero" (id or ""), "sent", "beaten", "lost", "loot" ([{id, amount}]), "issue"} in the
## player's language; `player` is the name they go by.
static func page(report: Dictionary, player: String) -> Dictionary:
	var why := worth(report)
	var lang := Fmt.lang()
	var kind := "camp" if why == "camp" else String(report["target"]["kind"])
	var level := int(report["target"].get("level", 0)) if report.get("target") is Dictionary else 0
	var sent := _count(report.get("sent"))
	var them := _count(report.get("defenders"))
	var heroes: Variant = report.get("heroes")
	# A name in the other script keeps to itself inside the line.
	var name_ := "\u2068%s\u2069" % player
	var under := ""
	var how := "camp" if why == "camp" else (String(report["tactic"]) if report.get("tactic") is String else "assault")
	match why:
		"first":
			under = Loc.t("paper.first", {"level": Fmt.amount(lang, level)})
		"boss":
			under = Loc.t("paper.boss", {"level": Fmt.amount(lang, level)}) if kind == "garrison" else ""
		"odds":
			under = Loc.t("paper.odds")
	return {
		"why": why, "kind": kind, "picture": PICTURES[kind] if PICTURES[kind] != "" else "scenes/" + how,
		"head": Loc.t("paper.head." + kind, {"name": name_}),
		"under": under,
		"story": Loc.t("paper.story." + how, {"count": Fmt.amount(lang, sent), "enemy": Fmt.amount(lang, them)}),
		"hero": String(heroes[0]) if heroes is Array and not (heroes as Array).is_empty() else "",
		"sent": sent, "beaten": _count(report.get("defendersKilled")), "lost": _count(report.get("lost")),
		"loot": ReportsModel.detail(report)["loot"],
		"issue": issue(int(report.get("at", 0))),
	}

## The issue's number: one a day, from the day the game's world began.
static func issue(at_ms: int) -> int:
	return maxi(1, int(at_ms / 86_400_000.0) - 20_700)
