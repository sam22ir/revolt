import { isBaseState, migrateBaseState, parseGuideState, START_GUIDE, type BaseState, type GuideState } from "@revolt/rules";
import type { Db, DbStatement } from "./db.ts";

export interface StoredBase {
  readonly state: BaseState;
  readonly version: number;
  /** The guided opening's progress, saved with the base (one row, one version). */
  readonly guide: GuideState;
}

/** A new base. `guide` is the opening the account starts with: a new player gets the opening, an imported save has finished it. */
export const insertBase = (db: Db, accountId: string, state: BaseState, now: number, guide: GuideState = START_GUIDE): DbStatement =>
  db
    .prepare("INSERT INTO bases (account_id, state, version, updated_at, guide) VALUES (?, ?, 1, ?, ?)")
    .bind(accountId, JSON.stringify(state), now, JSON.stringify(guide));

export const loadBase = async (db: Db, accountId: string): Promise<StoredBase | null> => {
  const r = await db
    .prepare("SELECT state, version, guide FROM bases WHERE account_id = ?")
    .bind(accountId)
    .first<{ state: string; version: number; guide: string }>();
  if (r === null) return null;
  // Rows written before M3 have no barracks, troops or marches.
  const state = migrateBaseState(JSON.parse(r.state));
  if (!isBaseState(state)) throw new Error(`corrupt base for ${accountId}`);
  const raw = JSON.parse(r.guide) as { stage?: unknown; loot?: unknown } | null;
  const guide = parseGuideState(raw?.stage, raw?.loot);
  if (guide === null) throw new Error(`corrupt guide for ${accountId}`);
  return { state, version: r.version, guide };
};

/** Compare-and-set on `version`, as a statement for a batch. It changes no row if another write got there first. */
export const saveBaseStatement = (db: Db, accountId: string, state: BaseState, expectedVersion: number, now: number): DbStatement =>
  db
    .prepare("UPDATE bases SET state = ?, version = version + 1, updated_at = ? WHERE account_id = ? AND version = ?")
    .bind(JSON.stringify(state), now, accountId, expectedVersion);

/** Compare-and-set on `version`. False if another write got there first. */
export const saveBase = async (db: Db, accountId: string, state: BaseState, expectedVersion: number, now: number): Promise<boolean> => {
  const r = await saveBaseStatement(db, accountId, state, expectedVersion, now).run();
  return r.meta.changes === 1;
};

/** Saves a base and the guide's progress in one row write, under the same version check. False if another write got there first. */
export const saveBaseWithGuide = async (db: Db, accountId: string, state: BaseState, guide: GuideState, expectedVersion: number, now: number): Promise<boolean> => {
  const r = await db
    .prepare("UPDATE bases SET state = ?, guide = ?, version = version + 1, updated_at = ? WHERE account_id = ? AND version = ?")
    .bind(JSON.stringify(state), JSON.stringify(guide), now, accountId, expectedVersion)
    .run();
  return r.meta.changes === 1;
};
