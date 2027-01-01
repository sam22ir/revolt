import type { Account } from "../db/accounts.ts";
import { findMembership, memberViewOf, membersStatement, type MemberRow, type Membership } from "../db/alliances.ts";
import { buildingsOf, buildingViews, loadVillage, settledVillage, villageOf, villageReads } from "../db/alliance-buildings.ts";
import { readAll } from "../db/db.ts";
import { lanternRaidView, settleLanterns } from "../db/alliance-lanterns.ts";
import { json } from "../http.ts";
import { allianceLevelFor, alliancePerks, CHESTS_PER_DAY, companionCount, lanternCap, memberCap, missionDay, rallyCap, siteLevel, slotsFor, type AllianceBuildSite, type AllianceView, type BaseState, type CompanionView, type MapPoint } from "@revolt/rules";
import { buildingsKey, type HqPlace } from "../map/map-client.ts";
import type { Ctx } from "./context.ts";
import { allLessons, chestsOf, chestsStatement, dayOf, dayStatement, loadChests, type AllianceDay, type ChestRow } from "../db/alliance-together.ts";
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
export const notifyBuildings = (ctx: Ctx, allianceId: string): void => ctx.later("room notify", () => ctx.deps.room(ctx.env, allianceId).notify("buildings_changed"));

/**
 * The alliance as one of its members sees it: members, the HQ, and (when it has one) its buildings and territory. Reading
 * brings due builds up to date first, so a finished march shows as delivered without a separate request. Everything it is made of is
 * read in one trip: the page opens, and every button on it answers, as fast as that.
 */
export const viewOf = async (ctx: Ctx, account: Account, m: Membership): Promise<AllianceView> => {
  const db = ctx.env.DB;
  const background = account.home;
  const today = missionDay(ctx.now, background);
  const [place, rows] = await Promise.all([
    hqOfAlliance(ctx, m.allianceServer, m.allianceId),
    readAll(db, [membersStatement(db, m.allianceId), dayStatement(db, account.id, today), chestsStatement(db, account.id, ctx.now, CHESTS_PER_DAY), ...villageReads(db, m.allianceId)]),
  ]);
  const [memberRows, dayRows, chestRows, ...villageRows] = rows as [MemberRow[], AllianceDay[], ChestRow[], ...unknown[][]];
  const hq: MapPoint | null = place === null ? null : { x: place.x, y: place.y };
  let village = villageOf(villageRows);
  let chests = chestsOf(chestRows);
  // Buildings and visits of the army first: a post that was held leaves a chest.
  if (hq !== null)
    await bestEffort("buildings settle", async () => {
      const r = await settledVillage(db, m.allianceId, hq, ctx.now, village);
      village = r.village;
      const struck = await settleLanterns(db, m.allianceId, buildingsOf(village, hq), background, ctx.now);
      if (struck) [village, chests] = await Promise.all([loadVillage(db, m.allianceId), loadChests(db, account.id, ctx.now, CHESTS_PER_DAY)]);
      if (r.changed || struck) notifyBuildings(ctx, m.allianceId);
    });
  const { points, firstLesson } = village;
  const lessons = allLessons(village.lessons);
  const level = allianceLevelFor(points);
  const day = dayOf(dayRows);
  const view = memberViewOf(memberRows, m, account.id, memberCap(level, village.lessons), hq);
  if (place !== null) tellMap(ctx, m, place, { level, rallyPlaces: rallyCap(village.lessons), builds: village.builds });
  const common = {
    level, donationPoints: points, buildingSlots: slotsFor(level), lanternSlots: lanternCap(level, village.lessons), firstLesson, lessons,
    chests: chests.slice(0, Math.max(0, CHESTS_PER_DAY - day.chests)),
    today: { day: today, gives: day.gives, sent: day.sent, chests: day.chests },
    // The same as loadPerks reads: what stands works at the level it has.
    perks: alliancePerks(village.builds, village.lessons),
  };
  if (hq === null) return { ...view, buildings: [], territory: [], ...common, companions: await companionsOf(ctx, account, m, view.members.length) };
  const state = buildingsOf(village, hq);
  const { buildings, territory } = buildingViews(state, village.crews, account.id);
  ctx.later("shelter", () =>
    updateShelter(ctx, account, async () => {
      const camp = await ctx.deps.map(ctx.env, account.server).baseOf(account.id);
      return camp !== null && territory.some((t) => t.x === camp.x && t.y === camp.y);
    }),
  );
  const [companions, raid] = await Promise.all([companionsOf(ctx, account, m, view.members.length), lanternRaidView(db, m.allianceId, state, background, ctx.now)]);
  return { ...view, buildings, territory, raid, ...common, companions };
};

/** The map draws every alliance's headquarters and buildings for everyone: it is told when they are not as it knows them. */
const tellMap = (ctx: Ctx, m: Membership, place: HqPlace, now: { readonly level: number; readonly rallyPlaces: number; readonly builds: readonly AllianceBuildSite[] }): void => {
  const map = ctx.deps.map(ctx.env, m.allianceServer);
  const { level, rallyPlaces } = now;
  if (place.level !== level || place.rallyPlaces !== rallyPlaces) ctx.later("hq level", () => map.setHqLevel(m.allianceId, level, rallyPlaces, ctx.now));
  const buildings = now.builds.map((b) => ({ building: b.building, x: b.x, y: b.y, level: siteLevel(b) }));
  if (place.buildings !== buildingsKey(buildings)) ctx.later("map buildings", () => map.setBuildings(m.allianceId, buildings, ctx.now));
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

/** The response that carries the player's alliance (or null) after a change. `known` is their membership, when the change left it as it was. */
export const okBody = async (ctx: Ctx, account: Account, known?: Membership): Promise<{ ok: true; alliance: AllianceView | null; now: number }> => {
  const m = known ?? (await findMembership(ctx.env.DB, account.id));
  return { ok: true, alliance: m === null ? null : await viewOf(ctx, account, m), now: ctx.now };
};

export const ok = async (ctx: Ctx, account: Account, known?: Membership): Promise<Response> => json(await okBody(ctx, account, known));

/** As `ok`, with the player's camp as it is after what it paid or sent. */
export const okWithState = async (ctx: Ctx, account: Account, known: Membership, state: BaseState): Promise<Response> => json({ ...(await okBody(ctx, account, known)), state });
