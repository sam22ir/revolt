import type { Resources } from "../resources.ts";
import { ZERO_TROOPS, type Troops } from "../troops.ts";

/**
 * Colonial NPC targets (GDD §2.1, §4.5): an army and its institutions, never a people (GDD §6).
 * Names and descriptions are i18n keys `npc.<kind>.*`.
 */
export const NPC_KINDS = ["patrol", "convoy", "outpost", "garrison", "fortified_line"] as const;
export type NpcKind = (typeof NPC_KINDS)[number];

export interface NpcLevelDef {
  readonly level: number;
  readonly kind: NpcKind;
  readonly defenders: Troops;
  /** Taken home by a victorious march, up to its carry capacity. */
  readonly loot: Resources;
  /** Too strong for one player: only an alliance rally may attack it. */
  readonly rallyOnly: boolean;
  /** What a victory is worth to events and to the alliance's fort. It grows slower than the level, so a strong player does not empty them alone. */
  readonly worth: number;
  /** Paid once, on top of the loot, the first time a player beats this level. Null for the region strongholds. */
  readonly firstWin: { readonly resources: Resources; readonly shards: number } | null;
}

const t = (infantry: number): Troops => ({ ...ZERO_TROOPS, infantry });
const r = (food: number, materiel: number, funds: number, support = 0): Resources => ({ food, materiel, funds, support, water: 0, fuel: 0 });
const row = (level: number, kind: NpcKind, infantry: number, worth: number, loot: Resources, first: Resources, shards = 0): NpcLevelDef => ({
  level, kind, defenders: t(infantry), loot, rallyOnly: false, worth, firstWin: { resources: first, shards },
});

/**
 * The ladder (docs/GDD.md 4.5): fifteen levels a player climbs alone, with a garrison to break at every fifth. Each asks for roughly a third
 * to two thirds more fighters than the last, so the next one is always in sight: the first five go by in a day, the tenth in under a week,
 * the last in two or three weeks. Tuned with
 * tools/progress-sim.ts. Row `i` is level `i + 1`; the last row is the strongholds that hold the regions (STRONGHOLD_LEVEL).
 */
export const NPC_LEVELS: readonly NpcLevelDef[] = [
  row(1, "patrol", 6, 1, r(300, 200, 150), r(200, 200, 200, 10)),
  row(2, "convoy", 16, 2, r(550, 450, 300), r(300, 300, 300, 15)),
  row(3, "outpost", 34, 3, r(850, 650, 450), r(500, 500, 500, 20), 2),
  row(4, "patrol", 65, 4, r(1200, 900, 600), r(700, 700, 700, 25)),
  row(5, "garrison", 125, 6, r(2600, 2000, 1400), r(1500, 1500, 1500, 60), 8),
  row(6, "convoy", 185, 5, r(1900, 1500, 1000), r(1200, 1200, 1200, 40)),
  row(7, "outpost", 280, 6, r(2300, 1800, 1200), r(1600, 1600, 1600, 50), 4),
  row(8, "patrol", 420, 6, r(2700, 2100, 1400), r(2000, 2000, 2000, 60)),
  row(9, "convoy", 620, 7, r(3200, 2500, 1700), r(2600, 2600, 2600, 70)),
  row(10, "garrison", 1000, 10, r(6500, 5000, 3500), r(5000, 5000, 5000, 200), 16),
  row(11, "outpost", 1350, 8, r(4300, 3400, 2300), r(4000, 4000, 4000, 120), 6),
  row(12, "patrol", 1800, 8, r(5000, 3900, 2600), r(5000, 5000, 5000, 140)),
  row(13, "convoy", 2400, 9, r(5800, 4500, 3000), r(6000, 6000, 6000, 160)),
  row(14, "outpost", 3200, 9, r(6700, 5200, 3500), r(7000, 7000, 7000, 180), 8),
  row(15, "garrison", 4800, 14, r(13000, 10000, 7000), r(12000, 12000, 12000, 500), 30),
  { level: 16, kind: "fortified_line", defenders: t(500), loot: r(6000, 4500, 3000), rallyOnly: true, worth: 10, firstWin: null },
];

/** The strongest target one player can march on. */
export const MAX_TARGET_LEVEL = 15;
/** The strongholds, one per region: a rally's target. Not a rung of the ladder; the client shows it by name, not by number. */
export const STRONGHOLD_LEVEL = NPC_LEVELS.length;

/** A defeated target reappears elsewhere after this long. */
export const NPC_RESPAWN_MS = 10 * 60_000;
