import {
  allianceTerritoryOf,
  BACKGROUND_IDS,
  checkExpedition,
  checkLandMove,
  parseTroops,
  recallExpedition,
  startExpedition,
  type BaseState,
  type ExpeditionBlockReason,
  isBackgroundId,
  isOnMap,
  landMoveCost,
  SHELTER_GRACE_MS,
  subtractResources,
  type AllianceBuildings,
  type BackgroundId,
  type LandBlockReason,
  type MapPoint,
} from "@revolt/rules";
import { findAccountById, landedStatement, landStatement, shelterStatement, type Account } from "../db/accounts.ts";
import { loadBuildings } from "../db/alliance-buildings.ts";
import { saveBase } from "../db/bases.ts";
import { csv, type Env } from "../env.ts";
import { HttpError, json, readJson } from "../http.ts";
import { accountView, authenticate, authenticateMember, currentBase, type Ctx } from "./context.ts";
import { bestEffort, viewerFor, viewerOf } from "./viewer.ts";

/** The lands players may go to and start in. All of them where nothing is said (development, tests). */
export const openLands = (env: Env): readonly BackgroundId[] => (env.LANDS === undefined ? BACKGROUND_IDS : csv(env.LANDS).filter(isBackgroundId));

/** GET /v1/lands — for a player who has no account yet: the lands they may start in. */
export const getLands = (ctx: Ctx): Promise<Response> => Promise.resolve(json({ open: openLands(ctx.env), now: ctx.now }));

/** Writes down which land the camp stands in when the map says another than the account does. */
export const noteLand = async (ctx: Ctx, account: Account, land: BackgroundId): Promise<void> => {
  if (land !== account.land) await landStatement(ctx.env.DB, account.id, land).run();
};

/** A tile of the map from a request's body. */
const tileOf = (body: Record<string, unknown>): MapPoint => {
  const { x, y } = body;
  if (typeof x !== "number" || typeof y !== "number" || !isOnMap(x, y)) throw new HttpError("bad_request");
  return { x, y };
};

/** The tiles of an alliance's ground, those nearest its headquarters first. */
const groundOf = (state: AllianceBuildings): MapPoint[] =>
  [...allianceTerritoryOf(state).tiles]
    .map((k) => {
      const [x, y] = k.split(",").map(Number);
      return { x: x ?? 0, y: y ?? 0 };
    })
    .sort((a, b) => Math.hypot(a.x - state.hq.x, a.y - state.hq.y) - Math.hypot(b.x - state.hq.x, b.y - state.hq.y));

/**
 * POST /v1/land/move `{ x, y }` or `{ alliance: true }` — carries the whole camp to another place on the map, in any land, or onto the ground of
 * the player's alliance. It costs supplies, everyone must be home, and the camp rests before the next move. The new place is taken first and
 * given back if the camp could not pay for it after all.
 */
export const postLandMove = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const { account } = await authenticate(ctx);
  const { viewer, membership } = await viewerFor(ctx, account);
  const refuse = (reason: LandBlockReason | "not_member"): Response => json({ ok: false, reason, now: ctx.now });
  const map = ctx.deps.map(ctx.env, account.server);
  let tiles: MapPoint[];
  if (body.alliance === true) {
    if (membership === null) return refuse("not_member");
    const hq = await map.hqOf(membership.allianceId);
    if (hq === null) return refuse("no_ground");
    tiles = groundOf(await loadBuildings(ctx.env.DB, membership.allianceId, hq));
  } else tiles = [tileOf(body)];
  const { state, version } = await currentBase(ctx, account);
  const blocked = checkLandMove(state, account.landMovedAt, ctx.now);
  if (blocked !== null) return refuse(blocked);
  const stood = await map.baseOf(account.id);
  const at = await map.settleAt(viewer, tiles, ctx.now);
  if (at === null) return refuse("no_room");
  const paid = { ...state, resources: subtractResources(state.resources, landMoveCost(state.levels.hq)) };
  if (!(await saveBase(ctx.env.DB, account.id, paid, version, ctx.now))) {
    if (stood !== null) await map.settleAt(viewer, [stood], ctx.now);
    return refuse("marches_out");
  }
  await landedStatement(ctx.env.DB, account.id, at.land, body.alliance === true ? ctx.now + SHELTER_GRACE_MS : 0, ctx.now).run();
  const moved = (await findAccountById(ctx.env.DB, account.id)) ?? account;
  return json({ ok: true, account: accountView(moved), state: (await currentBase(ctx, moved)).state, at: { x: at.x, y: at.y }, now: ctx.now });
};

/** POST /v1/expedition `{ x, y, troops }` — sends fighters to camp far from home. The tents take their place first, and give it back if the camp could not send them after all. */
export const postExpedition = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const { account, membership } = await authenticateMember(ctx);
  const troops = parseTroops(body.troops);
  if (troops === null) throw new HttpError("bad_request");
  const tile = tileOf(body);
  const { state, version, world } = await currentBase(ctx, account);
  const refuse = (reason: LandBlockReason | ExpeditionBlockReason, now: BaseState = state): Response => json({ ok: false, reason, state: now, now: ctx.now });
  const blocked = checkExpedition(state, troops);
  if (blocked !== null) return refuse(blocked);
  const map = ctx.deps.map(ctx.env, account.server);
  const [at, camp] = await Promise.all([map.pitch(viewerOf(account, membership), tile, ctx.now), map.baseOf(account.id)]);
  if (at === null) return refuse("no_room");
  const from = camp ?? at;
  const march = `tents:${crypto.randomUUID()}`;
  const sent = startExpedition(state, at, troops, ctx.now, world, from, march);
  if (!sent.ok || !(await saveBase(ctx.env.DB, account.id, sent.state, version, ctx.now))) {
    await map.strike(account.id, ctx.now);
    if (!sent.ok) return refuse(sent.reason, sent.state);
    throw new HttpError("conflict");
  }
  const trip = sent.state.expedition;
  if (trip !== undefined) await bestEffort("tents out", () => map.walkTents(account.id, { id: march, from, to: { x: at.x, y: at.y }, troops, departAt: trip.sentAt, arriveAt: trip.arriveAt, home: false }, ctx.now));
  return json({ ok: true, state: sent.state, now: ctx.now });
};

/** POST /v1/expedition/home — takes the tents down; the fighters walk home. */
export const postExpeditionHome = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const { state, version, world } = await currentBase(ctx, account);
  const march = `tents:${crypto.randomUUID()}`;
  const back = recallExpedition(state, ctx.now, world, march);
  if (!back.ok) return json({ ok: false, reason: back.reason, state: back.state, now: ctx.now });
  if (!(await saveBase(ctx.env.DB, account.id, back.state, version, ctx.now))) throw new HttpError("conflict");
  const map = ctx.deps.map(ctx.env, account.server);
  const trip = back.state.expedition;
  await bestEffort("tents down", async () => {
    const to = trip?.from ?? (await map.baseOf(account.id));
    if (trip?.homeAt === undefined || to === null) await map.strike(account.id, ctx.now);
    else await map.walkTents(account.id, { id: march, from: trip.at, to, troops: trip.troops, departAt: trip.sentAt, arriveAt: trip.homeAt, home: true }, ctx.now);
  });
  return json({ ok: true, state: back.state, now: ctx.now });
};

/** Keeps the camp's shelter up to date from where it stands and its alliance's ground. Written at most once an hour, and only abroad. */
export const updateShelter = async (ctx: Ctx, account: Account, onGround: () => Promise<boolean>): Promise<void> => {
  if (account.land === account.home || account.shelterUntil > ctx.now + SHELTER_GRACE_MS - 60 * 60_000) return;
  if (await onGround()) await shelterStatement(ctx.env.DB, account.id, ctx.now + SHELTER_GRACE_MS).run();
};
