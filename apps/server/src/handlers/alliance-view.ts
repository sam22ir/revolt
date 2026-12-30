import { loadWorld } from "../db/liberations.ts";
import type { Account } from "../db/accounts.ts";
import { findMembership, loadAllianceView, type Membership } from "../db/alliances.ts";
import { buildingViews, loadBuildings, loadDonationPoints, loadWorkerMarches, settleBuildings } from "../db/alliance-buildings.ts";
import { json } from "../http.ts";
import { allianceLevelFor, backgroundOfServer, CHESTS_PER_DAY, companionCount, missionDay, slotsFor, type AllianceView, type CompanionView, type MapPoint } from "@revolt/rules";
import type { HqPlace } from "../map/map-client.ts";
import { currentBase, type Ctx } from "./context.ts";
import { loadChests, loadDay, loadLessons, loadPerks } from "../db/alliance-together.ts";
import { bestEffort, viewerOf } from "./viewer.ts";

/** The HQ of an alliance on the player's server, or null. Best effort: a missing map answer reads as "no HQ yet". */
export const hqOfAlliance = async (ctx: Ctx, server: string, allianceId: string): Promise<HqPlace | null> => {
  let hq: HqPlace | null = null;
  await bestEffort("hq lookup", async () => {
    hq = await ctx.deps.map(ctx.env, server).hqOf(allianceId);
  });
  return hq;
};

/** Every alliance HQ on the server, by alliance id. */
export const hqsOfServer = async (ctx: Ctx, server: string): Promise<Map<string, MapPoint>> =>
  new Map((await ctx.deps.map(ctx.env, server).hqs()).map((h) => [h.allianceId, { x: h.x, y: h.y }]));

/** Tells the room's connected members that the alliance's buildings changed. */
export const notifyBuildings = (ctx: Ctx, allianceId: string): Promise<void> =>
  bestEffort("room notify", () => ctx.deps.room(ctx.env, allianceId).notify("buildings_changed"));

/**
 * The alliance as one of its members sees it: members, the HQ, and (when it has one) its buildings and territory. Reading
 * brings due builds up to date first, so a finished march shows as delivered without a separate request.
 */
export const viewOf = async (ctx: Ctx, account: Account, m: Membership): Promise<AllianceView> => {
  const place = await hqOfAlliance(ctx, account.server, m.allianceId);
  const hq: MapPoint | null = place === null ? null : { x: place.x, y: place.y };
  const view = await loadAllianceView(ctx.env.DB, m, account.id, hq);
  const points = await loadDonationPoints(ctx.env.DB, m.allianceId);
  const level = allianceLevelFor(points);
  if (place !== null && place.level !== level) await bestEffort("hq level", () => ctx.deps.map(ctx.env, account.server).setHqLevel(m.allianceId, level, ctx.now));
  const day = await loadDay(ctx.env.DB, account.id, missionDay(ctx.now, backgroundOfServer(account.server)));
  const [lessons, chests] = await Promise.all([loadLessons(ctx.env.DB, m.allianceId), loadChests(ctx.env.DB, account.id, ctx.now, CHESTS_PER_DAY - day.chests)]);
  const levels = {
    level, donationPoints: points, buildingSlots: slotsFor(level), lessons, chests,
    companions: await companionsOf(ctx, account, m, view.members.length),
    today: { gives: day.gives, sent: day.sent, chests: day.chests },
  };
  const together = async (): Promise<Pick<AllianceView, "perks">> => ({ perks: await loadPerks(ctx.env.DB, account.id) });
  if (hq === null) return { ...view, buildings: [], territory: [], ...levels, ...(await together()) };
  let changed = false;
  await bestEffort("buildings settle", async () => {
    changed = await settleBuildings(ctx.env.DB, await loadWorld(ctx.env.DB, account.server), m.allianceId, hq, ctx.now);
  });
  if (changed) await notifyBuildings(ctx, m.allianceId);
  const [state, marches] = await Promise.all([loadBuildings(ctx.env.DB, m.allianceId, hq), loadWorkerMarches(ctx.env.DB, m.allianceId)]);
  const { buildings, territory } = buildingViews(state, marches, account.id);
  return { ...view, buildings, territory, ...levels, ...(await together()) };
};

/** The computer-run camps that keep a small alliance company, as the map knows them. Best effort: none when the map cannot say. */
export const companionsOf = async (ctx: Ctx, account: Account, m: Membership, members: number): Promise<CompanionView[]> => {
  const count = companionCount(members);
  let found: CompanionView[] = [];
  if (count > 0) await bestEffort("companions", async () => {
    found = await ctx.deps.map(ctx.env, account.server).companions(viewerOf(account, m), count, ctx.now);
  });
  return found;
};

/** The response that carries the player's alliance (or null) after a change. */
export const okBody = async (ctx: Ctx, account: Account): Promise<{ ok: true; alliance: AllianceView | null; now: number }> => {
  const m = await findMembership(ctx.env.DB, account.id);
  return { ok: true, alliance: m === null ? null : await viewOf(ctx, account, m), now: ctx.now };
};

export const ok = async (ctx: Ctx, account: Account): Promise<Response> => json(await okBody(ctx, account));

/** As `ok`, with the player's camp after what it paid or sent. */
export const okWithBase = async (ctx: Ctx, account: Account): Promise<Response> => json({ ...(await okBody(ctx, account)), state: (await currentBase(ctx, account)).state });
