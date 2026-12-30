class_name NewsModel
extends RefCounted
## What the messenger carries: everything that wants the player's attention, in one place and in order of how pressing it is. Pure: what the
## shell knows goes in, news come out.
##
## One piece of news: {"id" (the same news keeps its id), "icon", "face" (one of the camp's people, or ""), "line", "detail", "tone" ("danger", "call",
## "good", "bad" or "plain"), "go" (what a tap does: "sweep", "tile", "report", "tale", "story", "barracks" or ""), "data", "stays" (it is there until it
## is over), "until" (when an army arrives), "slip" (worth a slip of paper beside the portrait when it comes; the rest only counts)}.

const PAPER := Color("efe0bd")
## The colour of a card's edge and of an army's countdown, and a slip's ink.
const TONES := {"danger": Color("8c2418"), "call": Color("a8691e"), "good": Color("5f7d2a"), "bad": Color("7a3a2a"), "plain": Color("5b4a38")}
const INKS := {"danger": Color("8c2418"), "call": Color("5e3510"), "good": Color("3d5a14"), "bad": Color("6d2a1c"), "plain": Color("37230f")}
## A battle's result and a freed region count as new this long; after that they are what was.
const REPORT_MS := 10 * 60 * 1000
const FREED_MS := 10 * 60 * 1000

static func _news(id: String, icon: String, line: String, tone: String, go := "", data: Variant = null) -> Dictionary:
	return {"id": id, "icon": icon, "face": "", "line": line, "detail": "", "tone": tone, "go": go, "data": data, "stays": false, "slip": false}

## `c`: {now, sweep, raid, call (NeighbourModel.nearest_call), report ({report, at}), freed ([{region, name, at, tile, until}]), tale (who),
## story (whether Kaddour waits), recruits (how many fighters wait)}; each may be missing. Most pressing first.
static func news(c: Dictionary) -> Array:
	var now := int(c["now"])
	var out: Array = []
	var sweep: Dictionary = c.get("sweep", {})
	var coming := SweepModel.banner_text(sweep, now)
	if coming != "":
		var given := SweepModel.order(sweep) != ""
		var n := _news("sweep:%d" % int(sweep["arriveAt"]), "npc_patrol", coming, "plain" if given else "danger", "sweep")
		n["until"] = float(sweep["arriveAt"])
		n["stays"] = true
		n["slip"] = true
		out.append(n)
	var raid := RaidModel.banner_text(c.get("raid", {}), now)
	if raid != "":
		var n := _news("raid:%d" % int(c["raid"]["arriveAt"]), "npc_patrol", raid, "danger")
		n["until"] = float(c["raid"]["arriveAt"])
		n["stays"] = true
		n["slip"] = true
		out.append(n)
	var report: Dictionary = c.get("report", {})
	if not report.is_empty() and now - int(report["at"]) < REPORT_MS:
		out.append(of_report(report["report"]))
	var call: Dictionary = c.get("call", {})
	if not call.is_empty():
		var n := _news("call:" + String(call["npc"]["id"]), "alarm", Loc.t("neighbour.call", {"camp": NeighbourModel.camp_name(call["camp"])}), "danger", "tile", Vector2i(int(call["npc"]["x"]), int(call["npc"]["y"])))
		n["detail"] = NeighboursSheet._line(call)
		out.append(n)
	for f: Dictionary in c.get("freed", []):
		if now - int(f["at"]) < FREED_MS:
			var n := _news("freed:%d" % int(f["region"]), "victory", Loc.t("news.freed", {"region": f["name"]}), "good", "tile", f["tile"])
			n["slip"] = true
			n["detail"] = Loc.t("news.freedBy", {"time": Fmt.duration(float(f["until"]) - now)})
			out.append(n)
	if int(c.get("recruits", 0)) > 0:
		out.append(_news("recruits:%d" % int(c.get("recruits_at", 0)), "train", Loc.t("news.recruits"), "good", "barracks"))
	var who := String(c.get("tale", ""))
	if who == "" and c.get("story", false):
		who = GuideOverlay.WHO
	if who != "":
		var n := _news("talk:" + who, "chat", Loc.t("taleUi.waiting", {"name": Loc.t("people.%s.name" % who)}), "call", "tale" if String(c.get("tale", "")) != "" else "story")
		n["face"] = who
		out.append(n)
	return out

## A battle's result as news.
static func of_report(report: Dictionary) -> Dictionary:
	var row := ReportsModel.row(report)
	var result := String(row["result"])
	var kind := String(row["target_kind"])
	var target := ReportsScreen.target_name(kind) if kind == "" else LadderModel.titled(ReportsScreen.target_name(kind), kind, int(row["level"]))
	if String(row["sweep"]) != "":
		target = Loc.t("sweep.report.title")
	var n := _news("report:" + String(report["id"]), String(ReportsScreen.RESULT_ICONS.get(result, "reports")), Loc.t("news." + {"victory": "won", "defeat": "lost"}.get(result, "gone"), {"target": target}), {"victory": "good", "defeat": "bad"}.get(result, "plain"), "report", String(report["id"]))
	n["slip"] = true
	n["detail"] = Loc.t("battle.watch") if BattleModel.can_show(report) else ""
	return n
