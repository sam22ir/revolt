import type { AllianceBuildSite } from "./alliance-build.ts";
import { ALLIANCE_CREW_MAX } from "./data/alliance-buildings.ts";

/**
 * How an alliance building goes up (GDD §4.7): the soldiers at the site are its builders. The work is counted in soldier-milliseconds:
 * `workers` soldiers do it in `ms`, half of them take twice as long, and twice as many half as long, up to ALLIANCE_CREW_MAX times that
 * number. Nothing else makes it quicker: no speed-up works here, only more soldiers.
 */
export interface BuildNeeds {
  readonly workers: number;
  readonly ms: number;
}

/** All the work of a build, in soldier-milliseconds. */
export const wholeWork = (need: BuildNeeds): number => need.workers * need.ms;

/** The most soldiers that find work on a build at once. */
export const crewMax = (need: Pick<BuildNeeds, "workers">): number => need.workers * ALLIANCE_CREW_MAX;

type Work = Pick<AllianceBuildSite, "workers" | "workDone" | "workAt">;

/** The work done by `at`, never more than all of it. Time that goes backwards undoes nothing. */
export const workBy = (site: Work, need: BuildNeeds, at: number): number =>
  Math.min(wholeWork(need), (site.workDone ?? 0) + (site.workAt == null ? 0 : site.workers * Math.max(0, at - site.workAt)));

/** When those at the site will be done, or null while nobody is there. */
export const workEndsAt = (site: Work, need: BuildNeeds): number | null =>
  site.workers <= 0 || site.workAt == null ? null : site.workAt + Math.ceil(Math.max(0, wholeWork(need) - (site.workDone ?? 0)) / site.workers);
