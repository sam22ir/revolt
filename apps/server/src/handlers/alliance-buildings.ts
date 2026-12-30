import {
  ALLIANCE_WORKER_TROOP,
  BASE_SPAN,
  clearTiles,
  canPerform,
  checkTransport,
  claimedTiles,
  donate,
  donationMet,
  landingTile,
  marchFuelCost,
  SAIL_MS,
  raiseBuild,
  missionDay,
  RESOURCE_IDS,
  sparksForDonation,
  startBuild,
  tileKey,
  travelMs,
  workersWanted,
  subtractTroops,
  type AllianceBlockReason,
  type AllianceBuildBlockReason,
  type MapPoint,
  type MapSnapshot,
  type Resources,
  type TroopId,
} from "@revolt/rules";
import {
  BaseLedger,
  commitPlanned,
  donationStatements,
  insertBuildStatement,
  loadBuildings,
  loadServerBuildings,
  loadWorkerMarches,
  pointsStatement,
  raiseStatements,
  settleBuildings,
  troopsFor,
  wantedWorkers,
} from "../db/alliance-buildings.ts";
import { isUniqueViolation } from "../db/db.ts";
import { findMembership, type Membership } from "../db/alliances.ts";
import { serverTimeline } from "../era.ts";
import { loadWorld } from "../db/liberations.ts";
import type { Account } from "../db/accounts.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";
import { hqOfAlliance, hqsOfServer, notifyBuildings, ok, okWithBase } from "./alliance-view.ts";
import { seedOf } from "./lands.ts";
import { viewerFor } from "./viewer.ts";

/** Tiles a build cannot take: every camp, post, resource site, village and headquarters on the map, and the ground close round them. */
const occupiedTiles = (snap: MapSnapshot): Set<string> =>
  new Set([...[...snap.bases, ...(snap.neighbours?.camps ?? [])].flatMap((p) => clearTiles(p, BASE_SPAN)), ...[...snap.npcs, ...snap.hqs, ...(snap.sites ?? []), ...(snap.villages ?? [])].flatMap((p) => clearTiles(p))]);

type Reason = AllianceBlockReason | AllianceBuildBlockReason;

const refuse = (ctx: Ctx, reason: Reason): Response => json({ ok: false, reason, now: ctx.now });

/** The member, their alliance's HQ, and the world. Refusals are returned as a response, not thrown. */
interface Standing {
  readonly account: Account;
  readonly m: Membership;
  readonly hq: MapPoint;
}

const standing = async (ctx: Ctx): Promise<Standing | Response> => {
  const { account } = await authenticate(ctx);
  const m = await findMembership(ctx.env.DB, account.id);
  if (m === null) return refuse(ctx, "not_member");
  const hq = await hqOfAlliance(ctx, m.allianceServer, m.allianceId);
  if (hq === null) return refuse(ctx, "no_hq");
  return { account, m, hq };
};

const isStanding = (x: Standing | Response): x is Standing => !(x instanceof Response);

const id = (v: unknown): string => {
  if (typeof v !== "string" || v.length === 0 || v.length > 64) throw new HttpError("bad_request");
  return v;
};

const tile = (v: unknown): number => {
  if (typeof v !== "number" || !Number.isInteger(v)) throw new HttpError("bad_request");
  return v;
};

/** POST /v1/alliance/building/start `{ building, x, y }` — the leader starts a build on a spot inside the territory. */
export const postBuildStart = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const building = id(body.building);
  const x = tile(body.x);
  const y = tile(body.y);
  const s = await standing(ctx);
  if (!isStanding(s)) return s;
  const { account, m, hq } = s;
  if (!canPerform(m.rank, "start_build")) return refuse(ctx, "no_permission");
  const db = ctx.env.DB;
  const world = await loadWorld(db, account.server);
  const era = (await serverTimeline(ctx.env, account.server, ctx.now)).era;
  const snap = await ctx.deps.map(ctx.env, m.allianceServer).peek(account.id, m.allianceId, ctx.now);
  if (occupiedTiles(snap).has(tileKey(x, y))) return refuse(ctx, "tile_taken");
  await settleBuildings(db, m.allianceId, hq, ctx.now);
  const all = await loadServerBuildings(db, m.allianceServer, await hqsOfServer(ctx, m.allianceServer));
  const own = all.get(m.allianceId) ?? (await loadBuildings(db, m.allianceId, hq));
  const others = [...all].filter(([k]) => k !== m.allianceId).map(([, v]) => v);
  const r = startBuild(own, { actor: m.rank, era, building, x, y, now: ctx.now }, claimedTiles(others));
  if (!r.ok) return refuse(ctx, r.reason);
  try {
    await db.batch([insertBuildStatement(db, m.allianceId, m.allianceServer, r.site)]);
  } catch (e) {
    if (!isUniqueViolation(e)) throw e;
    // The unique index on (server, x, y) is the race guard: someone else claimed the spot, or the kind is already built here.
    return refuse(ctx, e instanceof Error && /alliance_buildings\.alliance_id/.test(e.message) ? "already_built" : "tile_taken");
  }
  await notifyBuildings(ctx, m.allianceId);
  return ok(ctx, account);
};

/** POST /v1/alliance/building/raise `{ building }` — the leader begins the next level of a standing building. It keeps working meanwhile. */
export const postBuildRaise = async (ctx: Ctx): Promise<Response> => {
  const building = id((await readJson(ctx.req)).building);
  const s = await standing(ctx);
  if (!isStanding(s)) return s;
  const { account, m, hq } = s;
  const db = ctx.env.DB;
  await settleBuildings(db, m.allianceId, hq, ctx.now);
  let outcome: Reason | null = null;
  await commitPlanned(async () => {
    const r = raiseBuild(await loadBuildings(db, m.allianceId, hq), { actor: m.rank, building, now: ctx.now });
    outcome = r.ok ? null : r.reason;
    return r.ok ? raiseStatements(db, m.allianceId, r.site) : [];
  }, db);
  if (outcome !== null) return refuse(ctx, outcome);
  await notifyBuildings(ctx, m.allianceId);
  return ok(ctx, account);
};

/** The donation offer: resource amounts only, anything else is malformed. */
export const offerOf = (v: unknown): Partial<Resources> => {
  if (typeof v !== "object" || v === null || Array.isArray(v)) throw new HttpError("bad_request");
  const out: Partial<Record<string, number>> = {};
  for (const [k, n] of Object.entries(v)) {
    if (typeof n !== "number") throw new HttpError("bad_request");
    out[k] = n;
  }
  return out as Partial<Resources>;
};

/**
 * POST /v1/alliance/building/donate `{ building, offer: { food, materiel, ... } }` — any member donates from their base.
 * The offer is clamped to what the build still needs and to what the donor holds; the base and the build change together.
 */
export const postBuildDonate = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const building = id(body.building);
  const offer = offerOf(body.offer);
  const s = await standing(ctx);
  if (!isStanding(s)) return s;
  const { account, m, hq } = s;
  const db = ctx.env.DB;
  const world = await loadWorld(db, account.server);
  await settleBuildings(db, m.allianceId, hq, ctx.now);
  let outcome: Reason | null = null;
  await commitPlanned(async () => {
    const ledger = new BaseLedger(db, ctx.now);
    const state = await loadBuildings(db, m.allianceId, hq);
    const donor = await ledger.get(account.id);
    if (donor === null) throw new HttpError("not_found");
    const r = donate(state, building, offer, donor.resources);
    if (!r.ok) {
      outcome = r.reason;
      return [];
    }
    const before = state.builds.find((b) => b.building === building);
    const after = r.state.builds.find((b) => b.building === building);
    if (before === undefined || after === undefined) throw new Error("donated build vanished");
    await ledger.change(account.id, (b) => sparksForDonation({ ...b, resources: r.donor }, RESOURCE_IDS.reduce((n, k) => n + r.accepted[k], 0), missionDay(ctx.now, account.home)));
    outcome = null;
    return [
      ...donationStatements(db, m.allianceId, after, before.donated),
      ...(r.state.donationPoints > state.donationPoints ? [pointsStatement(db, m.allianceId, r.state.donationPoints - state.donationPoints)] : []),
      ...ledger.statements(),
    ];
  }, db);
  if (outcome !== null) return refuse(ctx, outcome);
  await notifyBuildings(ctx, m.allianceId);
  return okWithBase(ctx, account);
};

/**
 * Where a member's troops leave from, and how long the sea takes them: their camp when it stands in the alliance's land, else that land's
 * landing place after the crossing. The headquarters when they have no camp yet. Read once, before the write, so the travel time does not
 * change between attempts.
 */
const originOf = async (ctx: Ctx, account: Account, allianceServer: string, fallback: MapPoint): Promise<{ at: MapPoint; sail: number }> => {
  if (account.server !== allianceServer) return { at: landingTile(await seedOf(ctx, allianceServer)), sail: SAIL_MS };
  const { viewer } = await viewerFor(ctx, account);
  const snap = await ctx.deps.map(ctx.env, account.server).view(viewer, ctx.now);
  return { at: snap.bases.find((b) => b.mine) ?? fallback, sail: 0 };
};

/**
 * POST /v1/alliance/building/workers `{ building, count }` — a member sends worker troops to a build whose donation is in.
 * Colonial era: infantry. Modern era: trucks. The troops leave the base now and count as worker strength on arrival.
 * They never send more than the build still wants.
 */
export const postBuildWorkers = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const building = id(body.building);
  const count = tile(body.count);
  if (count <= 0) return refuse(ctx, "bad_amount");
  const s = await standing(ctx);
  if (!isStanding(s)) return s;
  const { account, m, hq } = s;
  const db = ctx.env.DB;
  const world = await loadWorld(db, account.server);
  const era = (await serverTimeline(ctx.env, account.server, ctx.now)).era;
  const troop: TroopId = ALLIANCE_WORKER_TROOP[era];
  await settleBuildings(db, m.allianceId, hq, ctx.now);
  const { at: origin, sail } = await originOf(ctx, account, m.allianceServer, hq);
  let outcome: Reason | null = null;
  let sent = 0;
  await commitPlanned(async () => {
    const state = await loadBuildings(db, m.allianceId, hq);
    const marches = await loadWorkerMarches(db, m.allianceId);
    const site = state.builds.find((b) => b.building === building);
    if (site === undefined) {
      outcome = "no_build";
      return [];
    }
    if (site.completedAt !== null) {
      outcome = "build_done";
      return [];
    }
    if (!donationMet(site)) {
      outcome = "not_ready";
      return [];
    }
    const wanted = wantedWorkers(site, marches);
    if (wanted === 0) {
      outcome = "nothing_offered";
      return [];
    }
    const ledger = new BaseLedger(db, ctx.now);
    const base = await ledger.get(account.id);
    if (base === null) throw new HttpError("not_found");
    sent = Math.min(count, wanted);
    const troops = troopsFor(troop, sent);
    // The same rule as a march: trucks burn fuel when they leave, and the troops must be at home.
    const reason = checkTransport(base, troops);
    if (reason !== null) {
      outcome = reason === "not_enough_fuel" ? "not_enough_fuel" : "not_enough_troops";
      return [];
    }
    await ledger.change(account.id, (b) => ({
      ...b,
      troops: subtractTroops(b.troops, troops),
      resources: { ...b.resources, fuel: b.resources.fuel - marchFuelCost(troops) },
    }));
    const arriveAt = ctx.now + sail + travelMs(origin, site, troops);
    outcome = null;
    return [
      db
        .prepare(
          `INSERT INTO alliance_worker_marches (id, alliance_id, building, account_id, troop, count, depart_at, arrive_at, delivered, from_x, from_y)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)`,
        )
        .bind(crypto.randomUUID(), m.allianceId, building, account.id, troop, sent, ctx.now + sail, arriveAt, origin.x, origin.y),
      ...ledger.statements(),
    ];
  }, db);
  if (outcome !== null) return refuse(ctx, outcome);
  await notifyBuildings(ctx, m.allianceId);
  return okWithBase(ctx, account);
};
