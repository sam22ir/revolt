import {
  advance,
  checkDailyClaim,
  checkQuestClaim,
  currentQuest,
  DAILY_MISSIONS,
  dailyIdsFor,
  daysOfWeek,
  isWeeklyGoalId,
  missionWeek,
  WEEKLY_GOALS,
  weeklyClaimKey,
  weeklyGoals,
  type DailyMissionDef,
  dailyClaimKey,
  dailyMissions,
  isDailyMissionId,
  missionDay,
  missionDayStart,
  passKey,
  passSeasonAt,
  QUEST_IDS,
  questChain,
  questClaimKey,
  QUESTS,
  type BaseState,
  type EraId,
  type MissionBlockReason,
  type MissionsView,
  type QuestContext,
} from "@revolt/rules";
import type { Account } from "../db/accounts.ts";
import { findMembership } from "../db/alliances.ts";
import { loadBase } from "../db/bases.ts";
import { runGrant } from "../db/grants.ts";
import { loadWorld } from "../db/liberations.ts";
import { serverTimeline } from "../era.ts";
import { claimedDaily, claimedQuests, claimedWeekly, daySums, spanSums } from "../db/missions.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";
import { backgroundOf } from "./live-support.ts";

const refuse = (ctx: Ctx, reason: MissionBlockReason): Response => json({ ok: false, reason, now: ctx.now });

/** The base at server time, whether the player is in an alliance, and the server's era: everything a quest goal reads. */
const questInputs = async (ctx: Ctx, account: Account): Promise<{ state: BaseState; qctx: QuestContext; era: EraId }> => {
  const [stored, world, membership] = await Promise.all([loadBase(ctx.env.DB, account.id), loadWorld(ctx.env.DB, account.server), findMembership(ctx.env.DB, account.id)]);
  if (stored === null) throw new HttpError("not_found");
  const state = advance(stored.state, ctx.now, world);
  // The beginner quest chain starts once the guided opening is done.
  const qctx = { inAlliance: membership !== null, guideDone: stored.guide.stage === "done" };
  const era = (await serverTimeline(ctx.env, account.server, ctx.now)).era;
  return { state, qctx, era };
};

/** Whether the account's server is in the last day before its era jump: the "final push" missions are open. */
const finalPushOn = async (ctx: Ctx, account: Account): Promise<boolean> => (await serverTimeline(ctx.env, account.server, ctx.now)).finalPushActive;

/** GET /v1/missions — today's daily missions with their progress, and the current step of the beginner quest chain. */
export const getMissions = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const db = ctx.env.DB;
  const bg = backgroundOf(account);
  const day = missionDay(ctx.now, bg);
  const week = missionWeek(day);
  const [sums, claimed, push, weekSums, weekClaimed, { state, qctx, era }, claimedIds] = await Promise.all([
    daySums(db, account.id, day),
    claimedDaily(db, account.id, day),
    finalPushOn(ctx, account),
    spanSums(db, account.id, daysOfWeek(week)),
    claimedWeekly(db, account.id, week),
    questInputs(ctx, account),
    claimedQuests(db, account.id),
  ]);
  const statuses = dailyMissions(sums, claimed, push, dailyIdsFor(day));
  const goals = weeklyGoals(weekSums, weekClaimed);
  const chain = questChain(era);
  const q = currentQuest(state, qctx, claimedIds, era);
  const body: MissionsView = {
    day,
    resetsAt: missionDayStart(day + 1, bg),
    daily: statuses.map((m) => ({ ...m, reward: DAILY_MISSIONS[m.id].reward, passXp: DAILY_MISSIONS[m.id].passXp })),
    weekly: goals.map((g) => ({ ...g, reward: WEEKLY_GOALS[g.id].reward, passXp: WEEKLY_GOALS[g.id].passXp })),
    weekResetsAt: missionDayStart(daysOfWeek(week + 1)[0]!, bg),
    quest: q === null ? null : { ...q, goal: QUESTS[q.id].goal, reward: QUESTS[q.id].reward, step: chain.indexOf(q.id) + 1, steps: chain.length },
    now: ctx.now,
  };
  return json(body);
};

/**
 * POST /v1/missions/claim `{ mission }` — pays a daily mission done today, or one of the week's goals, once. The reward and the mission's
 * pass XP land in one grant batch, so a claim cannot pay one without the other.
 */
export const postMissionClaim = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const id = (await readJson(ctx.req)).mission;
  if (typeof id !== "string" || id.length > 64) throw new HttpError("bad_request");
  const db = ctx.env.DB;
  const bg = backgroundOf(account);
  const day = missionDay(ctx.now, bg);
  if (isWeeklyGoalId(id)) {
    const week = missionWeek(day);
    const [done, paid] = await Promise.all([spanSums(db, account.id, daysOfWeek(week)), claimedWeekly(db, account.id, week)]);
    const no = checkDailyClaim(weeklyGoals(done, paid), id);
    return no !== null ? refuse(ctx, no) : payMission(ctx, account, id, WEEKLY_GOALS[id], weeklyClaimKey(week, id));
  }
  const [sums, claimed, push] = await Promise.all([daySums(db, account.id, day), claimedDaily(db, account.id, day), finalPushOn(ctx, account)]);
  const why = checkDailyClaim(dailyMissions(sums, claimed, push, dailyIdsFor(day)), id);
  if (why !== null || !isDailyMissionId(id)) return refuse(ctx, why ?? "unknown_mission");
  return payMission(ctx, account, id, DAILY_MISSIONS[id], dailyClaimKey(day, id));
};

/** Pays a daily mission or a weekly goal: its reward and its pass XP in one grant. */
const payMission = async (ctx: Ctx, account: Account, id: string, def: DailyMissionDef, claimKey: string): Promise<Response> => {
  const db = ctx.env.DB;
  const g = await runGrant(db, {
    accountId: account.id,
    server: account.server,
    claimKey,
    now: ctx.now,
    background: backgroundOf(account),
    reward: def.reward,
    extra: (guard) => [
      db
        .prepare(`INSERT OR IGNORE INTO live_awards (march_id, key, account_id, server, points, at) SELECT ?, ?, ?, ?, ?, ? WHERE ${guard.sql}`)
        .bind(claimKey, passKey(passSeasonAt(ctx.now).index), account.id, account.server, def.passXp, ctx.now, ...guard.binds),
    ],
  });
  if (g.kind === "duplicate") return refuse(ctx, "already_claimed");
  if (g.kind === "conflict" || g.kind === "refused") throw new HttpError("conflict");
  ctx.deps.analytics.track("mission_claim", { mission: id });
  return json({ ok: true, reward: def.reward, passXp: def.passXp, ...(g.state === null ? {} : { state: g.state }), now: ctx.now });
};

/** POST /v1/quests/claim `{ quest }` — pays the current beginner quest once its goal is met. Quests go in chain order. */
export const postQuestClaim = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const id = (await readJson(ctx.req)).quest;
  if (typeof id !== "string" || id.length > 64) throw new HttpError("bad_request");
  const [{ state, qctx, era }, claimed] = await Promise.all([questInputs(ctx, account), claimedQuests(ctx.env.DB, account.id)]);
  const why = checkQuestClaim(state, qctx, claimed, id, era);
  const quest = QUEST_IDS.find((q) => q === id);
  if (why !== null || quest === undefined) return refuse(ctx, why ?? "unknown_mission");
  const reward = QUESTS[quest].reward;
  const g = await runGrant(ctx.env.DB, { accountId: account.id, server: account.server, claimKey: questClaimKey(quest), now: ctx.now, background: backgroundOf(account), reward });
  if (g.kind === "duplicate") return refuse(ctx, "already_claimed");
  if (g.kind === "conflict" || g.kind === "refused") throw new HttpError("conflict");
  ctx.deps.analytics.track("quest_claim", { quest });
  return json({ ok: true, reward, ...(g.state === null ? {} : { state: g.state }), now: ctx.now });
};
