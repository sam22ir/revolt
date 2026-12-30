import {
  allianceTerritoryOf,
  BACKGROUND_IDS,
  backgroundOfServer,
  checkLandMove,
  isBackgroundId,
  landMoveCost,
  landServer,
  SHELTER_GRACE_MS,
  subtractResources,
  worldServers,
  type AllianceBuildings,
  type BackgroundId,
  type LandBlockReason,
  type MapPoint,
  type WorldLandView,
} from "@revolt/rules";
import { findAccountByHandle, findAccountById, landedStatements, shelterStatement, type Account } from "../db/accounts.ts";
import { loadBuildings } from "../db/alliance-buildings.ts";
import { saveBase } from "../db/bases.ts";
import { csv, type Env } from "../env.ts";
import { HttpError, json, readJson } from "../http.ts";
import { accountView, authenticate, currentBase, type Ctx } from "./context.ts";
import { bestEffort, viewerFor } from "./viewer.ts";

/** The lands players may go to and start in. All of them where nothing is said (development, tests). */
export const openLands = (env: Env): readonly BackgroundId[] => (env.LANDS === undefined ? BACKGROUND_IDS : csv(env.LANDS).filter(isBackgroundId));

/** The land asked for with `?land=`, as its map in the player's world, or null for their own. */
export const landAsked = (ctx: Ctx, account: Account): string | null => {
  const land = new URL(ctx.req.url).searchParams.get("land");
  if (land === null) return null;
  if (!isBackgroundId(land) || !openLands(ctx.env).includes(land)) throw new HttpError("bad_request");
  const server = landServer(account.server, land);
  return server === account.server ? null : server;
};

/** GET /v1/lands — for a player who has no account yet: the lands they may start in. */
export const getLands = (ctx: Ctx): Promise<Response> => Promise.resolve(json({ open: openLands(ctx.env), now: ctx.now }));

/** GET /v1/world — the lands of the player's world: which are open, how many live there, how much of each is free. */
export const getWorld = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const servers = worldServers(account.server);
  const marks = servers.map(() => "?").join(", ");
  const count = async (sql: string): Promise<Map<string, number>> => new Map((await ctx.env.DB.prepare(sql).bind(...servers).all<{ server: string; n: number }>()).results.map((r) => [r.server, r.n]));
  const [camps, freed, halls] = [
    await count(`SELECT server, COUNT(*) AS n FROM accounts WHERE server IN (${marks}) GROUP BY server`),
    await count(`SELECT server, COUNT(DISTINCT region) AS n FROM liberations WHERE server IN (${marks}) AND until_at IS NULL GROUP BY server`),
    await count(`SELECT server, COUNT(*) AS n FROM alliances WHERE server IN (${marks}) GROUP BY server`),
  ];
  const open = openLands(ctx.env);
  const lands: WorldLandView[] = servers.map((server) => {
    const land = backgroundOfServer(server);
    return { land, open: open.includes(land), home: land === account.home, here: server === account.server, camps: camps.get(server) ?? 0, freed: freed.get(server) ?? 0, alliances: halls.get(server) ?? 0 };
  });
  return json({ lands, movedAt: account.landMovedAt, now: ctx.now });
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
 * POST /v1/land/move `{ land }` or `{ alliance: true }` — carries the whole camp to another land of the world, or onto the ground of the
 * player's alliance wherever that is. It costs supplies, everyone must be home, and the camp rests before the next move. The new place is
 * taken first and given back if the camp could not pay for it after all.
 */
export const postLandMove = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const { account } = await authenticate(ctx);
  const { viewer, membership } = await viewerFor(ctx, account);
  const refuse = (reason: LandBlockReason | "not_member"): Response => json({ ok: false, reason, now: ctx.now });
  let server: string;
  let tiles: MapPoint[] | null = null;
  if (body.alliance === true) {
    if (membership === null) return refuse("not_member");
    server = membership.allianceServer;
    const hq = await ctx.deps.map(ctx.env, server).hqOf(membership.allianceId);
    if (hq === null) return refuse("no_ground");
    tiles = groundOf(await loadBuildings(ctx.env.DB, membership.allianceId, hq));
  } else {
    if (!isBackgroundId(body.land)) throw new HttpError("bad_request");
    server = landServer(account.server, body.land);
    if (server === account.server) return refuse("same_land");
  }
  if (!openLands(ctx.env).includes(backgroundOfServer(server))) return refuse("land_closed");
  // Two players of one name cannot live in one land (names given before the lands were one world).
  if (server !== account.server && (await findAccountByHandle(ctx.env.DB, server, account.handle)) !== null) return refuse("name_there");
  const { state, version } = await currentBase(ctx, account);
  const blocked = checkLandMove(state, account.landMovedAt, ctx.now);
  if (blocked !== null) return refuse(blocked);
  const from = ctx.deps.map(ctx.env, account.server);
  const to = ctx.deps.map(ctx.env, server);
  const stood = await from.baseOf(account.id);
  const at = await to.settleAt(viewer, tiles, ctx.now);
  if (at === null) return refuse("no_room");
  const paid = { ...state, resources: subtractResources(state.resources, landMoveCost(state.levels.hq)) };
  if (!(await saveBase(ctx.env.DB, account.id, paid, version, ctx.now))) {
    if (server !== account.server) await to.removeAccounts([account.id], ctx.now);
    else if (stood !== null) await to.settleAt(viewer, [stood], ctx.now);
    return refuse("marches_out");
  }
  await ctx.env.DB.batch(landedStatements(ctx.env.DB, account.id, server, tiles === null ? 0 : ctx.now + SHELTER_GRACE_MS, ctx.now));
  if (server !== account.server) await bestEffort("old camp", () => from.removeAccounts([account.id], ctx.now));
  const moved = (await findAccountById(ctx.env.DB, account.id)) ?? account;
  return json({ ok: true, account: accountView(moved), state: (await currentBase(ctx, moved)).state, at, now: ctx.now });
};

/** The seed a land's map was made from. */
export const seedOf = async (ctx: Ctx, server: string): Promise<number> => (await ctx.deps.map(ctx.env, server).peek("", null, ctx.now)).terrainSeed;

/** Keeps the camp's shelter up to date from where it stands and its alliance's ground. Written at most once an hour, and only abroad. */
export const updateShelter = async (ctx: Ctx, account: Account, onGround: () => Promise<boolean>): Promise<void> => {
  if (backgroundOfServer(account.server) === account.home || account.shelterUntil > ctx.now + SHELTER_GRACE_MS - 60 * 60_000) return;
  if (await onGround()) await shelterStatement(ctx.env.DB, account.id, ctx.now + SHELTER_GRACE_MS).run();
};
