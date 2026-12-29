import type { BattleModifier } from "./battle.ts";
import { NO_BATTLE_MODIFIER } from "./battle.ts";
import type { BaseState } from "./base-state.ts";
import { CATCH_UP_PACK, CATCH_UP_WINDOW_MS, ERA_JUMP_PACK, VETERAN_ATTACK_BONUS } from "./data/era-jump.ts";
import { storageCapFor } from "./production.ts";
import { mapResources } from "./resources.ts";

/** What a base records about the jump to the modern era (once): when it was applied, how many veterans it made, whether the bundle came. */
export interface EraJump {
  readonly at: number;
  readonly veterans: number;
  readonly catchUp: boolean;
  /** Hero-led victories the base had at the jump: the modern missions count from here. Absent on records written before it existed (counted as 0). */
  readonly victories?: number;
}

/** Every infantry the base has anywhere: at home, wounded, in the barracks queue, in the infirmary and out on marches. */
export const infantryEverywhere = (state: BaseState): number =>
  state.troops.infantry +
  state.wounded.infantry +
  (state.training !== null && state.training.troop === "infantry" ? state.training.count : 0) +
  (state.healing === null ? 0 : state.healing.troops.infantry) +
  state.marches.reduce((n, m) => n + m.troops.infantry, 0);

/**
 * The jump to the modern era, once per base: the infantry it has become veterans, it gets the water and fuel starter pack, and a
 * player who joined within CATCH_UP_WINDOW_MS of the transition also gets the catch-up bundle. `transitionAt` is when the server
 * jumped, `joinedAt` when the account was created. The gifts fill the stores up to the cap, not past it. Idempotent: a base that already jumped is returned as it is. Buildings and
 * marches in flight need nothing: ids are shared by the two eras and troops fold to infantry already.
 */
export const applyEraJump = (state: BaseState, transitionAt: number, joinedAt: number): BaseState => {
  if (state.eraJump !== undefined) return state;
  const catchUp = transitionAt - joinedAt < CATCH_UP_WINDOW_MS;
  // The gifts fill the stores up to the cap and never past it; what is already above the cap stays.
  const cap = storageCapFor(state);
  const resources = mapResources((id) => {
    const have = state.resources[id];
    return have >= cap[id] ? have : Math.min(cap[id], have + ERA_JUMP_PACK[id] + (catchUp ? CATCH_UP_PACK[id] : 0));
  });
  return { ...state, resources, eraJump: { at: transitionAt, veterans: infantryEverywhere(state), catchUp, victories: state.story.victories } };
};

/** The share of `infantrySent` that are veterans, 0 to 1. */
export const veteranShare = (veterans: number, infantrySent: number): number =>
  infantrySent <= 0 || veterans <= 0 ? 0 : Math.min(veterans, infantrySent) / infantrySent;

/** A battle modifier for the veterans among `infantrySent`: VETERAN_ATTACK_BONUS on infantry damage, weighted by their share. */
export const veteranModifier = (state: Pick<BaseState, "eraJump">, infantrySent: number): BattleModifier => {
  const share = veteranShare(state.eraJump?.veterans ?? 0, infantrySent);
  if (share === 0) return NO_BATTLE_MODIFIER;
  return { attack: { ...NO_BATTLE_MODIFIER.attack, infantry: 1 + VETERAN_ATTACK_BONUS * share }, damageTaken: 1 };
};

/** Two modifiers together: attack multiplies per troop type and the damage taken multiplies. */
export const combineModifiers = (a: BattleModifier, b: BattleModifier): BattleModifier => ({
  attack: { infantry: a.attack.infantry * b.attack.infantry, sniper: a.attack.sniper * b.attack.sniper, tank: a.attack.tank * b.attack.tank, truck: a.attack.truck * b.attack.truck },
  damageTaken: a.damageTaken * b.damageTaken,
  ...(a.care === undefined && b.care === undefined ? {} : { care: (a.care ?? 0) + (b.care ?? 0) }),
  ...(a.carry === undefined && b.carry === undefined ? {} : { carry: (a.carry ?? 0) + (b.carry ?? 0) }),
});
