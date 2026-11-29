import { ERA_FINAL_PUSH_MS, ERA_NOTICE_MS, ERA_SHIELD_MS, ERA_TRANSITION_MS, ERA_TROOPS } from "./data/eras.ts";
import type { BaseState } from "./base-state.ts";
import { FIRST_ERA, type EraId } from "./era-id.ts";
import { TROOP_IDS } from "./troop-id.ts";
import { mapTroops, type Troops } from "./troops.ts";
import type { TroopId } from "./troop-id.ts";

/**
 * Where a server stands in its eras at `now`, from the time it opened (both epoch ms, passed in by the caller).
 * Pure: the same `openedAt` and `now` give the same answer on client and server, and nothing ticks.
 */
export interface EraTimeline {
  readonly era: EraId;
  /** When the server opened, or null when it has no recorded opening (it then stays in the first era). */
  readonly openedAt: number | null;
  /** When the coming transition is announced; null without an opening. */
  readonly noticeAt: number | null;
  /** When the server moves to the modern era; null without an opening. */
  readonly transitionAt: number | null;
  /** True from `noticeAt` until the transition: the countdown and its scenario show. */
  readonly noticeActive: boolean;
  /** True in the last day before the jump: the countdown, the darkening sky and the "final push" missions. */
  readonly finalPushActive: boolean;
  /** When the post-jump shield ends (the jump plus `ERA_SHIELD_MS`); null without an opening. */
  readonly shieldUntil: number | null;
  /** True for the first hours after the jump: no base of the server can be raided (the raid code asks this). */
  readonly shieldActive: boolean;
}

/** The timeline of a server that opened at `openedAt`. A `now` before the opening (a clock gone back) is the first era. */
export const eraTimeline = (openedAt: number | null, now: number): EraTimeline => {
  if (openedAt === null || !Number.isFinite(openedAt)) {
    return { era: FIRST_ERA, openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false, finalPushActive: false, shieldUntil: null, shieldActive: false };
  }
  const transitionAt = openedAt + ERA_TRANSITION_MS;
  const noticeAt = transitionAt - ERA_NOTICE_MS;
  const era: EraId = now >= transitionAt ? "modern" : FIRST_ERA;
  const shieldUntil = transitionAt + ERA_SHIELD_MS;
  return {
    era,
    openedAt,
    noticeAt,
    transitionAt,
    noticeActive: now >= noticeAt && now < transitionAt,
    finalPushActive: now >= transitionAt - ERA_FINAL_PUSH_MS && now < transitionAt,
    shieldUntil,
    shieldActive: now >= transitionAt && now < shieldUntil,
  };
};

/** Whether `troop` can be trained in `era`: infantry in both, snipers and tanks only once the modern era has begun. */
export const eraTrainsTroop = (era: EraId, troop: TroopId): boolean => ERA_TROOPS[era].includes(troop);

/** Folds every troop type `era` does not train into infantry, one for one (a first-era base never holds snipers, tanks or trucks). */
export const foldTroopsToEra = (troops: Troops, era: EraId): Troops => {
  const allowed = ERA_TROOPS[era];
  if (TROOP_IDS.every((id) => troops[id] === 0 || allowed.includes(id))) return troops;
  const extra = TROOP_IDS.reduce((n, id) => (allowed.includes(id) ? n : n + troops[id]), 0);
  return mapTroops((id) => (!allowed.includes(id) ? 0 : id === "infantry" ? troops.infantry + extra : troops[id]));
};

/** A base with its home troops, wounded, training batch and infirmary batch folded to `era` (see `foldTroopsToEra`); the same object when nothing changes. */
export const foldBaseToEra = (state: BaseState, era: EraId): BaseState => {
  const allowed = ERA_TROOPS[era];
  const troops = foldTroopsToEra(state.troops, era);
  const wounded = foldTroopsToEra(state.wounded, era);
  const training = state.training !== null && !allowed.includes(state.training.troop) ? { ...state.training, troop: "infantry" as const } : state.training;
  const healing = state.healing === null ? null : { ...state.healing, troops: foldTroopsToEra(state.healing.troops, era) };
  const same = troops === state.troops && wounded === state.wounded && training === state.training && (healing === null || healing.troops === state.healing?.troops);
  return same ? state : { ...state, troops, wounded, training, healing };
};
