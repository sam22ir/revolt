import { backgroundOfServer, isBackgroundId, type BackgroundId, HANDLE_ALPHABET, HANDLE_LENGTH, playerNameKey } from "@revolt/rules";
import { isUniqueViolation, type Db, type DbStatement } from "./db.ts";

export interface Account {
  readonly id: string;
  readonly googleSub: string | null;
  readonly googleEmail: string | null;
  /** The world map the camp stands on. */
  readonly server: string;
  /** The land the player chose at the start: their buildings, heroes and story. */
  readonly home: BackgroundId;
  /** The land the camp stands in now (rules: src/lands.ts): kept up to date from its tile on the map. */
  readonly land: BackgroundId;
  /** Until when a camp abroad counts as held by its alliance's ground. */
  readonly shelterUntil: number;
  readonly landMovedAt: number | null;
  /** The player's public name: a random tag until they choose one. Unique per server (by `playerNameKey`). */
  readonly handle: string;
  /** When the player last chose their name; null while they still have the random handle. */
  readonly nameChangedAt: number | null;
}

export interface AccountRow {
  readonly id: string;
  readonly google_sub: string | null;
  readonly google_email: string | null;
  readonly server: string;
  readonly home: string | null;
  readonly land: string | null;
  readonly shelter_until: number;
  readonly land_moved_at: number | null;
  readonly handle: string;
  readonly name_changed_at: number | null;
}

const COLUMNS = "id, google_sub, google_email, server, home, land, shelter_until, land_moved_at, handle, name_changed_at";

/** The columns an account is read from, of the table `alias`. */
export const accountColumns = (alias: string): string => COLUMNS.split(",").map((c) => `${alias}.${c.trim()}`).join(", ");

const homeOf = (r: AccountRow): BackgroundId => (isBackgroundId(r.home) ? r.home : backgroundOfServer(r.server));

export const toAccount = (r: AccountRow): Account => ({
  id: r.id,
  googleSub: r.google_sub,
  googleEmail: r.google_email,
  server: r.server,
  home: homeOf(r),
  land: isBackgroundId(r.land) ? r.land : homeOf(r),
  shelterUntil: r.shelter_until,
  landMovedAt: r.land_moved_at,
  handle: r.handle,
  nameChangedAt: r.name_changed_at,
});

/** The server of accounts that name no background (the column default from migration 0004). */
export const DEFAULT_SERVER = "algeria-1";

export const insertAccount = (
  db: Db,
  a: { id: string; handle: string; now: number; server?: string; home?: BackgroundId; googleSub?: string; googleEmail?: string | null; importedM1?: boolean },
): DbStatement =>
  db
    .prepare("INSERT INTO accounts (id, created_at, google_sub, google_email, imported_m1, handle, handle_key, server, home) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)")
    .bind(a.id, a.now, a.googleSub ?? null, a.googleEmail ?? null, a.importedM1 === true ? 1 : 0, a.handle, playerNameKey(a.handle), a.server ?? DEFAULT_SERVER, a.home ?? backgroundOfServer(a.server ?? DEFAULT_SERVER));

/** A random handle from the tag alphabet (32^6, about a billion). */
export const newHandle = (): string => {
  const bytes = crypto.getRandomValues(new Uint8Array(HANDLE_LENGTH));
  return [...bytes].map((b) => HANDLE_ALPHABET[b % HANDLE_ALPHABET.length]).join("");
};

/** True if the error is the handle index refusing a duplicate (as opposed to the Google id, say). */
export const isHandleCollision = (e: unknown): boolean => isUniqueViolation(e) && e instanceof Error && /handle/i.test(e.message);

/** Runs `attempt` with a fresh handle, again with another if that handle was already taken. */
export const withNewHandle = async <T>(attempt: (handle: string) => Promise<T>): Promise<T> => {
  for (let i = 0; ; i++) {
    try {
      return await attempt(newHandle());
    } catch (e) {
      if (!isHandleCollision(e) || i >= 5) throw e;
    }
  }
};

export const findAccountById = async (db: Db, id: string): Promise<Account | null> => {
  const r = await db.prepare(`SELECT ${COLUMNS} FROM accounts WHERE id = ?`).bind(id).first<AccountRow>();
  return r === null ? null : toAccount(r);
};

/** The account with this public name on a server, or null. */
export const findAccountByHandle = async (db: Db, server: string, handle: string): Promise<Account | null> => {
  const r = await db.prepare("SELECT id FROM accounts WHERE server = ? AND handle = ?").bind(server, handle).first<{ id: string }>();
  return r === null ? null : findAccountById(db, r.id);
};

export const findAccountByGoogleSub = async (db: Db, sub: string): Promise<Account | null> => {
  const r = await db.prepare(`SELECT ${COLUMNS} FROM accounts WHERE google_sub = ?`).bind(sub).first<AccountRow>();
  return r === null ? null : toAccount(r);
};

/** Links Google to an account that has none yet. False if it was linked meanwhile. Throws on a taken `sub`. */
export const linkGoogle = async (db: Db, id: string, sub: string, email: string | null): Promise<boolean> => {
  const r = await db
    .prepare("UPDATE accounts SET google_sub = ?, google_email = ? WHERE id = ? AND google_sub IS NULL")
    .bind(sub, email, id)
    .run();
  return r.meta.changes === 1;
};

/**
 * Gives the account its chosen name. "taken" if another player on its server has the same `playerNameKey`; "stale"
 * if the account's name changed since `prevChangedAt` was read (a second rename racing this one). The caller checks
 * the name and the cooldown first.
 */
export const renameAccount = async (
  db: Db,
  a: { id: string; name: string; now: number; prevChangedAt: number | null },
): Promise<"ok" | "taken" | "stale"> => {
  try {
    const r = await db
      .prepare("UPDATE accounts SET handle = ?, handle_key = ?, name_changed_at = ? WHERE id = ? AND name_changed_at IS ?")
      .bind(a.name, playerNameKey(a.name), a.now, a.id, a.prevChangedAt)
      .run();
    return r.meta.changes === 1 ? "ok" : "stale";
  } catch (e) {
    if (isHandleCollision(e)) return "taken";
    throw e;
  }
};

/** When the account was created (epoch ms), or null for an unknown account. */
export const accountCreatedAt = async (db: Db, accountId: string): Promise<number | null> => {
  const r = await db.prepare("SELECT created_at FROM accounts WHERE id = ?").bind(accountId).first<{ created_at: number }>();
  return r === null ? null : r.created_at;
};

/** The camp was carried to another place: which land that is in, until when its alliance's ground shelters it, and when it moved. */
export const landedStatement = (db: Db, id: string, land: BackgroundId, shelterUntil: number, now: number): DbStatement =>
  db.prepare("UPDATE accounts SET land = ?, shelter_until = ?, land_moved_at = ? WHERE id = ?").bind(land, shelterUntil, now, id);

/** The land its tile lies in, when that is news (the map put it there: a new camp, or one that fled from the army). */
export const landStatement = (db: Db, id: string, land: BackgroundId): DbStatement => db.prepare("UPDATE accounts SET land = ? WHERE id = ?").bind(land, id);

export const shelterStatement = (db: Db, id: string, until: number): DbStatement => db.prepare("UPDATE accounts SET shelter_until = ? WHERE id = ?").bind(until, id);
