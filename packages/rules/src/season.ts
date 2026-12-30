import type { World } from "./liberation.ts";
import { advance } from "./advance.ts";
import type { BaseState, MarchState } from "./base-state.ts";
import { TACTIC_EFFECT, POSTURES, type Posture, type Tactic } from "./data/tactics.ts";
import { DAY_MS } from "./data/events.ts";
import {
  ASSAULT_DAMAGE, ASSAULT_LOST, ASSAULT_REST_MS, ASSAULT_TRIP_MS, ASSAULT_WOUNDED, CAPITAL_AFTER_MS, CAPITAL_LEAST, CAPITAL_PER_PLAYER, CAPITAL_REGION_CAP, CAPITAL_REGION_SHARE, CAPITAL_UNTIL_MS, SEASON_ANCHOR, SEASON_MS,
  SEASON_STEPS,
} from "./data/season.ts";
import { TROOPS } from "./data/troops.ts";
import { combineModifiers } from "./era-jump.ts";
import { heroBattleModifier, snapshotHeroes, type HeroLoadout } from "./hero-loadout.ts";
import { checkMarch, startMarch, type MarchBlockReason } from "./march.ts";
import { npcWorth } from "./npc-battle.ts";
import { ZERO_RESOURCES } from "./resources.ts";
import type { Reward } from "./reward.ts";
import { hash32 } from "./rng.ts";
import { kindModifier, tacticMatch, tacticModifier } from "./tactics.ts";
import { FIGHTER_IDS } from "./troop-id.ts";
import { mapTroops, subtractTroops, type Troops } from "./troops.ts";

export interface Season {
  readonly index: number;
  readonly startsAt: number;
  readonly capitalAt: number;
  /** The attack is over. */
  readonly closesAt: number;
  /** The next season begins. */
  readonly endsAt: number;
}

export const season = (index: number): Season => {
  const startsAt = SEASON_ANCHOR + index * SEASON_MS;
  return { index, startsAt, capitalAt: startsAt + CAPITAL_AFTER_MS, closesAt: startsAt + CAPITAL_UNTIL_MS, endsAt: startsAt + SEASON_MS };
};

/** The season `now` lies in, or null before the first. */
export const seasonAt = (now: number): Season | null => (now >= SEASON_ANCHOR ? season(Math.floor((now - SEASON_ANCHOR) / SEASON_MS)) : null);

/** `regions`: free the country. `capital`: attack. `free`: it fell. `truce`: it held to the end. */
export const SEASON_PHASES = ["before", "regions", "capital", "free", "truce"] as const;
export type SeasonPhase = (typeof SEASON_PHASES)[number];

export const seasonPhase = (now: number, fellAt: number | null): SeasonPhase => {
  const s = seasonAt(now);
  if (s === null) return "before";
  if (fellAt !== null && now >= fellAt) return "free";
  return now < s.capitalAt ? "regions" : now < s.closesAt ? "capital" : "truce";
};

/** Ledger keys: a player's points of a season, and the damage done to its capital. */
export const seasonKey = (index: number): string => `season:${index}`;
export const capitalKey = (index: number): string => `capital:${index}`;
export const seasonClaimKey = (index: number): string => `season:${index}`;

export const capitalWalls = (players: number, regionsHeld: number): number =>
  Math.round(Math.max(CAPITAL_LEAST, players * CAPITAL_PER_PLAYER) * (1 - Math.min(CAPITAL_REGION_CAP, Math.max(0, regionsHeld) * CAPITAL_REGION_SHARE)));

/** How the capital's garrison stands on the day of `now`: the same for everyone, another way tomorrow. */
export const capitalPosture = (now: number): Posture => POSTURES[hash32(Math.floor(now / DAY_MS), 4711) % POSTURES.length]!;

/** A victory in the field earns the season what its target is worth. */
export const seasonPoints = (result: string, level: number): number => (result === "victory" ? npcWorth(level) : 0);

/** The strength of an attack, in plain mountain fighters. */
export const assaultForce = (state: BaseState, troops: Troops, loadout: HeroLoadout | null, tactic: Tactic, posture: Posture): number => {
  const m = combineModifiers(combineModifiers(heroBattleModifier(loadout === null ? undefined : snapshotHeroes(state.heroes, loadout), tactic), tacticModifier(tactic, posture)), kindModifier(posture));
  const plain = TROOPS.infantry.attack * TROOPS.infantry.hp;
  return FIGHTER_IDS.reduce((n, id) => n + troops[id] * Math.sqrt((TROOPS[id].attack * TROOPS[id].hp * m.attack[id]) / (plain * m.damageTaken)), 0);
};

export const assaultDamage = (force: number): number => Math.round(ASSAULT_DAMAGE * Math.sqrt(Math.max(0, force)));

export const ASSAULT_BLOCK_REASONS = ["not_open", "resting"] as const;
export type AssaultBlockReason = (typeof ASSAULT_BLOCK_REASONS)[number] | MarchBlockReason;

/** When the camp may attack again (0: now). */
export const assaultReadyAt = (state: Pick<BaseState, "assaultAt">): number => (state.assaultAt === undefined ? 0 : state.assaultAt + ASSAULT_REST_MS);

export type AssaultResult =
  | { readonly ok: true; readonly state: BaseState; readonly damage: number; readonly wounded: Troops; readonly lost: Troops }
  | { readonly ok: false; readonly reason: AssaultBlockReason; readonly state: BaseState };

/**
 * Sends fighters at the capital. How it goes is known as they leave, from the numbers alone: nobody marches over the map, and they are home
 * after ASSAULT_TRIP_MS. The caller checks that the capital is open.
 */
export const startAssault = (state: BaseState, id: string, troops: Troops, loadout: HeroLoadout | null, tactic: Tactic, now: number, world: World): AssaultResult => {
  const s = advance(state, now, world);
  if (now < assaultReadyAt(s)) return { ok: false, reason: "resting", state: s };
  const reason = checkMarch(s, troops, loadout);
  if (reason !== null) return { ok: false, reason, state: s };
  const posture = capitalPosture(now);
  const damage = assaultDamage(assaultForce(s, troops, loadout, tactic, posture));
  const hurt = TACTIC_EFFECT[tacticMatch(tactic, posture)].damageTaken;
  const lost = mapTroops((t) => Math.floor(troops[t] * ASSAULT_LOST * hurt));
  const wounded = mapTroops((t) => Math.floor(troops[t] * ASSAULT_WOUNDED * hurt));
  const here = { x: 0, y: 0 };
  const march: Omit<MarchState, "outcome" | "heroes"> = { id, target: { npcId: "capital", level: 0, ...here }, from: here, troops, departAt: now, arriveAt: now + ASSAULT_TRIP_MS / 2, returnAt: now + ASSAULT_TRIP_MS, tactic, capital: true };
  const sent = startMarch(s, march, now, world, loadout);
  if (!sent.ok) return sent;
  const outcome = { result: "victory" as const, survivors: subtractTroops(subtractTroops(troops, lost), wounded), wounded, lost, loot: ZERO_RESOURCES };
  return { ok: true, damage, wounded, lost, state: { ...sent.state, assaultAt: now, marches: sent.state.marches.map((m) => (m.id === id ? { ...m, outcome } : m)) } };
};

/** The highest step of the season's rewards that `points` reach, or -1. */
export const seasonStep = (points: number): number => SEASON_STEPS.reduce((best, s, i) => (points >= s.points ? i : best), -1);
export const seasonReward = (points: number): Reward | null => SEASON_STEPS[seasonStep(points)]?.reward ?? null;
