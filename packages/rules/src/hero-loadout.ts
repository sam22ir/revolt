import type { BaseState, MarchHeroes } from "./base-state.ts";
import type { BattleModifier } from "./battle.ts";
import { NO_BATTLE_MODIFIER } from "./battle.ts";
import { HEROES } from "./data/heroes.ts";
import { HERO_LEVEL_EFFECT_STEP, HERO_MIN_DAMAGE_TAKEN } from "./data/hero-progression.ts";
import { wornStat, type Worn } from "./gear.ts";
import { HERO_IDS, type HeroId } from "./hero-id.ts";
import type { HeroStat, SkillDef } from "./data/heroes.ts";
import type { Tactic } from "./data/tactics.ts";
import type { HeroRoster } from "./hero-roster.ts";
import { FIGHTER_IDS, type TroopId } from "./troop-id.ts";

export const MAX_DEPUTIES = 2;

export const HERO_LOADOUT_BLOCK_REASONS = ["too_many_deputies", "not_owned", "duplicate_hero", "hero_busy"] as const;
export type HeroLoadoutBlockReason = (typeof HERO_LOADOUT_BLOCK_REASONS)[number];

/** Who a march takes: one lead (its command skill counts) and up to two deputies (passives only). */
export interface HeroLoadout {
  readonly lead: HeroId;
  readonly deputies: readonly HeroId[];
}

const isHeroId = (v: unknown): v is HeroId => HERO_IDS.some((id) => id === v);

/**
 * Shape check for an untrusted loadout from a client: `{ lead, deputies? }` with known hero ids and at most
 * MAX_DEPUTIES deputies. Ownership, duplicates and busy heroes are `checkLoadout`'s job, against the state.
 */
export const parseHeroLoadout = (v: unknown): HeroLoadout | null => {
  if (typeof v !== "object" || v === null || Array.isArray(v)) return null;
  const { lead, deputies = [] } = v as { lead?: unknown; deputies?: unknown };
  if (!isHeroId(lead) || !Array.isArray(deputies) || deputies.length > MAX_DEPUTIES) return null;
  if (!deputies.every(isHeroId)) return null;
  return { lead, deputies: [...deputies] };
};

export const loadoutIds = (loadout: HeroLoadout): readonly HeroId[] => [loadout.lead, ...loadout.deputies];

/** Heroes that are out on a march right now (the marches list is advanced first, so returned heroes are free). */
export const heroesOnMarch = (state: BaseState): ReadonlySet<HeroId> => {
  const busy = new Set<HeroId>();
  for (const m of state.marches) for (const id of m.heroes ? loadoutIds(m.heroes) : []) busy.add(id);
  return busy;
};

/** Checks a loadout against an already-advanced state. */
export const checkLoadout = (state: BaseState, loadout: HeroLoadout): HeroLoadoutBlockReason | null => {
  if (loadout.deputies.length > MAX_DEPUTIES) return "too_many_deputies";
  const ids = loadoutIds(loadout);
  if (new Set(ids).size !== ids.length) return "duplicate_hero";
  if (ids.some((id) => state.heroes.owned[id] === undefined)) return "not_owned";
  const busy = heroesOnMarch(state);
  if (ids.some((id) => busy.has(id))) return "hero_busy";
  return null;
};

/** Freezes the loadout with the levels it has at departure, so a later level-up cannot change a march's battle. */
export const snapshotHeroes = (roster: HeroRoster, loadout: HeroLoadout): MarchHeroes => {
  const levels: Partial<Record<HeroId, number>> = {};
  for (const id of loadoutIds(loadout)) levels[id] = roster.owned[id]?.level ?? 1;
  const gear: Partial<Record<HeroId, Worn>> = {};
  for (const id of loadoutIds(loadout)) {
    const worn = roster.gear?.worn[id];
    if (worn !== undefined && Object.keys(worn).length > 0) gear[id] = worn;
  }
  return { lead: loadout.lead, deputies: [...loadout.deputies], levels, ...(Object.keys(gear).length === 0 ? {} : { gear }) };
};

const scaled = (skill: SkillDef, level: number): number => skill.value * (1 + HERO_LEVEL_EFFECT_STEP * (level - 1));

/** The skills that count for a march: everything the lead knows, and the deputies' passives, each at the hero's level. */
const activeSkills = (heroes: MarchHeroes): { readonly skill: SkillDef; readonly hero: HeroId; readonly value: number }[] =>
  loadoutIds(heroes).flatMap((id, i) => {
    const def = HEROES[id];
    const level = heroes.levels[id] ?? 1;
    return (i === 0 ? [def.command, ...def.passives] : [...def.passives]).map((skill) => ({ skill, hero: id, value: scaled(skill, level) }));
  });

/** The heroes' total for one stat, e.g. 0.36 for a march 36% faster. */
export const heroStat = (heroes: MarchHeroes | undefined, stat: HeroStat): number =>
  heroes === undefined ? 0 : activeSkills(heroes).reduce((n, s) => (s.skill.stat === stat ? n + s.value : n), 0) + gearStat(heroes, stat);

/** What the equipment of everyone on the march adds to `stat`. */
const gearStat = (heroes: MarchHeroes, stat: HeroStat): number => (heroes.gear === undefined ? 0 : loadoutIds(heroes).reduce((n, id) => n + wornStat(heroes.gear?.[id], stat), 0));

/**
 * The battle modifier for a march's heroes. `attack` raises only the damage of a hero's specialty troops, and so do the skills
 * of the `tactic` the march fights with; `damageTaken` cuts what the whole force loses, floored at `HERO_MIN_DAMAGE_TAKEN`.
 * Pure: the same heroes, levels and tactic give the same numbers on client and server.
 */
export const heroBattleModifier = (heroes: MarchHeroes | undefined, tactic?: Tactic): BattleModifier => {
  if (heroes === undefined) return NO_BATTLE_MODIFIER;
  const attack: Record<TroopId, number> = { ...NO_BATTLE_MODIFIER.attack };
  let reduction = 0;
  for (const { skill, hero, value } of activeSkills(heroes)) {
    if (skill.stat === "attack" || (tactic !== undefined && skill.stat === tactic)) attack[HEROES[hero].specialty] += value;
    else if (skill.stat === "defense") reduction += value;
  }
  attack[HEROES[heroes.lead].specialty] += gearStat(heroes, "attack");
  reduction += gearStat(heroes, "defense");
  const care = heroStat(heroes, "care");
  const carry = heroStat(heroes, "carry");
  // Whoever leads the mountain fighters leads the scouts and the saboteurs too.
  for (const id of FIGHTER_IDS) attack[id] = attack.infantry;
  return { attack, damageTaken: Math.max(HERO_MIN_DAMAGE_TAKEN, 1 - reduction), ...(care > 0 ? { care } : {}), ...(carry > 0 ? { carry } : {}) };
};
