import type { Db, DbStatement } from "../src/db/db.ts";

/**
 * Counts how often a request has to wait for the database (or for the map's object), one wait after the other: on the live server each of
 * them is a trip over the network, and their number is what the player feels. Calls made side by side count once.
 */
export interface Trips {
  readonly db: Db;
  /** Wait like a call to another Durable Object. */
  readonly trip: () => Promise<void>;
  count: number;
  /** How many calls were made in all. */
  calls: number;
}

/** Waiting longer never joins what follows: whoever needs an answer first has not asked yet. */
const QUIET_MS = 8;

export const countTrips = (inner: Db): Trips => {
  let waiting: (() => void)[] = [];
  let pumping = false;
  // Released once nobody has asked for anything for a few ms: those asked for together travel together. Turns of the event loop would not
  // do: one that first hashes its token does so on another thread, and a busy machine lets many turns pass meanwhile.
  const pump = (seen: number): void => {
    if (waiting.length > seen) {
      setTimeout(() => pump(waiting.length), QUIET_MS);
      return;
    }
    const go = waiting;
    waiting = [];
    pumping = false;
    t.count++;
    for (const resolve of go) resolve();
  };
  const trip = (): Promise<void> => {
    t.calls++;
    return new Promise((resolve) => {
      waiting.push(resolve);
      if (!pumping) {
        pumping = true;
        setTimeout(() => pump(waiting.length), QUIET_MS);
      }
    });
  };
  const originals = new WeakMap<DbStatement, DbStatement>();
  const wrap = (s: DbStatement): DbStatement => {
    const w: DbStatement = {
      bind: (...v) => wrap(s.bind(...v)),
      first: async <T>() => (await trip(), s.first<T>()),
      run: async () => (await trip(), s.run()),
      all: async <T>() => (await trip(), s.all<T>()),
    };
    originals.set(w, s);
    return w;
  };
  const t: Trips = {
    count: 0,
    calls: 0,
    trip,
    db: { prepare: (sql) => wrap(inner.prepare(sql)), batch: async (list) => (await trip(), inner.batch(list.map((s) => originals.get(s) ?? s))) },
  };
  return t;
};
