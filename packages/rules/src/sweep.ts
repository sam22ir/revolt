import { advance } from "./advance.ts";
import type { BaseState } from "./base-state.ts";
import { NO_BATTLE_MODIFIER, resolveBattle } from "./battle.ts";
import {
  SWEEP_CHANCE_PERCENT,
  SWEEP_COVER,
  SWEEP_EARLIEST_MS,
  SWEEP_FIRST_CALM_MS,
  SWEEP_HIDE_SHARE,
  SWEEP_LOSS_CALM_MS,
  SWEEP_LOSS_SHARE,
  SWEEP_MIN_HQ,
  SWEEP_MOVE_COST,
  SWEEP_MOVED_CALM_MS,
  SWEEP_WARNING_MS,
  SWEEP_WARNING_PER_TOWER_MS,
  SWEEP_WIN_SUPPLIES,
  SWEEP_WIN_SUPPORT,
  SWEEP_WINDOW_MS,
  sweepForce,
} from "./data/sweeps.ts";
import { LOST_SHARE } from "./data/troops.ts";
import { watchtowerDefence } from "./guide-raid.ts";
import type { World } from "./liberation.ts";
import { storageCapFor } from "./production.ts";
import { raidableStores } from "./raid.ts";
import { canAfford, mapResources, subtractResources, ZERO_RESOURCES, type Resources } from "./resources.ts";
import { apportion } from "./rally.ts";
import { hash32 } from "./rng.ts";
import { guardTroops } from "./alliance-aid.ts";
import type { SweepChoice, SweepLedger } from "./sweep-state.ts";
import { stringSeed } from "./tactics.ts";
import { addTroops, mapTroops, subtractTroops, totalTroops, ZERO_TROOPS, type Troops } from "./troops.ts";
import type { BattleReport } from "./wire.ts";

/** One sweep: when the lookouts see it, when it reaches the camp, and how many soldiers come. */
export interface SweepPlan {
  readonly window: number;
  readonly warnAt: number;
  readonly arriveAt: number;
  readonly force: Troops;
  readonly seed: number;
}

/** Told apart from the modern era's raids, which hash the same account. */
const SALT = 1954;

export const sweepWarningMs = (watchtowerLevel: number): number => SWEEP_WARNING_MS + SWEEP_WARNING_PER_TOWER_MS * Math.max(0, watchtowerLevel - 1);

/** The sweep of `window`, or null for a quiet day. When it arrives does not depend on the base; its size and the warning do. */
export const sweepPlanFor = (accountSeed: number, window: number, levels: BaseState["levels"]): SweepPlan | null => {
  if (hash32(accountSeed, SALT, window, 1) % 100 >= SWEEP_CHANCE_PERCENT) return null;
  const arriveAt = window * SWEEP_WINDOW_MS + SWEEP_EARLIEST_MS + (hash32(accountSeed, SALT, window, 2) % (SWEEP_WINDOW_MS - SWEEP_EARLIEST_MS));
  return { window, warnAt: arriveAt - sweepWarningMs(levels.watchtower), arriveAt, force: { ...ZERO_TROOPS, infantry: sweepForce(levels.hq) }, seed: hash32(accountSeed, SALT, window, 3) };
};

export interface SweepContext {
  readonly now: number;
  readonly world: World;
  /** The account id: names the sweeps and seeds their days. */
  readonly accountId: string;
}

const freshLedger = (now: number): SweepLedger => ({ settledWindow: Math.floor(now / SWEEP_WINDOW_MS), calmUntil: now + SWEEP_FIRST_CALM_MS, order: null, survived: 0, beaten: 0 });

/** The sweep the lookouts have seen and that has not arrived, or null. */
export const upcomingSweep = (s: BaseState, ctx: Pick<SweepContext, "now" | "accountId">): SweepPlan | null => {
  if (s.sweep === undefined || s.levels.hq < SWEEP_MIN_HQ) return null;
  const seed = stringSeed(ctx.accountId);
  const first = Math.floor(ctx.now / SWEEP_WINDOW_MS);
  // The warning can reach back over midnight, so tomorrow's sweep may already be in sight.
  for (let w = Math.max(first, s.sweep.settledWindow + 1); w <= first + 1; w++) {
    const plan = sweepPlanFor(seed, w, s.levels);
    if (plan !== null && plan.arriveAt > ctx.now && plan.warnAt <= ctx.now && plan.arriveAt >= s.sweep.calmUntil) return plan;
  }
  return null;
};

/**
 * When the lookouts will next see a sweep coming that they do not see yet, or null for none today or tomorrow. The phone uses it to call the
 * player back in time; the game itself shows nothing before the warning.
 */
export const nextSweepWarning = (s: BaseState, ctx: Pick<SweepContext, "now" | "accountId">): number | null => {
  if (s.sweep === undefined || s.levels.hq < SWEEP_MIN_HQ) return null;
  const seed = stringSeed(ctx.accountId);
  const first = Math.floor(ctx.now / SWEEP_WINDOW_MS);
  for (let w = Math.max(first, s.sweep.settledWindow + 1); w <= first + 1; w++) {
    const plan = sweepPlanFor(seed, w, s.levels);
    if (plan !== null && plan.warnAt > ctx.now && plan.arriveAt >= s.sweep.calmUntil) return plan.warnAt;
  }
  return null;
};

export const sweepMoveCost = (hqLevel: number): Resources => mapResources((id) => SWEEP_MOVE_COST[id] * hqLevel);

export const SWEEP_BLOCK_REASONS = ["no_sweep", "insufficient"] as const;
export type SweepBlockReason = (typeof SWEEP_BLOCK_REASONS)[number];

export type SweepOrderResult =
  | { readonly ok: true; readonly state: BaseState }
  | { readonly ok: false; readonly reason: SweepBlockReason; readonly state: BaseState };

/**
 * The player's order for the sweep in sight. `defend` and `hide` can be changed until it arrives; `move` is paid and carried out at
 * once, so that sweep finds nobody and the next days are quiet.
 */
export const orderSweep = (state: BaseState, choice: SweepChoice, ctx: SweepContext): SweepOrderResult => {
  const s = advance(state, ctx.now, ctx.world);
  const plan = upcomingSweep(s, ctx);
  if (plan === null || s.sweep === undefined) return { ok: false, reason: "no_sweep", state: s };
  if (choice !== "move") return { ok: true, state: { ...s, sweep: { ...s.sweep, order: { window: plan.window, choice } } } };
  const cost = sweepMoveCost(s.levels.hq);
  if (!canAfford(s.resources, cost)) return { ok: false, reason: "insufficient", state: s };
  return {
    ok: true,
    state: {
      ...s,
      resources: subtractResources(s.resources, cost),
      sweep: { ...s.sweep, settledWindow: plan.window, calmUntil: ctx.now + SWEEP_MOVED_CALM_MS, order: null, survived: s.sweep.survived + 1 },
    },
  };
};

export interface SweepSettled {
  /** The base at `ctx.now` with every due sweep applied. */
  readonly state: BaseState;
  readonly reports: readonly BattleReport[];
  /** Whether the ledger moved, so the caller knows to save. */
  readonly changed: boolean;
}

/**
 * Settles the sweeps that arrived before `ctx.now`. After a long absence only the last day's sweep is played; older ones passed by.
 * Settled windows are recorded, so calling again changes nothing.
 */
export const settleSweeps = (state: BaseState, ctx: SweepContext): SweepSettled => {
  const now = advance(state, ctx.now, ctx.world);
  if (now.levels.hq < SWEEP_MIN_HQ) return { state: now, reports: [], changed: false };
  if (state.sweep === undefined) return { state: { ...now, sweep: freshLedger(ctx.now) }, reports: [], changed: true };
  const seed = stringSeed(ctx.accountId);
  const last = Math.floor(ctx.now / SWEEP_WINDOW_MS);
  const reports: BattleReport[] = [];
  let ledger = state.sweep;
  let s = state;
  for (let w = ledger.settledWindow + 1; w <= last; w++) {
    const slot = sweepPlanFor(seed, w, now.levels);
    // A window stays open until its sweep has arrived (a quiet one: until the day is over).
    if (slot === null ? (w + 1) * SWEEP_WINDOW_MS > ctx.now : slot.arriveAt > ctx.now) break;
    ledger = { ...ledger, settledWindow: w };
    if (slot === null || w < last - 1 || slot.arriveAt < ledger.calmUntil) continue;
    s = advance(s, slot.arriveAt, ctx.world);
    if (s.levels.hq < SWEEP_MIN_HQ) continue;
    const met = meet(s, sweepPlanFor(seed, w, s.levels)!, ledger.order?.window === w ? ledger.order.choice : "hide", ctx.accountId);
    s = met.state;
    ledger = {
      ...ledger,
      order: null,
      survived: ledger.survived + 1,
      beaten: ledger.beaten + (met.report.result === "victory" ? 1 : 0),
      calmUntil: met.report.result === "defeat" ? slot.arriveAt + SWEEP_LOSS_CALM_MS : ledger.calmUntil,
    };
    reports.push(met.report);
  }
  return { state: advance({ ...s, sweep: ledger }, ctx.now, ctx.world), reports, changed: ledger.settledWindow !== state.sweep.settledWindow };
};

const meet = (s: BaseState, plan: SweepPlan, choice: SweepChoice, accountId: string): { state: BaseState; report: BattleReport } => {
  const share = (n: number): Resources => {
    const unsafe = raidableStores(s);
    return mapResources((id) => Math.floor(unsafe[id] * n));
  };
  const base = { id: `sweep:${accountId}:${plan.window}`, at: plan.arriveAt, target: { kind: null, level: 0, x: 0, y: 0 } as const };
  // Friends standing guard fight beside the camp's own. Nobody there to fight means hiding, whatever the order was.
  const guards = guardTroops(s, plan.arriveAt);
  const all = addTroops(s.troops, guards);
  if (choice !== "defend" || totalTroops(all) === 0) {
    const stolen = share(SWEEP_HIDE_SHARE);
    const report: BattleReport = { ...base, result: "target_gone", sent: s.troops, survivors: s.troops, wounded: ZERO_TROOPS, lost: ZERO_TROOPS, defenders: plan.force, defendersKilled: ZERO_TROOPS, rounds: 0, loot: ZERO_RESOURCES, seed: null, sweep: { choice: "hide", stolen } };
    return { state: { ...s, resources: subtractResources(s.resources, stolen) }, report };
  }
  const battle = resolveBattle(plan.force, all, ZERO_RESOURCES, plan.seed, NO_BATTLE_MODIFIER, watchtowerDefence(s) * SWEEP_COVER);
  // The fallen are shared by how many stood; the guards' own are cared for here and walk home whole.
  const killed = mapTroops((id) => apportion(battle.defenderKilled[id], [s.troops[id], guards[id]])[0] ?? 0);
  const lost = mapTroops((id) => Math.floor(killed[id] * LOST_SHARE));
  const wounded = subtractTroops(killed, lost);
  const held = !battle.victory;
  const stolen = held ? ZERO_RESOURCES : share(SWEEP_LOSS_SHARE);
  const reward = mapResources((id) => (!held ? 0 : id === "support" ? SWEEP_WIN_SUPPORT * s.levels.hq : id === "food" || id === "materiel" ? SWEEP_WIN_SUPPLIES * s.levels.hq : 0));
  const cap = storageCapFor(s);
  const resources = mapResources((id) => {
    const kept = s.resources[id] - stolen[id];
    return Math.max(kept, Math.min(cap[id], kept + reward[id]));
  });
  const troops = subtractTroops(s.troops, killed);
  const report: BattleReport = { ...base, result: held ? "victory" : "defeat", sent: s.troops, survivors: troops, wounded, lost, defenders: plan.force, defendersKilled: subtractTroops(plan.force, battle.attackerSurvivors), rounds: battle.rounds.length, loot: reward, seed: plan.seed, sweep: { choice: "defend", stolen } };
  return { state: { ...s, resources, troops, wounded: addTroops(s.wounded, wounded) }, report };
};

/** What the lookouts tell the player about the sweep in sight. */
export interface SweepView {
  readonly warnAt: number;
  readonly arriveAt: number;
  readonly force: Troops;
  /** The order given, or null: the camp then hides. */
  readonly choice: SweepChoice | null;
  readonly moveCost: Resources;
  /** What hiding would leave behind now, and what a lost fight would. */
  readonly hideLoss: Resources;
  readonly defeatLoss: Resources;
}

export const sweepView = (s: BaseState, ctx: Pick<SweepContext, "now" | "accountId">): SweepView | null => {
  const plan = upcomingSweep(s, ctx);
  if (plan === null) return null;
  const unsafe = raidableStores(s);
  const order = s.sweep?.order ?? null;
  return {
    warnAt: plan.warnAt,
    arriveAt: plan.arriveAt,
    force: plan.force,
    choice: order !== null && order.window === plan.window ? order.choice : null,
    moveCost: sweepMoveCost(s.levels.hq),
    hideLoss: mapResources((id) => Math.floor(unsafe[id] * SWEEP_HIDE_SHARE)),
    defeatLoss: mapResources((id) => Math.floor(unsafe[id] * SWEEP_LOSS_SHARE)),
  };
};
