import {
  checkFortClaim,
  daysOfWeek,
  FORT_PART_IDS,
  FORT_PARTS,
  fortClaimKey,
  fortKey,
  isFortPartId,
  missionDay,
  missionDayStart,
  missionWeek,
  type FortBlockReason,
  type FortView,
} from "@revolt/rules";
import type { Account } from "../db/accounts.ts";
import { findMembership } from "../db/alliances.ts";
import { runGrant } from "../db/grants.ts";
import { claimedFortParts } from "../db/missions.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticate, type Ctx } from "./context.ts";
import { backgroundOf } from "./live-support.ts";

const TOP = 5;

const refuse = (ctx: Ctx, reason: FortBlockReason): Response => json({ ok: false, reason, now: ctx.now });

/** This week's damage to the fort by each member who hit it, hardest first. */
const hits = async (ctx: Ctx, account: Account): Promise<{ week: number; rows: { id: string; name: string; damage: number }[] } | null> => {
  const membership = await findMembership(ctx.env.DB, account.id);
  if (membership === null) return null;
  const week = missionWeek(missionDay(ctx.now, backgroundOf(account)));
  const r = await ctx.env.DB
    .prepare("SELECT l.account_id AS id, a.handle AS name, SUM(l.points) AS damage FROM live_awards l JOIN accounts a ON a.id = l.account_id WHERE l.key = ? GROUP BY l.account_id ORDER BY damage DESC, name ASC")
    .bind(fortKey(week, membership.allianceId))
    .all<{ id: string; name: string; damage: number }>();
  return { week, rows: r.results };
};

/** GET /v1/alliance/fort — the alliance's great fort of the week: `{ fort: null }` without an alliance. */
export const getFort = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const h = await hits(ctx, account);
  if (h === null) return json({ fort: null, now: ctx.now });
  const claimed = await claimedFortParts(ctx.env.DB, account.id, h.week);
  const damage = h.rows.reduce((n, r) => n + r.damage, 0);
  const fort: FortView = {
    week: h.week,
    endsAt: missionDayStart(daysOfWeek(h.week + 1)[0]!, backgroundOf(account)),
    damage,
    mine: h.rows.find((r) => r.id === account.id)?.damage ?? 0,
    parts: FORT_PART_IDS.map((id) => ({ id, at: FORT_PARTS[id].at, fallen: damage >= FORT_PARTS[id].at, claimed: claimed.has(id), reward: FORT_PARTS[id].reward })),
    top: h.rows.slice(0, TOP).map((r) => ({ name: r.name, damage: r.damage, mine: r.id === account.id })),
    now: ctx.now,
  };
  return json({ fort, now: ctx.now });
};

/** POST /v1/alliance/fort/claim `{ part }` — pays a member who helped for a part that has fallen this week, once. */
export const postFortClaim = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const part = (await readJson(ctx.req)).part;
  if (!isFortPartId(part)) throw new HttpError("bad_request");
  const h = await hits(ctx, account);
  if (h === null) return refuse(ctx, "not_member");
  const mine = h.rows.find((r) => r.id === account.id)?.damage ?? 0;
  const why = checkFortClaim(h.rows.reduce((n, r) => n + r.damage, 0), mine, await claimedFortParts(ctx.env.DB, account.id, h.week), part);
  if (why !== null) return refuse(ctx, why);
  const reward = FORT_PARTS[part].reward;
  const g = await runGrant(ctx.env.DB, { accountId: account.id, server: account.server, claimKey: fortClaimKey(h.week, part), now: ctx.now, background: backgroundOf(account), reward });
  if (g.kind === "duplicate") return refuse(ctx, "already_claimed");
  if (g.kind === "conflict" || g.kind === "refused") throw new HttpError("conflict");
  ctx.deps.analytics.track("fort_claim", { part });
  return json({ ok: true, reward, ...(g.state === null ? {} : { state: g.state }), now: ctx.now });
};
