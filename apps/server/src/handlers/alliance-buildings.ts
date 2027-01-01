import {
  ALLIANCE_WORKER_TROOP,
  BUILD_CLEARANCE,
  buildingFootprint,
  canPerform,
  claimedTiles,
  campFootprint,
  npcFootprint,
  sightFootprint,
  siteFootprint,
  tentsFootprint,
  villageFootprint,
  donate,
  donationMet,
  footprintTiles,
  groundOk,
  hqFootprint,
  missionDay,
  NO_WORLD,
  raiseBuild,
  RESOURCE_IDS,
  sendCrew,
  sparksForDonation,
  startBuild,
  tileKey,
  type AllianceBlockReason,
  type AllianceBuildBlockReason,
  type BaseState,
  type Footprint,
  type MapPoint,
  type MapSnapshot,
  type MarchOrderBlockReason,
  type Resources,
  type TroopId,
} from "@revolt/rules";
import {
  BaseLedger,
  buildingsOf,
  commitPlanned,
  donationStatements,
  insertBuildStatement,
  loadServerBuildings,
  loadVillage,
  pointsStatement,
  raiseStatements,
  settledVillage,
  troopsFor,
  wantedWorkers,
  type Village,
} from "../db/alliance-buildings.ts";
import { isUniqueViolation } from "../db/db.ts";
import type { Membership } from "../db/alliances.ts";
import { serverTimeline } from "../era.ts";
import type { Account } from "../db/accounts.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticateMember, type Ctx } from "./context.ts";
import { hqOfAlliance, hqsOfServer, notifyBuildings, ok, okWithState } from "./alliance-view.ts";

/** The lagoon's tiles: nothing is built on the water. */
const lagoonTiles = (snap: MapSnapshot): string[] => {
  const flat = snap.geography?.lagoon ?? [];
  return Array.from({ length: flat.length / 2 }, (_, i) => tileKey(flat[i * 2]!, flat[i * 2 + 1]!));
};

/**
 * Tiles a build cannot take: every camp, post, resource site, village, sight and headquarters on the map, and every other alliance's building, with
 * the ground close round them; and the lagoon. The alliance's own headquarters and buildings are the rules' to keep clear (startBuild).
 */
const occupiedTiles = (snap: MapSnapshot): Set<string> => {
  const places: Footprint[] = [
    ...[...snap.bases, ...(snap.neighbours?.camps ?? [])].map(campFootprint),
    ...(snap.outposts ?? []).map(tentsFootprint),
    ...snap.npcs.map(npcFootprint),
    ...(snap.sites ?? []).map(siteFootprint),
    ...(snap.villages ?? []).map(villageFootprint),
    ...(snap.geography?.sights ?? []).map(sightFootprint),
    ...snap.hqs.filter((h) => !h.mine).map(hqFootprint),
    ...(snap.allied ?? []).filter((b) => !b.mine).map((b) => buildingFootprint(b.building, b)),
  ];
  return new Set([...lagoonTiles(snap), ...places.flatMap((f) => footprintTiles(f, BUILD_CLEARANCE)).map((t) => tileKey(t.x, t.y))]);
};

type Reason = AllianceBlockReason | AllianceBuildBlockReason | MarchOrderBlockReason | "too_many_marches";

const refuse = (ctx: Ctx, reason: Reason): Response => json({ ok: false, reason, now: ctx.now });

/** The member, their alliance's HQ, and its village as it stands now. Refusals are returned as a response, not thrown. */
interface Standing {
  readonly account: Account;
  readonly m: Membership;
  readonly hq: MapPoint;
  readonly village: Village;
}

const standing = async (ctx: Ctx): Promise<Standing | Response> => {
  const { account, membership: m } = await authenticateMember(ctx);
  if (m === null) return refuse(ctx, "not_member");
  const [hq, first] = await Promise.all([hqOfAlliance(ctx, m.allianceServer, m.allianceId), loadVillage(ctx.env.DB, m.allianceId)]);
  if (hq === null) return refuse(ctx, "no_hq");
  const { village } = await settledVillage(ctx.env.DB, m.allianceId, hq, ctx.now, first);
  return { account, m, hq, village };
};

const isStanding = (x: Standing | Response): x is Standing => !(x instanceof Response);

/** The village for an attempt of `commitPlanned`: as it was just read, or read again after a lost race. */
const fresh = (ctx: Ctx, s: Standing): (() => Promise<Village>) => {
  let first: Village | null = s.village;
  return async () => {
    const v = first ?? (await loadVillage(ctx.env.DB, s.m.allianceId));
    first = null;
    return v;
  };
};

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
  const [timeline, snap, all] = await Promise.all([
    serverTimeline(ctx.env, account.server, ctx.now),
    ctx.deps.map(ctx.env, m.allianceServer).peek(account.id, m.allianceId, ctx.now),
    hqsOfServer(ctx, m.allianceServer).then((hqs) => loadServerBuildings(db, m.allianceServer, hqs)),
  ]);
  const ground = footprintTiles(buildingFootprint(building, { x, y }));
  const occupied = occupiedTiles(snap);
  if (ground.some((t) => occupied.has(tileKey(t.x, t.y)))) return refuse(ctx, "tile_taken");
  const others = [...all].filter(([k]) => k !== m.allianceId).map(([, v]) => v);
  const r = startBuild(buildingsOf(s.village, hq), { actor: m.rank, era: timeline.era, building, x, y, now: ctx.now }, claimedTiles(others));
  if (!r.ok) return refuse(ctx, r.reason);
  if (!groundOk(snap.terrainSeed, buildingFootprint(building, { x, y }))) return refuse(ctx, "bad_tile");
  try {
    await db.batch([insertBuildStatement(db, m.allianceId, m.allianceServer, r.site)]);
  } catch (e) {
    if (!isUniqueViolation(e)) throw e;
    // The unique index on (server, x, y) is the race guard: someone else claimed the spot, or the kind is already built here.
    return refuse(ctx, e instanceof Error && /alliance_buildings\.alliance_id/.test(e.message) ? "already_built" : "tile_taken");
  }
  notifyBuildings(ctx, m.allianceId);
  return ok(ctx, account, m);
};

/** POST /v1/alliance/building/raise `{ building }` — the leader begins the next level of a standing building. It keeps working meanwhile. */
export const postBuildRaise = async (ctx: Ctx): Promise<Response> => {
  const building = id((await readJson(ctx.req)).building);
  const s = await standing(ctx);
  if (!isStanding(s)) return s;
  const { account, m, hq } = s;
  const db = ctx.env.DB;
  const village = fresh(ctx, s);
  let outcome: Reason | null = null;
  await commitPlanned(async () => {
    const r = raiseBuild(buildingsOf(await village(), hq), { actor: m.rank, building, now: ctx.now });
    outcome = r.ok ? null : r.reason;
    return r.ok ? raiseStatements(db, m.allianceId, r.site) : [];
  }, db);
  if (outcome !== null) return refuse(ctx, outcome);
  notifyBuildings(ctx, m.allianceId);
  return ok(ctx, account, m);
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
  const village = fresh(ctx, s);
  let outcome: Reason | null = null;
  let paid: BaseState | null = null;
  await commitPlanned(async () => {
    const ledger = new BaseLedger(db, ctx.now, { [account.id]: account.server });
    const [v, donor] = await Promise.all([village(), ledger.get(account.id)]);
    if (donor === null) throw new HttpError("not_found");
    const state = buildingsOf(v, hq);
    const r = donate(state, building, offer, donor.resources);
    if (!r.ok) {
      outcome = r.reason;
      return [];
    }
    const before = state.builds.find((b) => b.building === building);
    const after = r.state.builds.find((b) => b.building === building);
    if (before === undefined || after === undefined) throw new Error("donated build vanished");
    await ledger.change(account.id, (b) => sparksForDonation({ ...b, resources: r.donor }, RESOURCE_IDS.reduce((n, k) => n + r.accepted[k], 0), missionDay(ctx.now, account.home)));
    paid = await ledger.get(account.id);
    outcome = null;
    return [
      ...donationStatements(db, m.allianceId, after, before.donated),
      ...(r.state.donationPoints > state.donationPoints ? [pointsStatement(db, m.allianceId, r.state.donationPoints - state.donationPoints)] : []),
      ...ledger.statements(),
    ];
  }, db);
  if (outcome !== null || paid === null) return refuse(ctx, outcome ?? "nothing_offered");
  notifyBuildings(ctx, m.allianceId);
  return okWithState(ctx, account, m, paid);
};

/**
 * POST /v1/alliance/building/workers `{ building, count }` — a member's soldiers leave to build, once the supplies are in. They are a march
 * like any other: they take a place, and the map shows them on the way, at the site and on the way home. Modern era: trucks.
 * They never send more than find work there.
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
  const village = fresh(ctx, s);
  // Where they leave from is read once, before the write, so their way does not change between attempts. The headquarters when there is no camp yet.
  const [timeline, camp] = await Promise.all([serverTimeline(ctx.env, account.server, ctx.now), ctx.deps.map(ctx.env, account.server).baseOf(account.id)]);
  const from = camp ?? { x: hq.x, y: hq.y };
  const troop: TroopId = ALLIANCE_WORKER_TROOP[timeline.era];
  let outcome: Reason | null = null;
  let left: BaseState | null = null;
  await commitPlanned(async () => {
    const ledger = new BaseLedger(db, ctx.now, { [account.id]: account.server });
    const [v, base] = await Promise.all([village(), ledger.get(account.id)]);
    if (base === null) throw new HttpError("not_found");
    const no = (reason: Reason): [] => {
      outcome = reason;
      return [];
    };
    const site = v.builds.find((b) => b.building === building);
    if (site === undefined) return no("no_build");
    if (site.completedAt !== null) return no("build_done");
    if (!donationMet(site)) return no("not_ready");
    const wanted = wantedWorkers(site, v.crews);
    if (wanted === 0) return no("crew_full");
    const sent = Math.min(count, wanted);
    const march = crypto.randomUUID();
    const r = sendCrew(base, troopsFor(troop, sent), { id: march, building, site, from, now: ctx.now, world: NO_WORLD });
    if (!r.ok) return no(r.reason === "not_enough_fuel" || r.reason === "too_many_marches" ? r.reason : "not_enough_troops");
    await ledger.change(account.id, () => r.state);
    left = r.state;
    outcome = null;
    return [
      db
        .prepare(
          `INSERT INTO alliance_worker_marches (id, alliance_id, building, account_id, troop, count, depart_at, arrive_at, delivered, from_x, from_y)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)`,
        )
        .bind(march, m.allianceId, building, account.id, troop, sent, ctx.now, r.march.arriveAt, from.x, from.y),
      ...ledger.statements(),
    ];
  }, db);
  if (outcome !== null || left === null) return refuse(ctx, outcome ?? "no_build");
  notifyBuildings(ctx, m.allianceId);
  return okWithState(ctx, account, m, left);
};
