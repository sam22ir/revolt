class_name RadioModel
extends RefCounted
## What the old radio has to say: everything that wants the player's ear, in one place and in order of how pressing it is, instead of a pop-up
## for each. Pure: what the shell knows goes in, news come out.
##
## One piece of news: {"id" (the same news keeps its id), "icon", "face" (one of the camp's people, or ""), "line", "detail", "tone" ("danger", "call",
## "good", "bad" or "plain"), "go" (what a tap does: "sweep", "tile", "report", "tale", "story", "barracks" or ""), "data", "stays" (it cannot be put
## away)}.

const TONES := {"danger": Color("8c2418"), "call": Color("7a4a14"), "good": Color("43591f"), "bad": Color("6d3226"), "plain": Color("3a2c1e")}
## A battle's result is on the air this long; it stays in the log.
const REPORT_MS := 15000
const NOTE_MS := 5000
const FREED_MS := 20000

static func _news(id: String, icon: String, line: String, tone: String, go := "", data: Variant = null) -> Dictionary:
	return {"id": id, "icon": icon, "face": "", "line": line, "detail": "", "tone": tone, "go": go, "data": data, "stays": false}

## `c`: {now, note ({text, at}), sweep, raid, call (NeighbourModel.nearest_call), report ({report, at}), freed ([{region, name, at, tile, until}]), tale (who),
## story (whether Kaddour waits), recruits (how many fighters wait)}; each may be missing. Most pressing first.
static func news(c: Dictionary) -> Array:
	var now := int(c["now"])
	var out: Array = []
	var note: Dictionary = c.get("note", {})
	if not note.is_empty() and now - int(note["at"]) < NOTE_MS:
		var n := _news("note:%d" % note["at"], String(note.get("icon", "info")), String(note["text"]), "plain")
		n["note"] = true
		out.append(n)
	var sweep: Dictionary = c.get("sweep", {})
	var coming := SweepModel.banner_text(sweep, now)
	if coming != "":
		var given := SweepModel.order(sweep) != ""
		var n := _news("sweep:%d" % int(sweep["arriveAt"]), "npc_patrol", coming, "plain" if given else "danger", "sweep")
		n["stays"] = true
		out.append(n)
	var raid := RaidModel.banner_text(c.get("raid", {}), now)
	if raid != "":
		var n := _news("raid:%d" % int(c["raid"]["arriveAt"]), "npc_patrol", raid, "danger")
		n["stays"] = true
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
			var n := _news("freed:%d" % int(f["region"]), "victory", Loc.t("radio.freed", {"region": f["name"]}), "good", "tile", f["tile"])
			n["detail"] = Loc.t("radio.freedBy", {"time": Fmt.duration(float(f["until"]) - now)})
			out.append(n)
	if int(c.get("recruits", 0)) > 0:
		out.append(_news("recruits:%d" % int(c.get("recruits_at", 0)), "train", Loc.t("radio.recruits"), "good", "barracks"))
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
	var n := _news("report:" + String(report["id"]), String(ReportsScreen.RESULT_ICONS.get(result, "reports")), Loc.t("radio." + {"victory": "won", "defeat": "lost"}.get(result, "gone"), {"target": target}), {"victory": "good", "defeat": "bad"}.get(result, "plain"), "report", String(report["id"]))
	n["detail"] = Loc.t("battle.watch") if BattleModel.can_show(report) else ""
	return n
