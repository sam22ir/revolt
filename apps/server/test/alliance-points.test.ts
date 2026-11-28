import { ALLIANCE_RALLY_WIN_POINTS, allianceLevelFor, slotsFor } from "@revolt/rules";
import { test } from "vitest";
import { MANY_GUESTS, mine, team } from "./alliance-helpers.ts";
import { rallyWinStatements } from "../src/db/alliance-buildings.ts";
import { LONG, rows } from "./rows.ts";

const pointsOf = async (db: { prepare: (q: string) => { bind: (...a: unknown[]) => { first: <T>() => Promise<T | null> } } }, allianceId: string): Promise<number> =>
  (await db.prepare("SELECT donation_points FROM alliance_treasury WHERE alliance_id = ?").bind(allianceId).first<{ donation_points: number }>())?.donation_points ?? 0;

test("the alliance view shows its level, points and slots; a won rally adds points once", async () => {
  await rows(MANY_GUESTS, {
    "a new alliance is level 1 with no points; points from won rallies add once per rally": async (s, ex) => {
      const t = await team(s, 3, "Points Army", "PA");
      const leader = t.leader;
      const view = (await mine(s, leader)).alliance;
      const id = view?.id ?? "";
      ex(view?.level, "level of a new alliance").toBe(1);
      ex(view?.donationPoints, "points of a new alliance").toBe(0);
      ex(view?.buildingSlots, "slots of level 1").toBe(slotsFor(1));

      // Seed a treasury at level 2's threshold; the view follows from the points.
      await s.env.DB.prepare("INSERT INTO alliance_treasury (alliance_id, donation_points) VALUES (?, 1000)").bind(id).run();
      const v2 = (await mine(s, leader)).alliance;
      ex(v2?.level, "level at 1000 points").toBe(allianceLevelFor(1000));
      ex(v2?.buildingSlots, "slots at level 2").toBe(slotsFor(2));
      ex(v2?.donationPoints, "points shown").toBe(1000);

      // A rally win: the same rally recorded twice (a retry) adds its points once.
      const db = s.env.DB;
      await db.batch(rallyWinStatements(db, "test", id, "rally-a", ALLIANCE_RALLY_WIN_POINTS, 1));
      await db.batch(rallyWinStatements(db, "test", id, "rally-a", ALLIANCE_RALLY_WIN_POINTS, 2));
      ex(await pointsOf(db, id), "after one rally, twice written").toBe(1000 + ALLIANCE_RALLY_WIN_POINTS);
      await db.batch(rallyWinStatements(db, "test", id, "rally-b", ALLIANCE_RALLY_WIN_POINTS, 3));
      ex(await pointsOf(db, id), "a second rally adds again").toBe(1000 + 2 * ALLIANCE_RALLY_WIN_POINTS);
      const wins = await db.prepare("SELECT COUNT(*) AS n FROM alliance_rally_wins WHERE alliance_id = ?").bind(id).first<{ n: number }>();
      ex(wins?.n, "one win row per rally").toBe(2);
    },
    "a win for an alliance that does not exist adds nothing": async (s, ex) => {
      const db = s.env.DB;
      await db.batch(rallyWinStatements(db, "test", "no-such-alliance", "rally-x", ALLIANCE_RALLY_WIN_POINTS, 1));
      ex(await pointsOf(db, "no-such-alliance"), "no treasury row").toBe(0);
      const wins = await db.prepare("SELECT COUNT(*) AS n FROM alliance_rally_wins WHERE alliance_id = ?").bind("no-such-alliance").first<{ n: number }>();
      ex(wins?.n, "no win row").toBe(0);
    },
  });
}, LONG);
