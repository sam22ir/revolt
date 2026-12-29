import type { BackgroundId } from "../background.ts";
import type { BuildingId } from "../building-id.ts";
import type { EraId } from "../era-id.ts";
import type { Reward } from "../reward.ts";
import type { TroopId } from "../troop-id.ts";

/**
 * Daily missions and the beginner quest chain (GDD §4.8). Names and goal texts are i18n keys `mission.<id>` and
 * `quest.<id>`. Placeholder balance: every reward is small, earnable by every player, and fills storage only up to the
 * HQ's cap (GDD §8).
 */

// --- Daily missions --------------------------------------------------------------------------------------------

/** What the server counts toward daily missions. Each count is a row per source (an intent, a battle, a help), never a counter. */
export const MISSION_METRICS = [
  "upgrades_started",
  "troops_trained",
  "npc_victories",
  "helps_given",
  "strong_tactics",
  "harvests_started",
  "village_visits",
  "hero_levels",
] as const;
export type MissionMetric = (typeof MISSION_METRICS)[number];

/** The ordinary dailies, then the "final push" ones that open only in the last day before the era jump. */
export const REGULAR_DAILY_MISSION_IDS = ["daily_build", "daily_train", "daily_fight", "daily_help"] as const;
/** The dailies that take turns with the ordinary ones (`dailyIdsFor`), so two days running are not the same. */
export const TURN_DAILY_MISSION_IDS = ["daily_tactic", "daily_harvest", "daily_village", "daily_hero"] as const;
/** Each day offers one mission of each slot: work at home, a fight, a trip out, something for others or for a hero. */
export const DAILY_SLOTS: readonly (readonly [DailyMissionId, DailyMissionId])[] = [
  ["daily_build", "daily_train"],
  ["daily_fight", "daily_tactic"],
  ["daily_harvest", "daily_village"],
  ["daily_help", "daily_hero"],
];
export const FINAL_PUSH_MISSION_IDS = ["push_build", "push_train", "push_fight"] as const;
export const DAILY_MISSION_IDS = [...REGULAR_DAILY_MISSION_IDS, ...TURN_DAILY_MISSION_IDS, ...FINAL_PUSH_MISSION_IDS] as const;
export type DailyMissionId = (typeof DAILY_MISSION_IDS)[number];

export const isDailyMissionId = (v: unknown): v is DailyMissionId => DAILY_MISSION_IDS.some((id) => id === v);

export interface DailyMissionDef {
  readonly metric: MissionMetric;
  /** Count needed today. */
  readonly target: number;
  readonly reward: Reward;
  /** Battle pass XP added to the running season when the mission is claimed. */
  readonly passXp: number;
}

const res = (food: number, materiel: number, funds: number): Reward["resources"] => ({ food, materiel, funds });

export const DAILY_MISSIONS: Readonly<Record<DailyMissionId, DailyMissionDef>> = {
  daily_build: { metric: "upgrades_started", target: 2, reward: { resources: res(200, 200, 300), items: { build_5: 2 } }, passXp: 30 },
  daily_train: { metric: "troops_trained", target: 20, reward: { resources: res(300, 200, 100), items: { train_5: 2 } }, passXp: 30 },
  daily_fight: { metric: "npc_victories", target: 3, reward: { resources: res(200, 300, 200), shards: 1 }, passXp: 40 },
  daily_help: { metric: "helps_given", target: 3, reward: { items: { any_15: 2 } }, passXp: 30 },
  daily_tactic: { metric: "strong_tactics", target: 2, reward: { resources: res(300, 300, 200), shards: 1 }, passXp: 40 },
  daily_harvest: { metric: "harvests_started", target: 2, reward: { resources: res(200, 200, 200), items: { any_5: 2 } }, passXp: 30 },
  daily_village: { metric: "village_visits", target: 1, reward: { resources: { ...res(200, 100, 100), support: 20 } }, passXp: 30 },
  daily_hero: { metric: "hero_levels", target: 1, reward: { resources: res(200, 200, 200), items: { any_15: 1, any_5: 1 } }, passXp: 30 },
  // Final push (last 24 h before the era jump): bigger targets, bigger rewards.
  push_build: { metric: "upgrades_started", target: 3, reward: { resources: res(500, 500, 500), items: { any_15: 1, any_5: 1 } }, passXp: 60 },
  push_train: { metric: "troops_trained", target: 40, reward: { resources: res(600, 300, 300), items: { any_15: 1, any_5: 1 } }, passXp: 60 },
  push_fight: { metric: "npc_victories", target: 5, reward: { resources: res(300, 600, 300), shards: 2 }, passXp: 70 },
};

/** The week's three goals: the same metrics, summed over seven mission days. */
export const WEEKLY_GOAL_IDS = ["weekly_fight", "weekly_build", "weekly_village"] as const;
export type WeeklyGoalId = (typeof WEEKLY_GOAL_IDS)[number];

export const isWeeklyGoalId = (v: unknown): v is WeeklyGoalId => WEEKLY_GOAL_IDS.some((id) => id === v);

export const WEEKLY_GOALS: Readonly<Record<WeeklyGoalId, DailyMissionDef>> = {
  weekly_fight: { metric: "npc_victories", target: 20, reward: { resources: res(1500, 1500, 1000), shards: 6, items: { train_60: 1, heal_60: 1 } }, passXp: 150 },
  weekly_build: { metric: "upgrades_started", target: 10, reward: { resources: res(1200, 1200, 1500), items: { build_60: 3, any_60: 1 } }, passXp: 120 },
  weekly_village: { metric: "village_visits", target: 5, reward: { resources: { ...res(1000, 800, 800), support: 100 }, shards: 4, items: { any_60: 1 } }, passXp: 120 },
};

/**
 * The daily reset is at local midnight of the background's country, so it does not land mid-afternoon for anyone:
 * Algeria is UTC+1 and Vietnam UTC+7, neither with daylight saving time.
 */
export const DAILY_RESET_OFFSET_MS: Readonly<Record<BackgroundId, number>> = {
  algeria: 1 * 60 * 60_000,
  vietnam: 7 * 60 * 60_000,
};

// --- Beginner quests -------------------------------------------------------------------------------------------

/** A quest's goal, checked against the base (and whether the player is in an alliance), never against a counter. */
export type QuestGoal =
  | { readonly kind: "building_level"; readonly building: BuildingId; readonly level: number }
  | { readonly kind: "troops_total"; readonly count: number }
  | { readonly kind: "heroes_owned"; readonly count: number }
  | { readonly kind: "hero_victories"; readonly count: number }
  | { readonly kind: "chapters_claimed"; readonly count: number }
  | { readonly kind: "in_alliance" }
  /** Troops of one type owned (at home or out on marches). */
  | { readonly kind: "troop_type"; readonly troop: TroopId; readonly count: number }
  /** Hero-led victories won since the server's jump to the modern era (all of them, for a base with no jump record). */
  | { readonly kind: "era_victories"; readonly count: number }
  /** Villages the player has helped at least once. */
  | { readonly kind: "villages_helped"; readonly count: number };

export const QUEST_IDS = [
  "first_farm",
  "first_armory",
  "first_treasury",
  "first_troops",
  "first_barracks",
  "first_hall",
  "first_hero",
  "first_victory",
  "first_chapter",
  "first_alliance",
  "first_hq",
  // The modern era's chain (docs: modern-era goals). Shown only once the server has made the jump, after the beginner chain.
  "modern_well",
  "modern_oil",
  "modern_snipers",
  "modern_tanks",
  "modern_trucks",
  "modern_camps",
  "modern_village",
  "modern_hq",
] as const;
export type QuestId = (typeof QUEST_IDS)[number];

export const isQuestId = (v: unknown): v is QuestId => QUEST_IDS.some((id) => id === v);

export interface QuestDef {
  readonly goal: QuestGoal;
  readonly reward: Reward;
  /** The era this quest appears in; the first era when absent. A modern base still finishes any beginner quest it has left. */
  readonly era?: EraId;
}

/** In chain order: a quest can be claimed only once every quest before it is claimed. */
export const QUESTS: Readonly<Record<QuestId, QuestDef>> = {
  first_farm: { goal: { kind: "building_level", building: "farm", level: 2 }, reward: { resources: res(300, 200, 200) } },
  first_armory: { goal: { kind: "building_level", building: "armory", level: 2 }, reward: { resources: res(200, 300, 200) } },
  first_treasury: { goal: { kind: "building_level", building: "treasury", level: 2 }, reward: { resources: res(200, 200, 300) } },
  first_troops: { goal: { kind: "troops_total", count: 20 }, reward: { resources: res(400, 200, 0) } },
  first_barracks: { goal: { kind: "building_level", building: "barracks", level: 2 }, reward: { resources: res(300, 400, 300), items: { train_5: 3 } } },
  // The hero hall must be level 2 before a hero can be drawn (HERO_DRAW_MIN_HALL), so the chain asks for it first. The reward
  // keeps at least the draw's funds (HERO_DRAW_COST) in hand after the upgrade.
  first_hall: { goal: { kind: "building_level", building: "hero_hall", level: 2 }, reward: { resources: res(200, 200, 400) } },
  first_hero: { goal: { kind: "heroes_owned", count: 1 }, reward: { resources: res(300, 300, 300) } },
  first_victory: { goal: { kind: "hero_victories", count: 1 }, reward: { resources: res(400, 400, 200), shards: 2 } },
  first_chapter: { goal: { kind: "chapters_claimed", count: 1 }, reward: { resources: res(400, 400, 400) } },
  first_alliance: { goal: { kind: "in_alliance" }, reward: { items: { any_15: 2, any_5: 2 } } },
  first_hq: { goal: { kind: "building_level", building: "hq", level: 3 }, reward: { resources: res(600, 600, 600), items: { any_15: 2, any_5: 2 } } },
  // Modern era. Rewards are a few hours of the producer they point at, so they speed the step along without replacing it.
  modern_well: { era: "modern", goal: { kind: "building_level", building: "well", level: 3 }, reward: { resources: { ...res(0, 0, 200), water: 250 } } },
  modern_oil: { era: "modern", goal: { kind: "building_level", building: "oil_depot", level: 3 }, reward: { resources: { ...res(0, 200, 0), fuel: 200 } } },
  modern_snipers: { era: "modern", goal: { kind: "troop_type", troop: "sniper", count: 10 }, reward: { resources: { ...res(300, 0, 0), water: 120 } } },
  modern_tanks: { era: "modern", goal: { kind: "troop_type", troop: "tank", count: 3 }, reward: { resources: { ...res(0, 300, 0), fuel: 150 } } },
  modern_trucks: { era: "modern", goal: { kind: "troop_type", troop: "truck", count: 2 }, reward: { resources: { ...res(0, 200, 0), fuel: 100 }, items: { any_15: 1, any_5: 1 } } },
  modern_camps: { era: "modern", goal: { kind: "era_victories", count: 3 }, reward: { resources: { ...res(300, 300, 300), water: 150 }, shards: 2 } },
  modern_village: { era: "modern", goal: { kind: "villages_helped", count: 2 }, reward: { resources: { ...res(300, 0, 200), support: 40 } } },
  modern_hq: { era: "modern", goal: { kind: "building_level", building: "hq", level: 5 }, reward: { resources: res(800, 800, 800), items: { any_15: 2, any_5: 2 } } },
};
