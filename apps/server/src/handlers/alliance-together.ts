import {
  canAfford,
  CHESTS_PER_DAY,
  GIVE_ALLIANCE_POINTS,
  addSparks,
  allianceLevelFor,
  buyFromShop,
  canPerform,
  giveCost,
  givePoints,
  isShopOfferId,
  lessonBlock,
  SPARKS_PER_GIVE,
  type ShopBlockReason,
  GIVES_PER_DAY,
  grantReward,
  isAllianceLessonId,
  missionDay,
  NO_WORLD,
  parseTroops,
  sendGuard,
  sendResources,
  subtractResources,
  type AllianceBlockReason,
  type AllianceChestView,
  type FriendBlockReason,
  type MapPoint,
  type MarchBlockReason,
  chestFor,
} from "@revolt/rules";
import { findAccountById, type Account } from "../db/accounts.ts";
import { BaseLedger, commitPlanned, firstLessonStatement, loadDonationPoints, loadVillage, pointsStatement } from "../db/alliance-buildings.ts";
import { dayStatements, lessonStatement, loadChests, loadDay, openedStatement } from "../db/alliance-together.ts";
import { findMemberByHandle, type Membership } from "../db/alliances.ts";
import type { DbStatement } from "../db/db.ts";
import { HttpError, json, readJson } from "../http.ts";
import { offerOf } from "./alliance-buildings.ts";
import { notifyBuildings, okBody } from "./alliance-view.ts";
import { authenticateMember, type Ctx } from "./context.ts";
import { viewerOf } from "./viewer.ts";

type Reason = AllianceBlockReason | FriendBlockReason | MarchBlockReason | ShopBlockReason;

/** What members do for each other: lessons, parcels, guards, chests. Every one changes bases and counts in one batch, or nothing at all. */

interface Member {
  readonly account: Account;
  readonly m: Membership;
  readonly day: number;
}

const refuse = (ctx: Ctx, reason: Reason): Response => json({ ok: false, reason, now: ctx.now });

const member = async (ctx: Ctx): Promise<Member | Response> => {
  const { account, membership: m } = await authenticateMember(ctx);
  return m === null ? refuse(ctx, "not_member") : { account, m, day: missionDay(ctx.now, account.home) };
};

/** Tells the members' phones that something of theirs changed, so the one it is for reads their camp again. */
const notifyBases = (ctx: Ctx, allianceId: string): void => ctx.later("room notify", () => ctx.deps.room(ctx.env, allianceId).notify("help_changed"));

/**
 * Plans with fresh bases until the batch goes through, then answers with the alliance and the player's own camp. `plan` returns a reason to
 * refuse, or the statements to add to the changed bases.
 */
const together = async (ctx: Ctx, p: Member, plan: (ledger: BaseLedger) => Promise<Reason | DbStatement[]>, extra: () => Readonly<Record<string, unknown>> = () => ({})): Promise<Response> => {
  const db = ctx.env.DB;
  let refused: Reason | null = null;
  let state: unknown = null;
  await commitPlanned(async () => {
    const ledger = new BaseLedger(db, ctx.now, { [p.account.id]: p.account.server });
    const planned = await plan(ledger);
    refused = Array.isArray(planned) ? null : planned;
    state = await ledger.get(p.account.id);
    return Array.isArray(planned) ? [...planned, ...ledger.statements()] : [];
  }, db);
  if (refused !== null) return refuse(ctx, refused);
  return json({ ...(await okBody(ctx, p.account, p.m)), state, ...extra() });
};

const baseOf = async (ledger: BaseLedger, accountId: string) => {
  const s = await ledger.get(accountId);
  if (s === null) throw new HttpError("not_found");
  return s;
};

/** POST /v1/alliance/give `{ lesson }` — a member gives one share to a lesson: GIVES_PER_DAY a day. */
export const postGive = async (ctx: Ctx): Promise<Response> => {
  const { lesson } = await readJson(ctx.req);
  if (!isAllianceLessonId(lesson)) throw new HttpError("bad_request");
  const p = await member(ctx);
  if (p instanceof Response) return p;
  const db = ctx.env.DB;
  const res = await together(ctx, p, async (ledger) => {
    const [day, { lessons, firstLesson, builds }, base] = await Promise.all([loadDay(db, p.account.id, p.day), loadVillage(db, p.m.allianceId), baseOf(ledger, p.account.id)]);
    if (day.gives >= GIVES_PER_DAY) return "gives_done";
    const blocked = lessonBlock(lessons[lesson] ?? 0, builds.find((b) => b.building === "academy")?.level ?? 0);
    if (blocked !== null) return blocked;
    const cost = giveCost(base.levels.hq);
    if (!canAfford(base.resources, cost)) return "insufficient";
    await ledger.change(p.account.id, (s) => addSparks({ ...s, resources: subtractResources(s.resources, cost) }, SPARKS_PER_GIVE, p.day));
    return [...dayStatements(db, p.account.id, p.day, "gives", day.gives, 1), lessonStatement(db, p.m.allianceId, lesson, givePoints(lesson === firstLesson)), pointsStatement(db, p.m.allianceId, GIVE_ALLIANCE_POINTS)];
  });
  notifyBuildings(ctx, p.m.allianceId);
  return res;
};

/** POST /v1/alliance/first `{ lesson }` — the leader or an officer marks the lesson everyone should give to first, or none (null). */
export const postFirstLesson = async (ctx: Ctx): Promise<Response> => {
  const { lesson } = await readJson(ctx.req);
  if (lesson !== null && !isAllianceLessonId(lesson)) throw new HttpError("bad_request");
  const p = await member(ctx);
  if (p instanceof Response) return p;
  if (!canPerform(p.m.rank, "start_rally")) return refuse(ctx, "no_permission");
  await ctx.env.DB.batch([firstLessonStatement(ctx.env.DB, p.m.allianceId, lesson)]);
  notifyBuildings(ctx, p.m.allianceId);
  return json(await okBody(ctx, p.account, p.m));
};

/** POST /v1/alliance/shop `{ offer }` — a member spends sparks in the alliance's shop. */
export const postShop = async (ctx: Ctx): Promise<Response> => {
  const { offer } = await readJson(ctx.req);
  if (!isShopOfferId(offer)) throw new HttpError("bad_request");
  const p = await member(ctx);
  if (p instanceof Response) return p;
  return together(ctx, p, async (ledger) => {
    const [points, base] = await Promise.all([loadDonationPoints(ctx.env.DB, p.m.allianceId), baseOf(ledger, p.account.id)]);
    const allianceLevel = allianceLevelFor(points);
    const r = buyFromShop(base, offer, { allianceLevel, day: p.day, now: ctx.now, world: NO_WORLD, background: p.account.home });
    if (!r.ok) return r.reason;
    await ledger.change(p.account.id, () => r.state);
    return [];
  });
};

const handleOf = (v: unknown): string => {
  if (typeof v !== "string" || v.length === 0 || v.length > 32) throw new HttpError("bad_request");
  return v;
};

/** POST /v1/alliance/send `{ handle, offer }` — a parcel of resources to another member. It waits with their gifts. */
export const postSend = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const handle = handleOf(body.handle);
  const offer = offerOf(body.offer);
  const p = await member(ctx);
  if (p instanceof Response) return p;
  const db = ctx.env.DB;
  const to = await findMemberByHandle(db, p.m.allianceId, handle);
  if (to === null) return refuse(ctx, "target_not_found");
  if (to.accountId === p.account.id) return refuse(ctx, "own_camp");
  const id = `member:${crypto.randomUUID()}`;
  const res = await together(ctx, p, async (ledger) => {
    const [mine, theirs, sender, receiver] = await Promise.all([loadDay(db, p.account.id, p.day), loadDay(db, to.accountId, p.day), baseOf(ledger, p.account.id), baseOf(ledger, to.accountId)]);
    const r = sendResources(sender, receiver, offer, { id, handle: p.account.handle, now: ctx.now, sentToday: mine.sent, takenToday: theirs.taken });
    if (!r.ok) return r.reason;
    await ledger.change(p.account.id, () => r.sender);
    await ledger.change(to.accountId, () => r.receiver);
    return [...dayStatements(db, p.account.id, p.day, "sent", mine.sent, r.total), ...dayStatements(db, to.accountId, p.day, "taken", theirs.taken, r.total)];
  });
  notifyBases(ctx, p.m.allianceId);
  return res;
};

/** POST /v1/alliance/guard `{ handle, troops }` — fighters lent to another member's camp for a while. */
export const postGuard = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const handle = handleOf(body.handle);
  const troops = parseTroops(body.troops);
  if (troops === null) throw new HttpError("bad_request");
  const p = await member(ctx);
  if (p instanceof Response) return p;
  const db = ctx.env.DB;
  const to = await findMemberByHandle(db, p.m.allianceId, handle);
  if (to === null) return refuse(ctx, "target_not_found");
  if (to.accountId === p.account.id) return refuse(ctx, "own_camp");
  const map = ctx.deps.map(ctx.env, p.account.server);
  const places = (): Promise<[MapPoint | null, MapPoint | null]> => Promise.all([map.baseOf(p.account.id), map.baseOf(to.accountId)]);
  let [from, at] = await places();
  // The sender's camp is placed by looking at the map; a member who never did has none yet.
  if (from === null) {
    await map.view(viewerOf(p.account, p.m), ctx.now);
    [from, at] = await places();
  }
  if (from === null || at === null) return refuse(ctx, "no_camp");
  const [start, goal] = [from, at];
  const id = crypto.randomUUID();
  const res = await together(ctx, p, async (ledger) => {
    const [sender, receiver] = await Promise.all([baseOf(ledger, p.account.id), baseOf(ledger, to.accountId)]);
    const r = sendGuard(sender, receiver, troops, { id, from: start, to: goal, fromHandle: p.account.handle, toHandle: handle, now: ctx.now });
    if (!r.ok) return r.reason;
    await ledger.change(p.account.id, () => r.sender);
    await ledger.change(to.accountId, () => r.receiver);
    return [];
  });
  notifyBases(ctx, p.m.allianceId);
  return res;
};

/** POST /v1/alliance/chests — opens every chest the members' wins left for the player, CHESTS_PER_DAY a day. Answers with what was in them. */
export const postChests = async (ctx: Ctx): Promise<Response> => {
  const p = await member(ctx);
  if (p instanceof Response) return p;
  const db = ctx.env.DB;
  let opened: AllianceChestView[] = [];
  return together(
    ctx,
    p,
    async (ledger) => {
      const [day, all] = await Promise.all([loadDay(db, p.account.id, p.day), loadChests(db, p.account.id, ctx.now, CHESTS_PER_DAY), baseOf(ledger, p.account.id)]);
      if (day.chests >= CHESTS_PER_DAY) return "chests_done";
      opened = all.slice(0, CHESTS_PER_DAY - day.chests);
      if (opened.length === 0) return "chest_gone";
      await ledger.change(p.account.id, (s) => opened.reduce((b, c) => grantReward(b, chestFor(c.kind, c.level), ctx.now, NO_WORLD, p.account.home), s));
      // The day's count comes first: a second request at the same moment finds it moved and reads again.
      return [...dayStatements(db, p.account.id, p.day, "chests", day.chests, opened.length), ...opened.map((c) => openedStatement(db, c.id, p.account.id))];
    },
    () => ({ rewards: opened.map((c) => chestFor(c.kind, c.level)) }),
  );
};
