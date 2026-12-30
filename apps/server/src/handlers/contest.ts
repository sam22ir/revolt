import { CONTEST_LEAST, CONTEST_PRIZES, CONTEST_SHOWN, contestClaimKey, contestPrize, daysOfWeek, fortKey, missionDay, missionDayStart, missionWeek, type ContestBlockReason, type ContestView } from "@revolt/rules";
import type { Account } from "../db/accounts.ts";
import { findMembership } from "../db/alliances.ts";
import { runGrant } from "../db/grants.ts";
import { eventScore, isClaimed } from "../db/live.ts";
import { contestBoard } from "../db/seasons.ts";
import { HttpError, json } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";
import { backgroundOf } from "./live-support.ts";

/** More alliances than any world has: a place is counted, not guessed. */
const ALL = 1000;

/** The place the player's alliance took in `week`, what they get for it, and whether they have it. */
const result = async (ctx: Ctx, account: Account, allianceId: string, week: number) => {
  const board = await contestBoard(ctx.env.DB, account.server, week, ALL);
  const at = board.findIndex((r) => r.id === allianceId);
  const mine = await eventScore(ctx.env.DB, account.id, fortKey(week, allianceId));
  const prize = at < 0 ? null : contestPrize(at + 1, board[at]!.score);
  return { rank: at + 1, points: board[at]?.score ?? 0, mine, prize, claimed: await isClaimed(ctx.env.DB, account.id, contestClaimKey(week)) };
};

/** GET /v1/alliance/contest — how the alliances stand this week, and how the last week ended. `{ contest: null }` without an alliance. */
export const getContest = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const m = await findMembership(ctx.env.DB, account.id);
  if (m === null) return json({ contest: null, now: ctx.now });
  const week = missionWeek(missionDay(ctx.now, backgroundOf(account)));
  const board = await contestBoard(ctx.env.DB, account.server, week, ALL);
  const last = await result(ctx, account, m.allianceId, week - 1);
  const rows = board.map((r, i) => ({ rank: i + 1, name: r.name, tag: r.tag, points: r.score, mine: r.id === m.allianceId }));
  const contest: ContestView = {
    week,
    endsAt: missionDayStart(daysOfWeek(week + 1)[0]!, backgroundOf(account)),
    least: CONTEST_LEAST,
    rows: rows.filter((r) => r.rank <= CONTEST_SHOWN || r.mine),
    prizes: CONTEST_PRIZES,
    last: last.prize === null ? null : { rank: last.rank, points: last.points, prize: last.prize, waits: !last.claimed && last.mine > 0 },
    now: ctx.now,
  };
  return json({ contest, now: ctx.now });
};

/** POST /v1/alliance/contest/claim — pays a member who took part for the place their alliance took last week, once. */
export const postContestClaim = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const refuse = (reason: ContestBlockReason): Response => json({ ok: false, reason, now: ctx.now });
  const m = await findMembership(ctx.env.DB, account.id);
  if (m === null) return refuse("not_member");
  const week = missionWeek(missionDay(ctx.now, backgroundOf(account))) - 1;
  const last = await result(ctx, account, m.allianceId, week);
  if (last.claimed) return refuse("already_claimed");
  if (last.mine <= 0) return refuse("no_part_in_it");
  if (last.prize === null) return refuse("no_prize");
  const g = await runGrant(ctx.env.DB, { accountId: account.id, server: account.server, claimKey: contestClaimKey(week), now: ctx.now, background: backgroundOf(account), reward: last.prize });
  if (g.kind === "duplicate") return refuse("already_claimed");
  if (g.kind !== "granted") throw new HttpError("conflict");
  return json({ ok: true, reward: last.prize, ...(g.state === null ? {} : { state: g.state }), now: ctx.now });
};
