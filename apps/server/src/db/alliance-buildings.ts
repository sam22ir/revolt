import {
  advance,
  addTroops,
  backgroundOfServer,
  allianceTerritoryOf,
  deliverWorkers,
  finishBuild,
  walkHome,
  donationMet,
  isAllianceBuildingId,
  mapResources,
  siteLevel,
  siteNeeds,
  workersWanted,
  ZERO_TROOPS,
  type AllianceBuildSite,
  type AllianceBuildings,
  type AllianceBuildingView,
  type BaseState,
  type MapPoint,
  type Resources,
  type TroopId,
  type Troops,
  type World,
} from "@revolt/rules";
import { loadBase, saveBaseStatement } from "./bases.ts";
import { loadServerZones, loadZones } from "./alliance-zones.ts";
import { endTogetherStatements, loadLessonPoints } from "./alliance-together.ts";
import type { Db, DbStatement } from "./db.ts";
import { loadWorld } from "./liberations.ts";

/** A batch that found its condition changed (an assertion row was inserted): nothing was written, so the caller re-reads. */
export const isAssertFailure = (e: unknown): boolean => e instanceof Error && /CHECK constraint failed/i.test(e.message);

/** Attempts before a busy alliance's write gives up. */
export const BUILD_ATTEMPTS = 3;

export interface WorkerMarch {
  readonly id: string;
  readonly allianceId: string;
  readonly building: string;
  readonly accountId: string;
  readonly troop: TroopId;
  readonly count: number;
  readonly departAt: number;
  readonly arriveAt: number;
  readonly delivered: boolean;
  /** The camp they came from; null for those sent before the map showed them. */
  readonly from: MapPoint | null;
}

interface BuildRow {
  readonly alliance_id: string;
  readonly building: string;
  readonly x: number;
  readonly y: number;
  readonly status: "building" | "done";
  readonly donated: string;
  readonly workers: number;
  readonly started_at: number;
  readonly completed_at: number | null;
  readonly level: number;
  readonly finish_at: number | null;
}

interface MarchRow {
  readonly id: string;
  readonly alliance_id: string;
  readonly building: string;
  readonly account_id: string;
  readonly troop: TroopId;
  readonly count: number;
  readonly depart_at: number;
  readonly arrive_at: number;
  readonly delivered: number;
  readonly from_x: number | null;
  readonly from_y: number | null;
}

/** The JSON of donated resources, always in the same key order, so a compare-and-set can match it. */
export const donatedJson = (r: Resources): string => JSON.stringify(mapResources((id) => r[id]));

const parseDonated = (raw: string): Resources => {
  const v = JSON.parse(raw) as Partial<Record<string, unknown>>;
  return mapResources((id) => {
    const n = v[id];
    return typeof n === "number" && Number.isFinite(n) && n >= 0 ? n : 0;
  });
};

const siteOf = (r: BuildRow): AllianceBuildSite | null =>
  isAllianceBuildingId(r.building)
    ? { building: r.building, x: r.x, y: r.y, donated: parseDonated(r.donated), workers: r.workers, startedAt: r.started_at, completedAt: r.completed_at, level: r.status === "done" ? Math.max(1, r.level) : r.level, finishAt: r.finish_at }
    : null;

const marchOf = (r: MarchRow): WorkerMarch => ({
  id: r.id,
  allianceId: r.alliance_id,
  building: r.building,
  accountId: r.account_id,
  troop: r.troop,
  count: r.count,
  departAt: r.depart_at,
  arriveAt: r.arrive_at,
  delivered: r.delivered === 1,
  from: r.from_x === null || r.from_y === null ? null : { x: r.from_x, y: r.from_y },
});

/** One alliance's buildings and treasury. `hq` comes from the map (the HQ lives there). */
export const loadBuildings = async (db: Db, allianceId: string, hq: MapPoint): Promise<AllianceBuildings> => {
  const t = await db.prepare("SELECT donation_points FROM alliance_treasury WHERE alliance_id = ?").bind(allianceId).first<{ donation_points: number }>();
  const rows = await db.prepare("SELECT * FROM alliance_buildings WHERE alliance_id = ? ORDER BY started_at, building").bind(allianceId).all<BuildRow>();
  return {
    hq,
    donationPoints: t?.donation_points ?? 0,
    builds: rows.results.map(siteOf).filter((s): s is AllianceBuildSite => s !== null),
    zones: await loadZones(db, allianceId),
    lessons: await loadLessonPoints(db, allianceId),
  };
};

/** The points an alliance has and the lesson its leader marked. */
export const loadTreasury = async (db: Db, allianceId: string): Promise<{ readonly points: number; readonly firstLesson: string | null }> => {
  const r = await db.prepare("SELECT donation_points, first_lesson FROM alliance_treasury WHERE alliance_id = ?").bind(allianceId).first<{ donation_points: number; first_lesson: string | null }>();
  return { points: r?.donation_points ?? 0, firstLesson: r?.first_lesson ?? null };
};

/** The level the alliance's academy works at; 0 without one. */
export const loadAcademyLevel = async (db: Db, allianceId: string): Promise<number> =>
  (await db.prepare("SELECT level FROM alliance_buildings WHERE alliance_id = ? AND building = 'academy'").bind(allianceId).first<{ level: number }>())?.level ?? 0;

export const firstLessonStatement = (db: Db, allianceId: string, lesson: string | null): DbStatement =>
  db
    .prepare("INSERT INTO alliance_treasury (alliance_id, donation_points, first_lesson) VALUES (?, 0, ?) ON CONFLICT (alliance_id) DO UPDATE SET first_lesson = excluded.first_lesson")
    .bind(allianceId, lesson);

/** Every alliance with an HQ on this server, with its buildings: what other alliances claim. */
export const loadServerBuildings = async (db: Db, server: string, hqs: ReadonlyMap<string, MapPoint>): Promise<Map<string, AllianceBuildings>> => {
  const treasury = await db
    .prepare("SELECT a.id, COALESCE(t.donation_points, 0) AS points FROM alliances a LEFT JOIN alliance_treasury t ON t.alliance_id = a.id WHERE a.server = ?")
    .bind(server)
    .all<{ id: string; points: number }>();
  const rows = await db.prepare("SELECT * FROM alliance_buildings WHERE server = ?").bind(server).all<BuildRow>();
  const zones = await loadServerZones(db, server);
  const out = new Map<string, AllianceBuildings>();
  for (const t of treasury.results) {
    const hq = hqs.get(t.id);
    if (hq === undefined) continue;
    const builds = rows.results.filter((r) => r.alliance_id === t.id).map(siteOf).filter((s): s is AllianceBuildSite => s !== null);
    out.set(t.id, { hq, donationPoints: t.points, builds, zones: zones.get(t.id) ?? [] });
  }
  return out;
};

export const loadWorkerMarches = async (db: Db, allianceId: string): Promise<WorkerMarch[]> => {
  const r = await db.prepare("SELECT * FROM alliance_worker_marches WHERE alliance_id = ? ORDER BY arrive_at, id").bind(allianceId).all<MarchRow>();
  return r.results.map(marchOf);
};

/** `expr` must give 1 when the write it follows took effect; anything else makes the batch roll back. */
const assertion = (db: Db, expr: string, ...binds: unknown[]): DbStatement =>
  db.prepare(`INSERT INTO batch_assert (ok) SELECT 0 WHERE COALESCE((${expr}), 0) != 1`).bind(...binds);

export const insertBuildStatement = (db: Db, allianceId: string, server: string, site: AllianceBuildSite): DbStatement =>
  db
    .prepare(
      `INSERT INTO alliance_buildings (alliance_id, server, building, x, y, status, donated, workers, started_at, completed_at)
       VALUES (?, ?, ?, ?, ?, 'building', ?, 0, ?, NULL)`,
    )
    .bind(allianceId, server, site.building, site.x, site.y, donatedJson(site.donated), site.startedAt);

/** A standing building goes back to being built, for its next level; only while it stands as it was read. */
export const raiseStatements = (db: Db, allianceId: string, site: AllianceBuildSite): DbStatement[] => [
  db
    .prepare("UPDATE alliance_buildings SET status = 'building', donated = ?, workers = 0, started_at = ?, finish_at = NULL, completed_at = NULL WHERE alliance_id = ? AND building = ? AND status = 'done' AND level = ?")
    .bind(donatedJson(site.donated), site.startedAt, allianceId, site.building, siteLevel(site)),
  assertion(db, "changes() = 1"),
];

/** Writes a build's donation in a compare-and-set on the donation it had. */
export const donationStatements = (db: Db, allianceId: string, site: AllianceBuildSite, before: Resources): DbStatement[] => [
  db
    .prepare("UPDATE alliance_buildings SET donated = ? WHERE alliance_id = ? AND building = ? AND donated = ?")
    .bind(donatedJson(site.donated), allianceId, site.building, donatedJson(before)),
  assertion(db, "SELECT donated = ? FROM alliance_buildings WHERE alliance_id = ? AND building = ?", donatedJson(site.donated), allianceId, site.building),
];

/** Adds donation points to the treasury (upserted). */
export const pointsStatement = (db: Db, allianceId: string, points: number): DbStatement =>
  db
    .prepare(
      `INSERT INTO alliance_treasury (alliance_id, donation_points) VALUES (?, ?)
       ON CONFLICT (alliance_id) DO UPDATE SET donation_points = donation_points + excluded.donation_points`,
    )
    .bind(allianceId, points);

/**
 * The points a won rally adds to its alliance's treasury. Two statements, in this order: the points only if the rally has no
 * win row yet, then the win row (only for an alliance that still exists). Replaying them adds the points once.
 */
export const rallyWinStatements = (db: Db, server: string, allianceId: string, rallyId: string, points: number, now: number): DbStatement[] => [
  db
    .prepare(
      `INSERT INTO alliance_treasury (alliance_id, donation_points) SELECT id, ? FROM alliances WHERE id = ? AND NOT EXISTS (SELECT 1 FROM alliance_rally_wins WHERE rally_id = ?)
       ON CONFLICT (alliance_id) DO UPDATE SET donation_points = donation_points + excluded.donation_points`,
    )
    .bind(points, allianceId, rallyId),
  db
    .prepare(
      `INSERT OR IGNORE INTO alliance_rally_wins (rally_id, server, alliance_id, points, won_at) SELECT ?, ?, id, ?, ? FROM alliances WHERE id = ?`,
    )
    .bind(rallyId, server, points, now, allianceId),
];

/** The donation points an alliance has earned (0 for none). */
export const loadDonationPoints = async (db: Db, allianceId: string): Promise<number> =>
  (await db.prepare("SELECT donation_points FROM alliance_treasury WHERE alliance_id = ?").bind(allianceId).first<{ donation_points: number }>())?.donation_points ?? 0;

/** Each of a batch's base writes, one state per account, with the version it was read at (a compare-and-set). */
export class BaseLedger {
  private readonly bases = new Map<string, { state: BaseState; version: number; dirty: boolean }>();

  private readonly worlds = new Map<string, World>();

  constructor(
    private readonly db: Db,
    private readonly now: number,
  ) {}

  /** The map the account's camp stands on. */
  async serverOf(accountId: string): Promise<string> {
    return (await this.db.prepare("SELECT server FROM accounts WHERE id = ?").bind(accountId).first<{ server: string }>())?.server ?? "";
  }

  /** The freed regions of the land the account's camp stands in: members of one alliance may live in different lands. */
  private async worldFor(accountId: string): Promise<World> {
    const server = await this.serverOf(accountId);
    const known = this.worlds.get(server);
    if (known !== undefined) return known;
    const world = await loadWorld(this.db, server);
    this.worlds.set(server, world);
    return world;
  }

  /** The account's base, brought up to `now`, or null if it has none. */
  async get(accountId: string): Promise<BaseState | null> {
    const cached = this.bases.get(accountId);
    if (cached !== undefined) return cached.state;
    const stored = await loadBase(this.db, accountId);
    if (stored === null) return null;
    this.bases.set(accountId, { state: advance(stored.state, this.now, await this.worldFor(accountId)), version: stored.version, dirty: false });
    return this.bases.get(accountId)?.state ?? null;
  }

  /** Changes the account's base (after `get`). False if it has none. */
  async change(accountId: string, fn: (s: BaseState) => BaseState): Promise<boolean> {
    const s = await this.get(accountId);
    const entry = this.bases.get(accountId);
    if (s === null || entry === undefined) return false;
    entry.state = fn(entry.state);
    entry.dirty = true;
    return true;
  }

  /** The statements that save every changed base, each followed by its assertion. */
  statements(): DbStatement[] {
    const out: DbStatement[] = [];
    for (const [accountId, e] of this.bases) {
      if (!e.dirty) continue;
      out.push(saveBaseStatement(this.db, accountId, e.state, e.version, this.now));
      out.push(assertion(this.db, "SELECT version = ? FROM bases WHERE account_id = ?", e.version + 1, accountId));
    }
    return out;
  }
}

const troopsOf = (troop: TroopId, count: number): Troops => {
  const t = { ...ZERO_TROOPS, [troop]: count };
  return t;
};

/** Sends a worker march's troops home to the sender's base. */
const sendHome = (ledger: BaseLedger, m: WorkerMarch): Promise<boolean> =>
  ledger.change(m.accountId, (s) => ({ ...s, troops: addTroops(s.troops, troopsOf(m.troop, m.count)) }));

export interface SettlePlan {
  readonly statements: DbStatement[];
  /** Whether a build changed (delivered, completed or returned troops). */
  readonly changed: boolean;
}

/**
 * Works out what is due: each arrival adds its strength to its build; the arrival that reaches the need starts the building, and when the
 * workers' time is up it stands and every march of its own sets out for home. A march whose build is gone (or that nobody needed) goes
 * home. Pure apart from reading the senders' bases.
 */
const planSettle = async (db: Db, allianceId: string, state: AllianceBuildings, marches: readonly WorkerMarch[], now: number): Promise<SettlePlan> => {
  const ledger = new BaseLedger(db, now);
  const removed = new Set<string>();
  const delivered: string[] = [];
  let s = state;
  const due = marches.filter((m) => !m.delivered && m.arriveAt <= now);
  const finishedBefore = new Set<string>(state.builds.filter((b) => b.completedAt !== null).map((b) => b.building));
  for (const m of due) {
    const site = s.builds.find((b) => b.building === m.building);
    const r = site !== undefined && site.completedAt === null ? deliverWorkers(s, m.building, m.count, m.arriveAt) : null;
    if (r === null || !r.ok) {
      await sendHome(ledger, m);
      removed.add(m.id);
      continue;
    }
    s = r.state;
    delivered.push(m.id);
  }
  for (const b of s.builds) s = finishBuild(s, b.building, now);
  const finishedNow = new Map(s.builds.filter((b) => b.completedAt !== null && !finishedBefore.has(b.building)).map((b) => [b.building as string, b]));
  const land = finishedNow.size === 0 ? "" : ((await db.prepare("SELECT server FROM alliances WHERE id = ?").bind(allianceId).first<{ server: string }>())?.server ?? "");
  for (const m of marches) {
    const site = finishedNow.get(m.building);
    if (removed.has(m.id) || site === undefined || site.completedAt === null) continue;
    const { from } = m;
    const finishedAt = site.completedAt;
    if (from === null) await sendHome(ledger, m);
    else {
      const overseas = land !== "" && (await ledger.serverOf(m.accountId)) !== land ? { overseas: backgroundOfServer(land) } : {};
      await ledger.change(m.accountId, (b) => walkHome(b, { ...overseas, id: m.id, building: m.building, site, from, troops: troopsOf(m.troop, m.count), departAt: m.departAt, arriveAt: m.arriveAt, finishedAt, now }));
    }
    removed.add(m.id);
  }
  const statements: DbStatement[] = [];
  let changed = false;
  for (const b of s.builds) {
    const before = state.builds.find((x) => x.building === b.building);
    if (before === undefined || (before.workers === b.workers && before.completedAt === b.completedAt)) continue;
    changed = true;
    const status = b.completedAt === null ? "building" : "done";
    statements.push(
      db
        .prepare("UPDATE alliance_buildings SET workers = ?, status = ?, completed_at = ?, level = ?, finish_at = ? WHERE alliance_id = ? AND building = ? AND workers = ? AND status = 'building'")
        .bind(b.workers, status, b.completedAt, siteLevel(b), b.finishAt ?? null, allianceId, b.building, before.workers),
    );
    statements.push(assertion(db, "changes() = 1"));
  }
  for (const id of delivered) {
    if (removed.has(id)) continue;
    statements.push(db.prepare("UPDATE alliance_worker_marches SET delivered = 1 WHERE id = ? AND delivered = 0").bind(id));
  }
  for (const id of removed) statements.push(db.prepare("DELETE FROM alliance_worker_marches WHERE id = ?").bind(id));
  statements.push(...ledger.statements());
  if (removed.size > 0) changed = true;
  return { statements, changed };
};

/**
 * Brings an alliance's builds up to `now`: due worker marches arrive, builds whose time is up stand and send their workers home, and
 * the changes commit in one batch. Returns true if anything changed. Reads never change state on their own, so this is
 * called by the requests that read or act on the alliance. A batch that lost a race is planned again.
 */
export const settleBuildings = async (db: Db, allianceId: string, hq: MapPoint, now: number): Promise<boolean> => {
  for (let attempt = 0; attempt < BUILD_ATTEMPTS; attempt++) {
    const state = await loadBuildings(db, allianceId, hq);
    const marches = await loadWorkerMarches(db, allianceId);
    if (!marches.some((m) => !m.delivered && m.arriveAt <= now) && !state.builds.some((b) => b.completedAt === null && (b.finishAt ?? Infinity) <= now)) return false;
    const plan = await planSettle(db, allianceId, state, marches, now);
    if (plan.statements.length === 0) return false;
    try {
      await db.batch(plan.statements);
      return plan.changed;
    } catch (e) {
      if (!isAssertFailure(e)) throw e;
    }
  }
  throw new Error(`alliance ${allianceId} buildings kept changing`);
};

/**
 * Statements that end every build of an alliance: its worker troops go home, its buildings are deleted. Used when the HQ
 * moves (buildings are lost) and when the alliance is disbanded.
 */
export const dismantleStatements = async (db: Db, allianceId: string, marches: readonly WorkerMarch[], buildingIds: readonly string[], now: number): Promise<DbStatement[]> => {
  const ledger = new BaseLedger(db, now);
  const out: DbStatement[] = [];
  for (const m of marches) {
    await sendHome(ledger, m);
    out.push(db.prepare("DELETE FROM alliance_worker_marches WHERE id = ?").bind(m.id));
  }
  for (const b of buildingIds) out.push(db.prepare("DELETE FROM alliance_buildings WHERE alliance_id = ? AND building = ?").bind(allianceId, b));
  out.push(...ledger.statements());
  return out;
};

/**
 * Statements that end everything an alliance has in buildings: worker troops go home, builds and the treasury are deleted.
 * Run in the same batch as the alliance's own deletion, so a disbanded alliance leaves no rows behind.
 */
export const endAllianceBuildingsStatements = async (db: Db, allianceId: string, now: number): Promise<DbStatement[]> => {
  const marches = await loadWorkerMarches(db, allianceId);
  const ids = (await db.prepare("SELECT building FROM alliance_buildings WHERE alliance_id = ?").bind(allianceId).all<{ building: string }>()).results.map((r) => r.building);
  return [
    ...(await dismantleStatements(db, allianceId, marches, ids, now)),
    db.prepare("DELETE FROM alliance_buildings WHERE alliance_id = ?").bind(allianceId),
    db.prepare("DELETE FROM alliance_treasury WHERE alliance_id = ?").bind(allianceId),
    db.prepare("DELETE FROM alliance_rally_wins WHERE alliance_id = ?").bind(allianceId),
    db.prepare("DELETE FROM alliance_zones WHERE alliance_id = ?").bind(allianceId),
    db.prepare("DELETE FROM alliance_lantern_wins WHERE alliance_id = ?").bind(allianceId),
    db.prepare("DELETE FROM alliance_lantern_raids WHERE alliance_id = ?").bind(allianceId),
    ...endTogetherStatements(db, allianceId),
  ];
};

/** Runs statements built by `plan` in one batch, planning again if a condition moved. */
export const commitPlanned = async (plan: () => Promise<DbStatement[]>, db: Db): Promise<void> => {
  for (let attempt = 0; attempt < BUILD_ATTEMPTS; attempt++) {
    const statements = await plan();
    if (statements.length === 0) return;
    try {
      await db.batch(statements);
      return;
    } catch (e) {
      if (!isAssertFailure(e)) throw e;
    }
  }
  throw new Error("alliance buildings kept changing");
};

/** The buildings and the territory as the alliance's members see them. Tiles are the HQ's and the linked buildings'. */
export const buildingViews = (state: AllianceBuildings, marches: readonly WorkerMarch[], viewerId: string): { buildings: AllianceBuildingView[]; territory: MapPoint[] } => {
  const territory = allianceTerritoryOf(state);
  const inactive = new Set(territory.inactive.map((b) => b.building));
  const buildings: AllianceBuildingView[] = state.builds.map((b) => {
    const need = siteNeeds(b, state.lessons);
    const onWay = marches.filter((m) => m.building === b.building && !m.delivered).reduce((n, m) => n + m.count, 0);
    return {
      x: b.x,
      y: b.y,
      building: b.building,
      status: b.completedAt === null ? "building" : "done",
      donated: { ...b.donated },
      donationNeed: { ...need.donation },
      workers: b.workers,
      workersNeed: need.workers,
      workersOnWay: onWay,
      active: !inactive.has(b.building),
      level: siteLevel(b),
      finishAt: b.finishAt ?? null,
      buildMs: need.ms,
      marches: marches.flatMap((m) => (m.building !== b.building || m.from === null ? [] : [{ id: m.id, mine: m.accountId === viewerId, count: m.count, from: m.from, departAt: m.departAt, arriveAt: m.arriveAt }])),
    };
  });
  const tiles = [...territory.tiles].map((k) => {
    const [x, y] = k.split(",").map(Number);
    return { x: x ?? 0, y: y ?? 0 };
  });
  return { buildings, territory: tiles };
};

/** Worker strength a build still wants, given the strength on the way. */
export const wantedWorkers = (site: AllianceBuildSite, marches: readonly WorkerMarch[]): number =>
  workersWanted(site, marches.filter((m) => m.building === site.building && !m.delivered).reduce((n, m) => n + m.count, 0));

/** Troops of one kind, as a whole table. */
export const troopsFor = troopsOf;
