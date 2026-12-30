import {
  assaultReadyAt, ASSAULT_POINTS, capitalKey, capitalPosture, capitalWalls, isTactic, liberatedCount, parseHeroLoadout, parseTroops, SEASON_FALL_REWARD, SEASON_STEPS, season, seasonAt, seasonClaimKey, seasonKey, seasonPhase, seasonReward, seasonStep, startAssault,
  worldServers, type AssaultBlockReason, type Reward, type Season, type SeasonView,
} from "@revolt/rules";
import type { Account } from "../db/accounts.ts";
import { findMembership } from "../db/alliances.ts";
import { saveBase } from "../db/bases.ts";
import { runGrant } from "../db/grants.ts";
import { loadWorld } from "../db/liberations.ts";
import { isClaimed } from "../db/live.ts";
import { keepNames, loadFall, pastSeasons, recordFall, seasonLeaders, seasonSums, type Fall } from "../db/seasons.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticate, currentBase, type Ctx } from "./context.ts";
import { backgroundOf } from "./live-support.ts";

const LEADERS = 5;
const PAST = 8;

interface Now {
  readonly s: Season;
  readonly fall: Fall | null;
  readonly walls: number;
  readonly held: number;
  readonly sums: Awaited<ReturnType<typeof seasonSums>>;
}

/** Everything the rules need about the season under way. The regions of all the world's lands weaken the one capital. */
const read = async (ctx: Ctx, account: Account, s: Season): Promise<Now> => {
  const db = ctx.env.DB;
  const [fall, sums, ...worlds] = await Promise.all([loadFall(db, account.server, s.index), seasonSums(db, account.server, s, account.id), ...worldServers(account.server).map((m) => loadWorld(db, m))]);
  const held = worlds.reduce((n, w) => n + liberatedCount(w, ctx.now), 0);
  return { s, fall, held, sums, walls: capitalWalls(sums.players, held) };
};

/** The capital falls the moment somebody sees that its walls are down. */
const settle = async (ctx: Ctx, account: Account, n: Now, tag: string | null): Promise<Fall | null> => {
  if (n.fall !== null || seasonPhase(ctx.now, null) !== "capital" || n.sums.damage < n.walls) return n.fall;
  await recordFall(ctx.env.DB, account.server, n.s.index, { fellAt: ctx.now, name: account.handle, alliance: tag });
  return loadFall(ctx.env.DB, account.server, n.s.index);
};

const tagOf = async (ctx: Ctx, account: Account): Promise<string | null> => (await findMembership(ctx.env.DB, account.id))?.allianceTag ?? null;

const viewOf = async (ctx: Ctx, account: Account): Promise<SeasonView> => {
  const db = ctx.env.DB;
  const s = seasonAt(ctx.now);
  if (s === null) return { phase: "before", index: 0, startsAt: season(0).startsAt, now: ctx.now, past: [] };
  // The season before this one: its names are kept by whoever looks first, and its rewards wait until this one ends.
  if (s.index > 0) await keepNames(db, account.server, season(s.index - 1));
  const n = await read(ctx, account, s);
  const fall = await settle(ctx, account, n, await tagOf(ctx, account));
  const phase = seasonPhase(ctx.now, fall?.fellAt ?? null);
  const closed = phase === "free" || phase === "truce";
  if (ctx.now >= s.closesAt) await keepNames(db, account.server, s);
  const { state } = await currentBase(ctx, account);
  return {
    phase, index: s.index, startsAt: s.startsAt, capitalAt: s.capitalAt, closesAt: s.closesAt, endsAt: s.endsAt, now: ctx.now,
    held: n.held, players: n.sums.players, walls: n.walls, damage: Math.min(n.sums.damage, n.walls), mine: n.sums.mine, points: n.sums.points,
    step: seasonStep(n.sums.points), steps: SEASON_STEPS.map((x) => ({ points: x.points, reward: x.reward })), fallReward: SEASON_FALL_REWARD,
    posture: capitalPosture(ctx.now), readyAt: assaultReadyAt(state),
    ...(fall === null ? {} : { fall: { at: fall.fellAt, name: fall.name, alliance: fall.alliance } }),
    leaders: await seasonLeaders(db, account.server, s, LEADERS),
    claim: await claimOf(ctx, account, closed && ctx.now >= s.closesAt ? s : s.index > 0 ? season(s.index - 1) : null),
    past: (await pastSeasons(db, account.server, s.index, PAST)).map((p) => ({ season: p.season, names: p.names, ...(p.fall === null ? {} : { fall: { at: p.fall.fellAt, name: p.fall.name, alliance: p.fall.alliance } }) })),
  };
};

/** What waits for the player from season `s`, or null: nothing earned, or taken already. */
const claimOf = async (ctx: Ctx, account: Account, s: Season | null): Promise<{ season: number; reward: Reward } | null> => {
  if (s === null || ctx.now < s.closesAt || (await isClaimed(ctx.env.DB, account.id, seasonClaimKey(s.index)))) return null;
  const sums = await seasonSums(ctx.env.DB, account.server, s, account.id);
  const reward = rewardOf(sums.points, sums.mine > 0 && (await loadFall(ctx.env.DB, account.server, s.index)) !== null);
  return reward === null ? null : { season: s.index, reward };
};

/** The step reached, and the fall's own reward for whoever attacked the capital, as one. */
const rewardOf = (points: number, brokeIt: boolean): Reward | null => {
  const base = seasonReward(points);
  if (!brokeIt) return base;
  const add = <K extends string>(a: Partial<Record<K, number>> = {}, b: Partial<Record<K, number>> = {}): Partial<Record<K, number>> => {
    const out = { ...a };
    for (const k of Object.keys(b) as K[]) out[k] = (out[k] ?? 0) + (b[k] ?? 0);
    return out;
  };
  return { resources: add(base?.resources, SEASON_FALL_REWARD.resources), shards: (base?.shards ?? 0) + (SEASON_FALL_REWARD.shards ?? 0), items: add(base?.items, SEASON_FALL_REWARD.items) };
};

/** GET /v1/season */
export const getSeason = async (ctx: Ctx): Promise<Response> => json(await viewOf(ctx, (await authenticate(ctx)).account));

/** POST /v1/season/assault `{ troops, heroes?, tactic }` — attacks the capital. The answer says what it did to the walls. */
export const postAssault = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const b = await readJson(ctx.req);
  const troops = parseTroops(b.troops);
  const rawHeroes = b.heroes ?? null;
  const heroes = rawHeroes === null ? null : parseHeroLoadout(rawHeroes);
  if (troops === null || !isTactic(b.tactic) || (rawHeroes !== null && heroes === null)) throw new HttpError("bad_request");
  const s = seasonAt(ctx.now);
  const { state, version, world } = await currentBase(ctx, account);
  const refuse = (reason: AssaultBlockReason): Response => json({ ok: false, reason, state, now: ctx.now });
  if (s === null) return refuse("not_open");
  const tag = await tagOf(ctx, account);
  const before = await read(ctx, account, s);
  if (seasonPhase(ctx.now, (await settle(ctx, account, before, tag))?.fellAt ?? null) !== "capital") return refuse("not_open");
  const id = crypto.randomUUID();
  const r = startAssault(state, id, troops, heroes, b.tactic, ctx.now, world);
  if (!r.ok) return refuse(r.reason);
  if (!(await saveBase(ctx.env.DB, account.id, r.state, version, ctx.now))) throw new HttpError("conflict");
  const row = "INSERT OR IGNORE INTO live_awards (march_id, key, account_id, server, points, at) VALUES (?, ?, ?, ?, ?, ?)";
  await ctx.env.DB.batch([
    ctx.env.DB.prepare(row).bind(id, capitalKey(s.index), account.id, account.server, r.damage, ctx.now),
    ctx.env.DB.prepare(row).bind(id, seasonKey(s.index), account.id, account.server, ASSAULT_POINTS, ctx.now),
  ]);
  const fall = await settle(ctx, account, { ...before, sums: { ...before.sums, damage: before.sums.damage + r.damage } }, tag);
  ctx.deps.analytics.track("capital_assault", { fell: fall !== null });
  return json({ ok: true, damage: r.damage, wounded: r.wounded, lost: r.lost, fell: fall !== null, state: r.state, now: ctx.now });
};

/** POST /v1/season/claim — the rewards of the season that closed last, once. */
export const postSeasonClaim = async (ctx: Ctx): Promise<Response> => {
  const { account } = await authenticate(ctx);
  const s = seasonAt(ctx.now);
  const from = s === null ? null : ctx.now >= s.closesAt ? s : s.index > 0 ? season(s.index - 1) : null;
  const waits = await claimOf(ctx, account, from);
  if (waits === null) return json({ ok: false, reason: "no_reward", now: ctx.now });
  const g = await runGrant(ctx.env.DB, { accountId: account.id, server: account.server, claimKey: seasonClaimKey(waits.season), now: ctx.now, background: backgroundOf(account), reward: waits.reward });
  if (g.kind === "duplicate") return json({ ok: false, reason: "already_claimed", now: ctx.now });
  if (g.kind !== "granted") throw new HttpError("conflict");
  return json({ ok: true, reward: waits.reward, ...(g.state === null ? {} : { state: g.state }), now: ctx.now });
};
