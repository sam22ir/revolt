import type { GuideState } from "@revolt/rules";
import { isAbroad, samePerks, FIRST_ERA, SWEEP_MIN_HQ, nextSweepWarning, settleSweeps, sweepView, type SweepView, advance, applyEraJump, settleRaids, upcomingRaid, type RaidPlan, foldBaseToEra, TROOP_IDS, nextNameChangeAt, type BackgroundId, type BaseState, type World } from "@revolt/rules";
import { bearerToken } from "../auth/tokens.ts";
import type { Account } from "../db/accounts.ts";
import { accountCreatedAt } from "../db/accounts.ts";
import { findMembershipByToken, type Membership } from "../db/alliances.ts";
import { loadPerks } from "../db/alliance-together.ts";
import { loadBase, saveBase } from "../db/bases.ts";
import { insertReport } from "../db/reports.ts";
import { loadWorld } from "../db/liberations.ts";
import { findSession, touchSession, type Session, type SessionAccount } from "../db/sessions.ts";
import type { Deps, Env } from "../env.ts";
import { modernEraOpen, serverTimeline } from "../era.ts";
import { HttpError } from "../http.ts";

export interface Ctx {
  readonly req: Request;
  readonly env: Env;
  readonly deps: Deps;
  /** Server time for this request. Read once so a request sees one consistent `now`. */
  readonly now: number;
  /** Starts work the player does not wait for (boards, mission counts, telling others). A failure is logged, never answered. */
  readonly later: (label: string, work: () => Promise<unknown>) => void;
}

export interface AccountView {
  readonly id: string;
  /** The player's public name; other players see this, never the id. */
  readonly handle: string;
  /** False while the handle is still the random tag the account was created with. */
  readonly nameChosen: boolean;
  /** Earliest server time the player may change their name (0: any time). */
  readonly nameChangeAt: number;
  readonly google: { readonly email: string | null } | null;
  /** The revolution this account plays in, fixed at creation. Shown to its owner only. */
  readonly background: BackgroundId;
  /** The land the camp stands in now, and when it was last carried to another place. */
  readonly land: BackgroundId;
  readonly landMovedAt: number | null;
}

export const accountView = (a: Account): AccountView => ({
  id: a.id,
  handle: a.handle,
  nameChosen: a.nameChangedAt !== null,
  nameChangeAt: nextNameChangeAt(a.nameChangedAt),
  background: a.home,
  land: a.land,
  landMovedAt: a.landMovedAt,
  google: a.googleSub === null ? null : { email: a.googleEmail },
});

export interface Authed {
  readonly token: string;
  readonly session: Session;
  readonly account: Account;
}

/** Resolves the bearer token to its session and account, refreshing `last_used_at` (at most hourly). */
export const authenticate = (ctx: Ctx): Promise<Authed> => authenticateToken(ctx, bearerToken(ctx.req));

/** As `authenticate`, for a token that came some other way (the map WebSocket's subprotocol). */
export const authenticateToken = async (ctx: Ctx, token: string | null): Promise<Authed> => {
  if (token === null) throw new HttpError("unauthorized");
  return signedIn(ctx, token, await findSession(ctx.env.DB, token));
};

const signedIn = (ctx: Ctx, token: string, found: SessionAccount | null): Authed => {
  if (found === null) throw new HttpError("unauthorized");
  ctx.later("session touch", () => touchSession(ctx.env.DB, found.session, ctx.now));
  return { token, ...found };
};

/** As `authenticate`, with the alliance the player is in: both in one trip. */
export const authenticateMember = async (ctx: Ctx): Promise<Authed & { readonly membership: Membership | null }> => {
  const token = bearerToken(ctx.req);
  if (token === null) throw new HttpError("unauthorized");
  const [found, membership] = await Promise.all([findSession(ctx.env.DB, token), findMembershipByToken(ctx.env.DB, token)]);
  return { ...signedIn(ctx, token, found), membership };
};

/** The account's base brought up to `now`. Reads never write: `advance` is pure. */
export const currentBase = async (ctx: Ctx, account: Account): Promise<{ state: BaseState; version: number; world: World; raid: RaidPlan | null; sweep: SweepView | null; sweepNotice: number | null; guide: GuideState }> => {
  // Side by side: what the base is worked out from takes one trip, not four.
  const [stored, world, perks] = await Promise.all([loadBase(ctx.env.DB, account.id), loadWorld(ctx.env.DB, account.server), loadPerks(ctx.env.DB, account.id)]);
  if (stored === null) throw new HttpError("not_found");
  let state = advance(stored.state, ctx.now, world);
  let version = stored.version;
  // Ash Legion raids (modern era, once the base has jumped): settled lazily from the base as it stood when each raid arrived.
  // This is the one read that can write: the ledger moves on and the reports are stored, once.
  let raid: RaidPlan | null = null;
  // A base that jumped before the modern era was hidden is left in peace until it opens again.
  if (stored.state.eraJump !== undefined && modernEraOpen(ctx.env, account.server)) {
    const raidCtx = { now: ctx.now, world, accountId: account.id, protectedFrom: Math.max(stored.state.eraJump.at, (await accountCreatedAt(ctx.env.DB, account.id)) ?? 0) };
    const settled = settleRaids(stored.state, raidCtx);
    state = settled.state;
    const was = stored.state.raid;
    if (settled.reports.length > 0 || was?.settledWindow !== state.raid?.settledWindow || was?.shieldUntil !== state.raid?.shieldUntil) {
      // Another writer got there first: read the base again, which is then newer.
      if (!(await saveBase(ctx.env.DB, account.id, state, version, ctx.now))) return currentBase(ctx, account);
      version += 1;
      for (const report of settled.reports) await insertReport(ctx.env.DB, account.id, report).run();
    }
    raid = upcomingRaid(state, raidCtx);
  }
  // Army sweeps (the colonial era): settled the same way, once the camp is big enough to be looked for.
  let sweep: SweepView | null = null;
  let sweepNotice: number | null = null;
  if (state.levels.hq >= SWEEP_MIN_HQ && (await serverTimeline(ctx.env, account.server, ctx.now)).era === FIRST_ERA) {
    const sweepCtx = { now: ctx.now, world, accountId: account.id };
    const settled = settleSweeps(stored.state, sweepCtx);
    if (settled.changed) {
      if (!(await saveBase(ctx.env.DB, account.id, settled.state, version, ctx.now))) return currentBase(ctx, account);
      version += 1;
      for (const report of settled.reports) await insertReport(ctx.env.DB, account.id, report).run();
    }
    state = settled.state;
    sweep = sweepView(state, sweepCtx);
    sweepNotice = nextSweepWarning(state, sweepCtx);
  }
  // A first-era base holds no snipers, tanks or trucks, a modern one no scouts or saboteurs: any it has (or trains) become infantry. Only asks the era when there may be something to fold.
  const odd = (t: Record<string, number>): boolean => TROOP_IDS.some((id) => id !== "infantry" && (t[id] ?? 0) > 0);
  if (odd(state.troops) || odd(state.wounded) || (state.training !== null && state.training.troop !== "infantry") || (state.healing !== null && odd(state.healing.troops))) {
    state = foldBaseToEra(state, (await serverTimeline(ctx.env, account.server, ctx.now)).era);
  }
  // The jump to the modern era happens once per base (veterans, starter pack, catch-up bundle) and is written here, so the pack is paid once.
  if (state.eraJump === undefined) {
    const timeline = await serverTimeline(ctx.env, account.server, ctx.now);
    if (timeline.era === "modern" && timeline.transitionAt !== null) {
      const jumped = applyEraJump(state, timeline.transitionAt, (await accountCreatedAt(ctx.env.DB, account.id)) ?? timeline.transitionAt);
      // Another writer got there first: read the base again, which then has the jump or is newer.
      if (!(await saveBase(ctx.env.DB, account.id, jumped, version, ctx.now))) return currentBase(ctx, account);
      state = jumped;
      version += 1;
    }
  }
  // Living abroad has its price while the alliance's ground does not hold the camp (src/lands.ts in the rules).
  const abroad = isAbroad(account, ctx.now);
  if (abroad !== (state.abroad === true)) {
    const { abroad: _was, ...rest } = state;
    const lives: BaseState = abroad ? { ...rest, abroad: true } : rest;
    if (!(await saveBase(ctx.env.DB, account.id, lives, version, ctx.now))) return currentBase(ctx, account);
    state = lives;
    version += 1;
  }
  // What the player's alliance gives lives on the base, so every rule finds it there. Written only when it changed.
  if (!samePerks(state.perks, perks)) {
    const given = { ...state, perks };
    if (!(await saveBase(ctx.env.DB, account.id, given, version, ctx.now))) return currentBase(ctx, account);
    state = given;
    version += 1;
  }
  return { state, version, world, raid, sweep, sweepNotice, guide: stored.guide };
};
