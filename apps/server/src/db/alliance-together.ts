import {
  ALLIANCE_LESSON_IDS,
  alliancePerks,
  CHEST_KEPT_MS,
  chestFor,
  CHEST_KINDS,
  isAllianceBuildingId,
  isAllianceLessonId,
  type AllianceChestView,
  type AllianceDayView,
  type AllianceLessonId,
  type AllianceLessonsView,
  type AlliancePerks,
  type ChestKind,
  type LessonPoints,
} from "@revolt/rules";
import type { Db, DbStatement } from "./db.ts";

/** What members of an alliance share beside its buildings: lessons, chests, and what each did today. */

/** What the account's alliance gives it now: its standing buildings and its lessons, in one query. `{}` without an alliance. */
export const loadPerks = async (db: Db, accountId: string): Promise<AlliancePerks> => {
  const r = await db
    .prepare(
      `SELECT 'building' AS kind, b.building AS id, b.level AS n FROM alliance_members m JOIN alliance_buildings b ON b.alliance_id = m.alliance_id WHERE m.account_id = ?1 AND b.level > 0
       UNION ALL
       SELECT 'lesson', l.lesson, l.points FROM alliance_members m JOIN alliance_lessons l ON l.alliance_id = m.alliance_id WHERE m.account_id = ?1`,
    )
    .bind(accountId)
    .all<{ kind: "building" | "lesson"; id: string; n: number }>();
  const builds = r.results.flatMap((x) => (x.kind === "building" && isAllianceBuildingId(x.id) ? [{ building: x.id, level: x.n, completedAt: null }] : []));
  return alliancePerks(builds, lessonPointsOf(r.results.filter((x) => x.kind === "lesson").map((x) => ({ lesson: x.id, points: x.n }))));
};

export const lessonPointsOf = (rows: readonly { lesson: string; points: number }[]): LessonPoints =>
  Object.fromEntries(rows.filter((r) => isAllianceLessonId(r.lesson)).map((r) => [r.lesson, r.points]));

/** The points given to an alliance's lessons; one nobody gave to is absent. */
export const lessonPointsStatement = (db: Db, allianceId: string): DbStatement => db.prepare("SELECT lesson, points FROM alliance_lessons WHERE alliance_id = ?").bind(allianceId);

/** The points of every lesson, those nobody gave to at 0. */
export const allLessons = (points: LessonPoints): AllianceLessonsView => Object.fromEntries(ALLIANCE_LESSON_IDS.map((id) => [id, points[id] ?? 0]));

export const loadLessons = async (db: Db, allianceId: string): Promise<AllianceLessonsView> =>
  allLessons(lessonPointsOf((await lessonPointsStatement(db, allianceId).all<{ lesson: string; points: number }>()).results));

export const lessonStatement = (db: Db, allianceId: string, lesson: AllianceLessonId, points: number): DbStatement =>
  db
    .prepare("INSERT INTO alliance_lessons (alliance_id, lesson, points) VALUES (?, ?, ?) ON CONFLICT (alliance_id, lesson) DO UPDATE SET points = points + excluded.points")
    .bind(allianceId, lesson, points);

export interface AllianceDay extends Omit<AllianceDayView, "day"> {
  readonly taken: number;
}

const NO_DAY: AllianceDay = { gives: 0, sent: 0, taken: 0, chests: 0 };
export const dayStatement = (db: Db, accountId: string, day: number): DbStatement => db.prepare("SELECT gives, sent, taken, chests FROM alliance_days WHERE account_id = ? AND day = ?").bind(accountId, day);
export const dayOf = (rows: readonly AllianceDay[]): AllianceDay => rows[0] ?? NO_DAY;
export const loadDay = async (db: Db, accountId: string, day: number): Promise<AllianceDay> => (await dayStatement(db, accountId, day).first<AllianceDay>()) ?? NO_DAY;

/**
 * Adds to one of a day's counts, from exactly the value it was read at: another request that moved it in between makes the batch roll back
 * (`batch_assert`), and the caller reads again. So no daily limit can be raced past.
 */
export const dayStatements = (db: Db, accountId: string, day: number, column: "gives" | "sent" | "taken" | "chests", from: number, add: number): DbStatement[] => [
  db.prepare(`INSERT INTO alliance_days (account_id, day, ${column}) VALUES (?, ?, ?) ON CONFLICT (account_id, day) DO UPDATE SET ${column} = ${column} + excluded.${column}`).bind(accountId, day, add),
  db.prepare(`INSERT INTO batch_assert (ok) SELECT 0 WHERE (SELECT ${column} FROM alliance_days WHERE account_id = ? AND day = ?) IS NOT ?`).bind(accountId, day, from + add),
];

/** A win worth a chest for every member of the winner's alliance. Once per win; nothing for an alliance that is gone. */
export const chestStatement = (db: Db, chest: { readonly id: string; readonly allianceId: string; readonly kind: ChestKind; readonly level: number; readonly handle: string; readonly at: number }): DbStatement =>
  db
    .prepare("INSERT OR IGNORE INTO alliance_chests (id, alliance_id, kind, level, handle, at) SELECT ?, id, ?, ?, ?, ? FROM alliances WHERE id = ?")
    .bind(chest.id, chest.kind, chest.level, chest.handle, chest.at, chest.allianceId);

export interface ChestRow {
  readonly id: string;
  readonly kind: string;
  readonly level: number;
  readonly handle: string;
  readonly at: number;
}

/** The chests the account can open: of its alliance, won since it joined, kept a day, not opened yet. Oldest first, `max` at most. */
export const chestsStatement = (db: Db, accountId: string, now: number, max: number): DbStatement =>
  db
    .prepare(
      `SELECT c.id, c.kind, c.level, c.handle, c.at FROM alliance_members m JOIN alliance_chests c ON c.alliance_id = m.alliance_id
       WHERE m.account_id = ?1 AND c.at > ?2 AND c.at >= m.joined_at AND NOT EXISTS (SELECT 1 FROM alliance_chests_opened o WHERE o.chest_id = c.id AND o.account_id = ?1)
       ORDER BY c.at, c.id LIMIT ?3`,
    )
    .bind(accountId, now - CHEST_KEPT_MS, Math.max(0, max));

export const chestsOf = (rows: readonly ChestRow[]): AllianceChestView[] =>
  rows.flatMap((c) => {
    const kind = CHEST_KINDS.find((k) => k === c.kind);
    return kind === undefined ? [] : [{ ...c, kind, reward: chestFor(kind, c.level) }];
  });

export const loadChests = async (db: Db, accountId: string, now: number, max: number): Promise<AllianceChestView[]> =>
  max <= 0 ? [] : chestsOf((await chestsStatement(db, accountId, now, max).all<ChestRow>()).results);

/** Marks a chest opened. A second time breaks the primary key, which rolls the batch back. */
export const openedStatement = (db: Db, chestId: string, accountId: string): DbStatement => db.prepare("INSERT INTO alliance_chests_opened (chest_id, account_id) VALUES (?, ?)").bind(chestId, accountId);

/** What an alliance that ends leaves behind here. */
export const endTogetherStatements = (db: Db, allianceId: string): DbStatement[] => [
  db.prepare("DELETE FROM alliance_lessons WHERE alliance_id = ?").bind(allianceId),
  db.prepare("DELETE FROM alliance_chests_opened WHERE chest_id IN (SELECT id FROM alliance_chests WHERE alliance_id = ?)").bind(allianceId),
  db.prepare("DELETE FROM alliance_chests WHERE alliance_id = ?").bind(allianceId),
];

/** Daily housekeeping: chests nobody can open any more, and the days before the last few. */
export const pruneTogether = async (db: Db, now: number): Promise<void> => {
  const cutoff = now - 2 * CHEST_KEPT_MS;
  await db.batch([
    db.prepare("DELETE FROM alliance_chests_opened WHERE chest_id NOT IN (SELECT id FROM alliance_chests WHERE at >= ?)").bind(cutoff),
    db.prepare("DELETE FROM alliance_chests WHERE at < ?").bind(cutoff),
    db.prepare("DELETE FROM alliance_days WHERE day < ?").bind(Math.floor(now / (24 * 60 * 60_000)) - 3),
  ]);
};
