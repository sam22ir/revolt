import { NO_BATTLE_MODIFIER, type BattleModifier } from "./battle.ts";
import type { BackgroundId } from "./background.ts";
import type { BaseState } from "./base-state.ts";
import { KIND_AGAINST, POSTURES, TACTICS, type Posture, type Tactic } from "./data/tactics.ts";
import { combineModifiers, veteranModifier } from "./era-jump.ts";
import { heroBattleModifier, heroesOnMarch, MAX_DEPUTIES, snapshotHeroes, type HeroLoadout } from "./hero-loadout.ts";
import { heroesFor, type HeroId } from "./hero-id.ts";
import { npcLevel } from "./npc-battle.ts";
import { battleOdds, type BattleOdds } from "./scout.ts";
import { kindModifier, tacticMatch, tacticModifier } from "./tactics.ts";
import { FIGHTER_IDS, type TroopId } from "./troop-id.ts";
import { TROOPS } from "./data/troops.ts";
import { ZERO_TROOPS, type Troops } from "./troops.ts";

/** The march the lookouts advise: who leads, how it fights, how many go, and how it is likely to end. */
export interface BestMarch {
  readonly tactic: Tactic;
  readonly heroes: HeroLoadout | null;
  readonly troops: Troops;
  readonly odds: BattleOdds | null;
  /** Fighters a sure victory takes with these heroes and this plan. More than are at home when the target is still too strong. */
  readonly needed: number;
}

/** A march is advised to be this sure of winning, then sent with a margin over it, which keeps the losses low. */
export const BEST_WIN_RATE = 0.95;
export const BEST_MARGIN = 1.25;
/** The most fighters `neededFighters` looks at. */
const MOST = 20_000;

export const bestTactic = (posture: Posture): Tactic => TACTICS.find((t) => tacticMatch(t, posture) === "strong") ?? "assault";

/** How much a modifier is worth in a fight: damage dealt over damage taken, with a small word for who comes home and with how much. */
const strength = (m: BattleModifier): number => (m.attack.infantry / m.damageTaken) * (1 + 0.05 * (m.care ?? 0) + 0.02 * (m.carry ?? 0));

/** The strongest lead and deputies among the heroes at home, or null with none. Ties keep the roster's order. */
export const bestHeroes = (s: BaseState, background: BackgroundId, tactic: Tactic): HeroLoadout | null => {
  const busy = heroesOnMarch(s);
  const free = heroesFor(background).filter((id) => s.heroes.owned[id] !== undefined && !busy.has(id));
  const value = (l: HeroLoadout): number => strength(heroBattleModifier(snapshotHeroes(s.heroes, l), tactic));
  let best: HeroLoadout | null = null;
  for (const lead of free) {
    // Deputies add up one by one, so the best one, then the best one next to them, is the best pair.
    let mine: HeroLoadout = { lead, deputies: [] };
    for (let i = 0; i < MAX_DEPUTIES; i++) {
      const rest: readonly HeroId[] = free.filter((id) => id !== lead && !mine.deputies.includes(id));
      const next = rest.map((id): HeroLoadout => ({ lead, deputies: [...mine.deputies, id] })).reduce<HeroLoadout | null>((a, b) => (a === null || value(b) > value(a) ? b : a), null);
      if (next !== null) mine = next;
    }
    if (best === null || value(mine) > value(best)) best = mine;
  }
  return best;
};

/** The kinds of fighters from the one that hurts an enemy standing so the most. Mountain fighters first where they are as good. */
export const kindsAgainst = (posture: Posture | null): readonly (typeof FIGHTER_IDS)[number][] =>
  [...FIGHTER_IDS].sort((a, b) => hurts(b, posture) - hurts(a, posture));

const hurts = (id: (typeof FIGHTER_IDS)[number], posture: Posture | null): number => TROOPS[id].attack * TROOPS[id].hp * (posture === null ? 1 : KIND_AGAINST[id][posture]);

/** `count` fighters out of those at `home`, the kinds in `order`; those the camp does not have are counted as mountain fighters. */
const pick = (home: Troops, order: readonly (typeof FIGHTER_IDS)[number][], count: number): Troops => {
  const out: Record<TroopId, number> = { ...ZERO_TROOPS };
  let left = count;
  for (const id of order) {
    out[id] = Math.min(home[id], left);
    left -= out[id];
  }
  out.infantry += left;
  return out;
};
const force = (infantry: number): Troops => ({ ...ZERO_TROOPS, infantry });

/** The fewest fighters that win against `level` at least BEST_WIN_RATE of the time. */
export const neededFighters = (level: number, modifier: (infantry: number) => BattleModifier, of: (count: number) => Troops = force): number => {
  let lo = 1;
  let hi = MOST;
  while (lo < hi) {
    const mid = (lo + hi) >> 1;
    if ((battleOdds(of(mid), level, modifier(of(mid).infantry))?.winRate ?? 0) >= BEST_WIN_RATE) hi = mid;
    else lo = mid + 1;
  }
  return lo;
};

/**
 * The march to advise against a target of `level` that stands in `posture` (null when it is not known), from an already-advanced state:
 * the plan it is weakest to, the strongest heroes at home, and enough fighters to win with few losses and carry the loot, never more
 * than are at home. Null for a level no target has.
 */
export const bestMarch = (s: BaseState, background: BackgroundId, level: number, posture: Posture | null): BestMarch | null => {
  const def = npcLevel(level);
  if (def === null) return null;
  const tactic = posture === null ? "assault" : bestTactic(posture);
  const heroes = bestHeroes(s, background, tactic);
  const led = heroBattleModifier(heroes === null ? undefined : snapshotHeroes(s.heroes, heroes), tactic);
  const planned = combineModifiers(led, posture === null ? NO_BATTLE_MODIFIER : combineModifiers(tacticModifier(tactic, posture), kindModifier(posture)));
  const order = kindsAgainst(posture);
  const of = (count: number): Troops => pick(s.troops, order, count);
  const modifier = (infantry: number): BattleModifier => combineModifiers(planned, veteranModifier(s, infantry));
  const needed = neededFighters(level, modifier, of);
  const loot = def.loot.food + def.loot.materiel + def.loot.funds;
  const carriers = Math.ceil(loot / (TROOPS.infantry.carry * (1 + (led.carry ?? 0))));
  // Carrying is worth more hands, but not an army for a patrol: up to three times what the fight takes.
  const wanted = Math.max(Math.ceil(needed * BEST_MARGIN), Math.min(carriers, needed * 3));
  const troops = of(Math.min(FIGHTER_IDS.reduce((n, id) => n + s.troops[id], 0), wanted));
  return { tactic, heroes, troops, odds: battleOdds(troops, level, modifier(troops.infantry)), needed };
};

export const isPosture = (v: unknown): v is Posture => POSTURES.some((p) => p === v);
