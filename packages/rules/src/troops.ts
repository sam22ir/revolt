import { LEGACY_TROOP_IDS, TROOP_IDS, type TroopId } from "./troop-id.ts";

/** Unit counts per troop type. Always non-negative integers. */
export type Troops = Readonly<Record<TroopId, number>>;

export const ZERO_TROOPS: Troops = { infantry: 0, sniper: 0, tank: 0 };

export const mapTroops = (fn: (id: TroopId) => number): Troops => {
  const out: Record<TroopId, number> = { ...ZERO_TROOPS };
  for (const id of TROOP_IDS) out[id] = fn(id);
  return out;
};

export const addTroops = (a: Troops, b: Troops): Troops => mapTroops((id) => a[id] + b[id]);

export const subtractTroops = (a: Troops, b: Troops): Troops => mapTroops((id) => a[id] - b[id]);

export const totalTroops = (t: Troops): number => TROOP_IDS.reduce((n, id) => n + t[id], 0);

/** True if `have` holds at least `need` of every type. */
export const hasTroops = (have: Troops, need: Troops): boolean => TROOP_IDS.every((id) => have[id] >= need[id]);

/** Largest count accepted anywhere; keeps arithmetic far from float precision limits. */
export const MAX_TROOP_COUNT = 1_000_000;

const isCount = (v: unknown): v is number =>
  typeof v === "number" && Number.isInteger(v) && v >= 0 && v <= MAX_TROOP_COUNT;

/** Shape check for untrusted troop counts: every type present, non-negative integers, no extra keys read. */
export const isTroops = (v: unknown): v is Troops =>
  typeof v === "object" && v !== null && TROOP_IDS.every((id) => isCount((v as Record<string, unknown>)[id]));

/** Untrusted partial counts (e.g. a march intent) to full `Troops`; missing types are 0. Null if any value is invalid. */
export const parseTroops = (v: unknown): Troops | null => {
  if (typeof v !== "object" || v === null || Array.isArray(v)) return null;
  const rec = v as Record<string, unknown>;
  for (const key of Object.keys(rec)) if (!TROOP_IDS.some((id) => id === key)) return null;
  const out = mapTroops((id) => (rec[id] === undefined ? 0 : (rec[id] as number)));
  return isTroops(out) ? out : null;
};

/**
 * Saved troop counts from an older shape: scouts, heavy troops and porters (before the infantry-only change) become
 * infantry one for one, so nobody loses units, and types added since the counts were saved (snipers, tanks) start at 0.
 * Anything that is not a plain record is returned unchanged for the shape checks to judge.
 */
export const migrateTroops = (v: unknown): unknown => {
  if (typeof v !== "object" || v === null || Array.isArray(v)) return v;
  const rec = v as Record<string, unknown>;
  if (!LEGACY_TROOP_IDS.some((id) => id in rec)) {
    if (TROOP_IDS.every((id) => id in rec)) return v;
    const filled: Record<string, unknown> = { ...rec };
    for (const id of TROOP_IDS) if (!(id in filled)) filled[id] = 0;
    return filled;
  }
  const out: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(rec)) if (!LEGACY_TROOP_IDS.some((id) => id === key)) out[key] = value;
  let infantry = rec.infantry ?? 0;
  for (const id of LEGACY_TROOP_IDS) {
    const n = rec[id];
    if (n === undefined || n === 0) continue;
    if (typeof infantry !== "number" || typeof n !== "number") return v;
    infantry += n;
  }
  out.infantry = infantry;
  for (const id of TROOP_IDS) if (!(id in out)) out[id] = 0;
  return out;
};
