import {
  allianceLevelFor,
  LANTERN_WATCH_RADIUS,
  lanternRaidOn,
  missionDay,
  siteLevel,
  strikeLantern,
  type AllianceBuildings,
  type BackgroundId,
  type LanternRaid,
  type LanternRaidView,
  type MapPoint,
} from "@revolt/rules";
import { donatedJson, loadBuildings } from "./alliance-buildings.ts";
import { chestStatement } from "./alliance-together.ts";
import { isUniqueViolation, type Db, type DbStatement } from "./db.ts";

/** A victory at (x, y), kept for every lit post of the winner's alliance near it. Nothing for an alliance without one there. Once per win. */
export const lanternWinStatement = (db: Db, win: { readonly id: string; readonly allianceId: string; readonly x: number; readonly y: number; readonly at: number }): DbStatement =>
  db
    .prepare(
      `INSERT OR IGNORE INTO alliance_lantern_wins (id, alliance_id, post, at)
       SELECT ?1, alliance_id, building, ?5 FROM alliance_buildings
       WHERE alliance_id = ?2 AND building LIKE 'lantern%' AND status = 'done' AND abs(x - ?3) <= ?6 AND abs(y - ?4) <= ?6`,
    )
    .bind(win.id, win.allianceId, win.x, win.y, win.at, LANTERN_WATCH_RADIUS);

const winsFor = async (db: Db, allianceId: string, raid: LanternRaid): Promise<number> =>
  (await db.prepare("SELECT COUNT(*) AS n FROM alliance_lantern_wins WHERE alliance_id = ? AND post = ? AND at >= ? AND at <= ?").bind(allianceId, raid.post, raid.seenAt, raid.at).first<{ n: number }>())?.n ?? 0;

const settled = async (db: Db, allianceId: string, day: number): Promise<boolean> =>
  (await db.prepare("SELECT 1 AS x FROM alliance_lantern_raids WHERE alliance_id = ? AND day = ?").bind(allianceId, day).first()) !== null;

const settleStatements = (db: Db, allianceId: string, before: AllianceBuildings, raid: LanternRaid, held: boolean): DbStatement[] => {
  const mark = db.prepare("INSERT INTO alliance_lantern_raids (alliance_id, day, post, held, at) VALUES (?, ?, ?, ?, ?)").bind(allianceId, raid.day, raid.post, held ? 1 : 0, raid.at);
  if (held) return [mark, chestStatement(db, { id: `lantern:${allianceId}:${raid.day}`, allianceId, kind: "lantern", level: allianceLevelFor(before.donationPoints), handle: "", at: raid.at })];
  const was = before.builds.find((b) => b.building === raid.post);
  const now = strikeLantern(before, raid).builds.find((b) => b.building === raid.post);
  if (was === undefined || now === undefined) return [mark];
  const guard = "WHERE alliance_id = ? AND building = ? AND status = 'done' AND level = ?";
  return [
    mark,
    now.completedAt !== null
      ? db.prepare(`UPDATE alliance_buildings SET level = ? ${guard}`).bind(siteLevel(now), allianceId, raid.post, siteLevel(was))
      : db
          .prepare(`UPDATE alliance_buildings SET status = 'building', level = 0, donated = ?, workers = 0, work_done = 0, work_at = NULL, started_at = ?, finish_at = NULL, completed_at = NULL ${guard}`)
          .bind(donatedJson(now.donated), raid.at, allianceId, raid.post, siteLevel(was)),
  ];
};

/**
 * The army's visits of yesterday and today that are due: each is settled once, from the victories won near the post while it was on its
 * way. An alliance nobody opened for longer is spared the older ones. True if anything changed.
 */
export const settleLanterns = async (db: Db, allianceId: string, first: AllianceBuildings, background: BackgroundId, now: number): Promise<boolean> => {
  const today = missionDay(now, background);
  let changed = false;
  for (const day of [today - 1, today]) {
    const state = changed ? await loadBuildings(db, allianceId, first.hq) : first;
    const raid = lanternRaidOn(allianceId, state, day, background);
    if (raid === null || raid.at > now || (await settled(db, allianceId, day))) continue;
    try {
      await db.batch(settleStatements(db, allianceId, state, raid, (await winsFor(db, allianceId, raid)) >= raid.winsNeeded));
      changed = true;
    } catch (e) {
      // Another reader settled it at the same moment.
      if (!isUniqueViolation(e)) throw e;
    }
  }
  return changed;
};

/** The army on its way to one of the alliance's posts, once it can be seen, or null. */
export const lanternRaidView = async (db: Db, allianceId: string, state: AllianceBuildings, background: BackgroundId, now: number): Promise<LanternRaidView | null> => {
  const raid = lanternRaidOn(allianceId, state, missionDay(now, background), background);
  if (raid === null || now < raid.seenAt || now >= raid.at) return null;
  return { post: raid.post, x: raid.x, y: raid.y, at: raid.at, wins: await winsFor(db, allianceId, raid), winsNeeded: raid.winsNeeded };
};

/** Daily housekeeping: visits and victories nothing asks about any more. */
export const pruneLanterns = async (db: Db, now: number): Promise<void> => {
  const cutoff = now - 4 * 24 * 60 * 60_000;
  await db.batch([db.prepare("DELETE FROM alliance_lantern_wins WHERE at < ?").bind(cutoff), db.prepare("DELETE FROM alliance_lantern_raids WHERE at < ?").bind(cutoff)]);
};
