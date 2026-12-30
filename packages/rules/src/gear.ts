import type { BaseState, MarchOutcome, MarchState } from "./base-state.ts";
import { GEAR_CHANCE, GEAR_EFFECT, GEAR_GRADE_FROM, GEAR_MERGE, GEAR_SLOTS, MAX_GEAR_GRADE, type GearSlot } from "./data/gear.ts";
import type { HeroStat } from "./data/heroes.ts";
import type { HeroId } from "./hero-id.ts";
import { npcLevel } from "./npc-battle.ts";
import { hash32 } from "./rng.ts";
import { stringSeed } from "./string-seed.ts";

/** A piece of equipment, `<slot>_<grade>`: `cloak_3`. */
export type GearId = `${GearSlot}_${number}`;

/** What a hero wears: the grade in each place. */
export type Worn = Readonly<Partial<Record<GearSlot, number>>>;

/** The equipment a player owns: what lies in the chest, and what each hero wears. */
export interface Gear {
  readonly chest: Readonly<Partial<Record<GearId, number>>>;
  readonly worn: Readonly<Partial<Record<HeroId, Worn>>>;
}

export const NO_GEAR: Gear = { chest: {}, worn: {} };

export const gearId = (slot: GearSlot, grade: number): GearId => `${slot}_${grade}`;

export const parseGearId = (v: unknown): { readonly slot: GearSlot; readonly grade: number } | null => {
  if (typeof v !== "string") return null;
  const [slot, grade, more] = v.split("_");
  const n = Number(grade);
  return more === undefined && GEAR_SLOTS.some((s) => s === slot) && Number.isInteger(n) && n >= 1 && n <= MAX_GEAR_GRADE && String(n) === grade ? { slot: slot as GearSlot, grade: n } : null;
};

export const isGearSlot = (v: unknown): v is GearSlot => GEAR_SLOTS.some((s) => s === v);

export const gearValue = (slot: GearSlot, grade: number): number => GEAR_EFFECT[slot].values[grade - 1] ?? 0;

/** What `worn` adds to `stat`. */
export const wornStat = (worn: Worn | undefined, stat: HeroStat): number =>
  worn === undefined ? 0 : GEAR_SLOTS.reduce((n, s) => (GEAR_EFFECT[s].stat === stat ? n + gearValue(s, worn[s] ?? 0) : n), 0);

const put = (chest: Gear["chest"], id: GearId, by: number): Gear["chest"] => {
  const n = (chest[id] ?? 0) + by;
  const { [id]: _was, ...rest } = chest;
  return n > 0 ? { ...rest, [id]: n } : rest;
};

const withGear = (s: BaseState, gear: Gear): BaseState => ({ ...s, heroes: { ...s.heroes, gear } });
const gearOf = (s: BaseState): Gear => s.heroes.gear ?? NO_GEAR;

export const addGear = (s: BaseState, id: GearId): BaseState => withGear(s, { ...gearOf(s), chest: put(gearOf(s).chest, id, 1) });

/** What a victory over a target of `level` leaves behind, or null. Fixed by the march's id, so the server's report and the base agree. */
export const gearFound = (marchId: string, level: number, result: MarchOutcome["result"]): GearId | null => {
  const def = npcLevel(level);
  if (result !== "victory" || def === null) return null;
  const seed = stringSeed(marchId);
  if (def.kind !== "garrison" && def.kind !== "fortified_line" && hash32(seed, 97) % 100 >= GEAR_CHANCE) return null;
  const row = GEAR_GRADE_FROM.find((r) => level >= r.level)!;
  const better = def.kind === "garrison" || def.kind === "fortified_line" || hash32(seed, 98) % 100 < row.better;
  return gearId(GEAR_SLOTS[hash32(seed, 99) % GEAR_SLOTS.length]!, row.grade + (better ? 1 : 0));
};

/** A victorious march brings its find home. Harvests and visits find nothing. */
export const bringGear = (s: BaseState, march: MarchState | undefined, outcome: MarchOutcome): BaseState => {
  if (march === undefined || march.siteId !== undefined || march.aid !== undefined || march.guard !== undefined || march.work !== undefined) return s;
  const id = gearFound(march.id, march.target.level, outcome.result);
  return id === null ? s : addGear(s, id);
};

export const GEAR_BLOCK_REASONS = ["not_owned", "no_piece", "hero_busy", "too_few", "top_grade", "nothing_worn"] as const;
export type GearBlockReason = (typeof GEAR_BLOCK_REASONS)[number];
export type GearResult = { readonly ok: true; readonly state: BaseState } | { readonly ok: false; readonly reason: GearBlockReason; readonly state: BaseState };

const isOut = (s: BaseState, hero: HeroId): boolean => s.marches.some((m) => m.heroes !== undefined && (m.heroes.lead === hero || m.heroes.deputies.includes(hero)));

/** Puts a piece of the chest on a hero; what they wore there goes back into it. */
export const wearGear = (s: BaseState, hero: HeroId, id: GearId): GearResult => {
  const piece = parseGearId(id);
  const gear = gearOf(s);
  const refuse = (reason: GearBlockReason): GearResult => ({ ok: false, reason, state: s });
  if (s.heroes.owned[hero] === undefined) return refuse("not_owned");
  if (piece === null || (gear.chest[id] ?? 0) < 1) return refuse("no_piece");
  if (isOut(s, hero)) return refuse("hero_busy");
  const had = gear.worn[hero]?.[piece.slot];
  let chest = put(gear.chest, id, -1);
  if (had !== undefined) chest = put(chest, gearId(piece.slot, had), 1);
  return { ok: true, state: withGear(s, { chest, worn: { ...gear.worn, [hero]: { ...gear.worn[hero], [piece.slot]: piece.grade } } }) };
};

/** Takes a piece off a hero, back into the chest. */
export const takeOffGear = (s: BaseState, hero: HeroId, slot: GearSlot): GearResult => {
  const gear = gearOf(s);
  const grade = gear.worn[hero]?.[slot];
  if (grade === undefined) return { ok: false, reason: "nothing_worn", state: s };
  if (isOut(s, hero)) return { ok: false, reason: "hero_busy", state: s };
  const { [slot]: _was, ...rest } = gear.worn[hero] ?? {};
  return { ok: true, state: withGear(s, { chest: put(gear.chest, gearId(slot, grade), 1), worn: { ...gear.worn, [hero]: rest } }) };
};

/** Three pieces of one kind become one of the next grade. */
export const mergeGear = (s: BaseState, id: GearId): GearResult => {
  const piece = parseGearId(id);
  const gear = gearOf(s);
  if (piece === null) return { ok: false, reason: "no_piece", state: s };
  if (piece.grade >= MAX_GEAR_GRADE) return { ok: false, reason: "top_grade", state: s };
  if ((gear.chest[id] ?? 0) < GEAR_MERGE) return { ok: false, reason: "too_few", state: s };
  return { ok: true, state: withGear(s, { ...gear, chest: put(put(gear.chest, id, -GEAR_MERGE), gearId(piece.slot, piece.grade + 1), 1) }) };
};
