import { loadWorld } from "../db/liberations.ts";
import type { Account } from "../db/accounts.ts";
import { findMembership, loadAllianceView, type Membership } from "../db/alliances.ts";
import { buildingViews, loadBuildings, loadTreasury, loadWorkerMarches, settleBuildings } from "../db/alliance-buildings.ts";
import { lanternRaidView, settleLanterns } from "../db/alliance-lanterns.ts";
import { json } from "../http.ts";
import { allianceLevelFor, backgroundOfServer, CHESTS_PER_DAY, companionCount, lanternCap, missionDay, rallyCap, slotsFor, type AllianceView, type CompanionView, type MapPoint } from "@revolt/rules";
import type { HqPlace } from "../map/map-client.ts";
import { currentBase, type Ctx } from "./context.ts";
import { loadChests, loadDay, loadLessons, loadPerks } from "../db/alliance-together.ts";
import { updateShelter } from "./lands.ts";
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
  const place = await hqOfAlliance(ctx, m.allianceServer, m.allianceId);
  const hq: MapPoint | null = place === null ? null : { x: place.x, y: place.y };
  const view = await loadAllianceView(ctx.env.DB, m, account.id, hq);
  const background = account.home;
  const { points, firstLesson } = await loadTreasury(ctx.env.DB, m.allianceId);
  const level = allianceLevelFor(points);
  const lessons = await loadLessons(ctx.env.DB, m.allianceId);
  const places = rallyCap(lessons);
  if (place !== null && (place.level !== level || place.rallyPlaces !== places)) await bestEffort("hq level", () => ctx.deps.map(ctx.env, m.allianceServer).setHqLevel(m.allianceId, level, places, ctx.now));
  // Buildings and visits of the army first: a post that was held leaves a chest.
  let changed = false;
  if (hq !== null)
    await bestEffort("buildings settle", async () => {
      changed = await settleBuildings(ctx.env.DB, m.allianceId, hq, ctx.now);
      changed = (await settleLanterns(ctx.env.DB, m.allianceId, hq, background, ctx.now)) || changed;
    });
  if (changed) await notifyBuildings(ctx, m.allianceId);
  const today = missionDay(ctx.now, background);
  const day = await loadDay(ctx.env.DB, account.id, today);
  const chests = await loadChests(ctx.env.DB, account.id, ctx.now, CHESTS_PER_DAY - day.chests);
  const levels = {
    land: backgroundOfServer(m.allianceServer),
    level, donationPoints: points, buildingSlots: slotsFor(level), lanternSlots: lanternCap(level, lessons), firstLesson, lessons, chests,
    companions: await companionsOf(ctx, account, m, view.members.length),
    today: { day: today, gives: day.gives, sent: day.sent, chests: day.chests },
  };
  const together = async (): Promise<Pick<AllianceView, "perks">> => ({ perks: await loadPerks(ctx.env.DB, account.id) });
  if (hq === null) return { ...view, buildings: [], territory: [], ...levels, ...(await together()) };
  const [state, marches] = await Promise.all([loadBuildings(ctx.env.DB, m.allianceId, hq), loadWorkerMarches(ctx.env.DB, m.allianceId)]);
  const { buildings, territory } = buildingViews(state, marches, account.id);
  await bestEffort("shelter", () => updateShelter(ctx, account, async () => {
    if (account.server !== m.allianceServer) return false;
    const camp = await ctx.deps.map(ctx.env, account.server).baseOf(account.id);
    return camp !== null && territory.some((t) => t.x === camp.x && t.y === camp.y);
  }));
  const raid = await lanternRaidView(ctx.env.DB, m.allianceId, state, background, ctx.now);
  return { ...view, buildings, territory, raid, ...levels, ...(await together()) };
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
