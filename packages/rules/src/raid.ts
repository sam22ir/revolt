import { advance } from "./advance.ts";
import type { BaseState, RaidLedger } from "./base-state.ts";
import { resolveBattle, NO_BATTLE_MODIFIER, type BattleModifier } from "./battle.ts";
import {
  RAID_CATCHUP_MAX,
  RAID_CHANCE_PERCENT,
  RAID_EARLIEST_MS,
  RAID_LOOT_SHARE,
  RAID_LOSS_SHIELD_MS,
  RAID_MIN_HQ,
  RAID_MIXES,
  RAID_NEWBIE_SHIELD_MS,
  RAID_REWARD_SHARE,
  RAID_SAFE_BASE,
  RAID_SAFE_MAX,
  RAID_SAFE_PER_TREASURY_LEVEL,
  RAID_WARNING_MS,
  RAID_WINDOW_MS,
  WATCHTOWER_DEFENSE_PER_LEVEL,
  raidBudget,
} from "./data/raids.ts";
import { LOST_SHARE, TROOPS } from "./data/troops.ts";
import type { World } from "./liberation.ts";
import { storageCapFor } from "./production.ts";
import { RESOURCE_IDS } from "./resource-id.ts";
import { mapResources, ZERO_RESOURCES, type Resources } from "./resources.ts";
import { hash32 } from "./rng.ts";
import { addTroops, mapTroops, subtractTroops, ZERO_TROOPS, type Troops } from "./troops.ts";
import type { BattleReport } from "./wire.ts";

/** Stable 32-bit seed of a string (an account id). */
export const stringSeed = (s: string): number => hash32(...Array.from(s, (ch) => ch.charCodeAt(0)));

/** One Ash Legion raid: when it is announced, when it hits, who comes. */
export interface RaidPlan {
  /** Window index (`floor(time / RAID_WINDOW_MS)`); also the raid's identity. */
  readonly window: number;
  readonly warnAt: number;
  readonly arriveAt: number;
  readonly force: Troops;
  /** Battle seed. */
  readonly seed: number;
}

type LegionTroop = "infantry" | "sniper" | "tank";
const LEGION: readonly LegionTroop[] = ["infantry", "sniper", "tank"];

/** Cost of one unit in resource points (every resource counts 1), as in the battle simulator. */
const unitCost = (id: LegionTroop): number => RESOURCE_IDS.reduce((n, r) => n + TROOPS[id].cost[r], 0);

/**
 * The raid of `window` for an account against a base of this HQ level, or null for a quiet window. The time of arrival does not
 * depend on the level; the force does.
 */
export const raidPlanFor = (accountSeed: number, window: number, hqLevel: number): RaidPlan | null => {
  if (hash32(accountSeed, window, 1) % 100 >= RAID_CHANCE_PERCENT) return null;
  const arriveAt = window * RAID_WINDOW_MS + RAID_EARLIEST_MS + (hash32(accountSeed, window, 2) % (RAID_WINDOW_MS - RAID_EARLIEST_MS));
  const mix = RAID_MIXES[hash32(accountSeed, window, 3) % RAID_MIXES.length]!;
  const budget = raidBudget(hqLevel);
  const counts = Object.fromEntries(LEGION.map((id, i) => [id, Math.floor((budget * mix[i]!) / unitCost(id))]));
  return { window, warnAt: arriveAt - RAID_WARNING_MS, arriveAt, force: { ...ZERO_TROOPS, ...counts }, seed: hash32(accountSeed, window, 4) };
};

export interface RaidContext {
  readonly now: number;
  readonly world: World;
  /** The account id: names the raids and seeds their schedule. */
  readonly accountId: string;
  /** When the modern era began for this account: the later of the server's jump and the account's creation. The newbie shield runs from here. */
  readonly protectedFrom: number;
}

/** Raids arriving before this are skipped: the newbie shield, or the shield a lost raid left. */
export const shieldEnd = (ledger: RaidLedger | undefined, protectedFrom: number): number => Math.max(protectedFrom + RAID_NEWBIE_SHIELD_MS, ledger?.shieldUntil ?? 0);

/** What a raid can at most carry off: the stores that are not safe, scaled by RAID_LOOT_SHARE. Popular support is never taken. */
export const raidableStores = (s: BaseState): Resources => {
  const safe = Math.min(RAID_SAFE_MAX, RAID_SAFE_BASE + RAID_SAFE_PER_TREASURY_LEVEL * (s.levels.treasury - 1));
  return mapResources((id) => (id === "support" ? 0 : Math.floor(s.resources[id] * (1 - safe) * RAID_LOOT_SHARE)));
};

const legionModifier = (s: BaseState): BattleModifier => ({
  ...NO_BATTLE_MODIFIER,
  damageTaken: 1 / (1 + WATCHTOWER_DEFENSE_PER_LEVEL * Math.max(0, s.levels.watchtower - 1)),
});

/** The raid that is announced now (warned, not yet arrived), for the countdown. Null when there is none. */
export const upcomingRaid = (s: BaseState, ctx: RaidContext): RaidPlan | null => {
  if (s.levels.hq < RAID_MIN_HQ) return null;
  const end = shieldEnd(s.raid, ctx.protectedFrom);
  for (let w = Math.floor((ctx.now + RAID_WARNING_MS) / RAID_WINDOW_MS); w >= Math.floor(ctx.now / RAID_WINDOW_MS) - 1; w--) {
    if (w <= (s.raid?.settledWindow ?? -1)) break;
    const plan = raidPlanFor(stringSeed(ctx.accountId), w, s.levels.hq);
    if (plan !== null && plan.arriveAt > ctx.now && plan.warnAt <= ctx.now && plan.arriveAt >= end) return plan;
  }
  return null;
};

export interface RaidSettled {
  /** The base at `ctx.now`, with every due raid applied. */
  readonly state: BaseState;
  readonly reports: readonly BattleReport[];
}

/**
 * Settles every raid that arrived before `ctx.now` and returns the base advanced to `now`. Each raid fights the base as it stood at
 * the moment of arrival (home troops only: troops out on a march do not defend). Settled windows are recorded in `state.raid`, so
 * calling again changes nothing. Only call for a base in the modern era.
 */
export const settleRaids = (state: BaseState, ctx: RaidContext): RaidSettled => {
  const seed = stringSeed(ctx.accountId);
  let ledger: RaidLedger = state.raid ?? { settledWindow: Math.floor(ctx.protectedFrom / RAID_WINDOW_MS), shieldUntil: 0 };
  const last = Math.floor(ctx.now / RAID_WINDOW_MS);
  let s = state;
  const reports: BattleReport[] = [];
  for (let w = ledger.settledWindow + 1; w <= last; w++) {
    const slot = raidPlanFor(seed, w, 1);
    // A window stays open until its raid has arrived (a quiet window: until it is over).
    if (slot === null ? (w + 1) * RAID_WINDOW_MS > ctx.now : slot.arriveAt > ctx.now) break;
    ledger = { ...ledger, settledWindow: w };
    // Away for long: only the most recent raids are fought.
    if (slot === null || w < last - RAID_CATCHUP_MAX) continue;
    s = advance(s, slot.arriveAt, ctx.world);
    if (s.levels.hq < RAID_MIN_HQ || slot.arriveAt < shieldEnd(ledger, ctx.protectedFrom)) continue;
    const fought = fightRaid(s, raidPlanFor(seed, w, s.levels.hq)!, ctx.accountId);
    s = fought.state;
    if (fought.report.result === "defeat") ledger = { ...ledger, shieldUntil: slot.arriveAt + RAID_LOSS_SHIELD_MS };
    reports.push(fought.report);
  }
  return { state: advance({ ...s, raid: ledger }, ctx.now, ctx.world), reports };
};

const fightRaid = (s: BaseState, plan: RaidPlan, accountId: string): { state: BaseState; report: BattleReport } => {
  const home = s.troops;
  const battle = resolveBattle(plan.force, home, raidableStores(s), plan.seed, legionModifier(s));
  const killed = battle.defenderKilled;
  const lost = mapTroops((id) => Math.floor(killed[id] * LOST_SHARE));
  const wounded = subtractTroops(killed, lost);
  const defended = !battle.victory;
  const cap = storageCapFor(s);
  const supplies = Math.floor(raidBudget(s.levels.hq) * RAID_REWARD_SHARE);
  const reward = defended ? mapResources((id) => (id === "food" || id === "materiel" || id === "funds" ? supplies : 0)) : ZERO_RESOURCES;
  const resources = mapResources((id) => {
    const kept = s.resources[id] - battle.loot[id];
    // Supplies fill the stores up to the cap, never past it, and never lower an amount already above it.
    return Math.max(kept, Math.min(cap[id], kept + reward[id]));
  });
  const state: BaseState = { ...s, resources, troops: subtractTroops(home, killed), wounded: addTroops(s.wounded, wounded) };
  const report: BattleReport = {
    id: `raid:${accountId}:${plan.window}`,
    at: plan.arriveAt,
    target: { kind: null, level: 0, x: 0, y: 0 },
    result: defended ? "victory" : "defeat",
    sent: home,
    survivors: subtractTroops(home, killed),
    wounded,
    lost,
    defenders: plan.force,
    defendersKilled: subtractTroops(plan.force, battle.attackerSurvivors),
    rounds: battle.rounds.length,
    loot: reward,
    seed: plan.seed,
    raid: { stolen: battle.loot },
  };
  return { state, report };
};
