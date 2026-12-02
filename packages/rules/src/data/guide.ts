import type { BuildingId } from "../building-id.ts";
import type { Reward } from "../reward.ts";
import { mapResources, type Resources } from "../resources.ts";
import { ZERO_TROOPS, type Troops } from "../troops.ts";
import { BUILDINGS } from "./buildings.ts";
import { TROOPS } from "./troops.ts";

/** The buildings the opening builds from 0 to 1, in the order the player is walked through them (GDD 4.11). The well is a modern-era building and is not part of the opening. */
export const GUIDE_BUILDS = ["hq", "farm", "armory", "barracks", "watchtower"] as const satisfies readonly BuildingId[];

/** Infantry the opening trains (the `train` step needs them all). */
export const GUIDE_RECRUITS = 10;

/** What the opening costs in food, materiel and funds: the builds' first-level costs plus the recruits. The piles pay exactly this. */
export const GUIDE_COST: Resources = mapResources(
  (r) => GUIDE_BUILDS.reduce((n, id) => n + BUILDINGS[id].levels[0]!.cost[r], 0) + GUIDE_RECRUITS * TROOPS.infantry.cost[r],
);

/** The loot piles, by the prop they are: crates, sacks, strongbox. Each is collected once. */
export const GUIDE_LOOT_IDS = ["crates", "sacks", "strongbox"] as const;
export type GuideLootId = (typeof GUIDE_LOOT_IDS)[number];

export const GUIDE_LOOT: Readonly<Record<GuideLootId, Reward>> = {
  crates: { resources: { materiel: GUIDE_COST.materiel } },
  sacks: { resources: { food: GUIDE_COST.food } },
  strongbox: { resources: { funds: GUIDE_COST.funds } },
};

/** The first Ash Legion raid: a weak patrol of six infantry. */
export const GUIDE_RAID_FORCE: Troops = { ...ZERO_TROOPS, infantry: 6 };
/** Fixed seed of the first raid: the same base always fights the same battle. */
export const GUIDE_RAID_SEED = 1_113_001;
/** Reward for the first raid, held or lost. Granted once, on the `raid` step; the opening ends either way. */
export const GUIDE_RAID_REWARD: Reward = { resources: { food: 100, materiel: 100, funds: 100 } };
