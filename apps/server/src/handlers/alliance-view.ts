import { loadWorld } from "../db/liberations.ts";
import type { Account } from "../db/accounts.ts";
import { findMembership, loadAllianceView, type Membership } from "../db/alliances.ts";
import { buildingViews, loadBuildings, loadDonationPoints, loadWorkerMarches, settleBuildings } from "../db/alliance-buildings.ts";
import { json } from "../http.ts";
import { allianceLevelFor, slotsFor, type AllianceView, type MapPoint } from "@revolt/rules";
import type { Ctx } from "./context.ts";
import { bestEffort } from "./viewer.ts";

/** The HQ of an alliance on the player's server, or null. Best effort: a missing map answer reads as "no HQ yet". */
export const hqOfAlliance = async (ctx: Ctx, server: string, allianceId: string): Promise<MapPoint | null> => {
  let hq: MapPoint | null = null;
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
  const hq = await hqOfAlliance(ctx, account.server, m.allianceId);
  const view = await loadAllianceView(ctx.env.DB, m, account.id, hq);
  const points = await loadDonationPoints(ctx.env.DB, m.allianceId);
  const level = allianceLevelFor(points);
  const levels = { level, donationPoints: points, buildingSlots: slotsFor(level) };
  if (hq === null) return { ...view, buildings: [], territory: [], ...levels };
  let changed = false;
  await bestEffort("buildings settle", async () => {
    changed = await settleBuildings(ctx.env.DB, await loadWorld(ctx.env.DB, account.server), m.allianceId, hq, ctx.now);
  });
  if (changed) await notifyBuildings(ctx, m.allianceId);
  const [state, marches] = await Promise.all([loadBuildings(ctx.env.DB, m.allianceId, hq), loadWorkerMarches(ctx.env.DB, m.allianceId)]);
  const { buildings, territory } = buildingViews(state, marches);
  return { ...view, buildings, territory, ...levels };
};

/** The response that carries the player's alliance (or null) after a change. */
export const okBody = async (ctx: Ctx, account: Account): Promise<{ ok: true; alliance: AllianceView | null; now: number }> => {
  const m = await findMembership(ctx.env.DB, account.id);
  return { ok: true, alliance: m === null ? null : await viewOf(ctx, account, m), now: ctx.now };
};

export const ok = async (ctx: Ctx, account: Account): Promise<Response> => json(await okBody(ctx, account));
