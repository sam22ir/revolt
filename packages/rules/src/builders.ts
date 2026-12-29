import type { BaseState, UpgradeJob } from "./base-state.ts";
import type { BuildingId } from "./building-id.ts";
import { SECOND_BUILDER_HQ } from "./data/builders.ts";

type Queues = Pick<BaseState, "queue" | "queue2" | "levels">;

/** Teams of builders the camp has. A team that is already at work finishes, whatever the level says. */
export const builderCount = (s: Pick<BaseState, "levels">): number => (s.levels.hq >= SECOND_BUILDER_HQ ? 2 : 1);

/** The upgrades under way, first team first. */
export const upgradeJobs = (s: Queues): readonly UpgradeJob[] => [s.queue, s.queue2 ?? null].filter((j): j is UpgradeJob => j !== null);

/** The team that is free to start: 1, 2, or null when all are at work. */
export const freeBuilder = (s: Queues): 1 | 2 | null => (s.queue === null ? 1 : builderCount(s) >= 2 && (s.queue2 ?? null) === null ? 2 : null);

export const isUpgrading = (s: Queues, building: BuildingId): boolean => upgradeJobs(s).some((j) => j.building === building);
