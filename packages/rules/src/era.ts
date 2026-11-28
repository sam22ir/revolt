import { ERA_NOTICE_MS, ERA_TRANSITION_MS, ERA_TROOPS } from "./data/eras.ts";
import { FIRST_ERA, type EraId } from "./era-id.ts";
import type { TroopId } from "./troop-id.ts";

/**
 * Where a server stands in its eras at `now`, from the time it opened (both epoch ms, passed in by the caller).
 * Pure: the same `openedAt` and `now` give the same answer on client and server, and nothing ticks.
 */
export interface EraTimeline {
  readonly era: EraId;
  /** When the server opened, or null when it has no recorded opening (it then stays in the first era). */
  readonly openedAt: number | null;
  /** When the coming transition is announced; null without an opening. */
  readonly noticeAt: number | null;
  /** When the server moves to the modern era; null without an opening. */
  readonly transitionAt: number | null;
  /** True from `noticeAt` until the transition: the countdown and its scenario show. */
  readonly noticeActive: boolean;
}

/** The timeline of a server that opened at `openedAt`. A `now` before the opening (a clock gone back) is the first era. */
export const eraTimeline = (openedAt: number | null, now: number): EraTimeline => {
  if (openedAt === null || !Number.isFinite(openedAt)) {
    return { era: FIRST_ERA, openedAt: null, noticeAt: null, transitionAt: null, noticeActive: false };
  }
  const transitionAt = openedAt + ERA_TRANSITION_MS;
  const noticeAt = transitionAt - ERA_NOTICE_MS;
  const era: EraId = now >= transitionAt ? "modern" : FIRST_ERA;
  return { era, openedAt, noticeAt, transitionAt, noticeActive: now >= noticeAt && now < transitionAt };
};

/** Whether `troop` can be trained in `era`: infantry in both, snipers and tanks only once the modern era has begun. */
export const eraTrainsTroop = (era: EraId, troop: TroopId): boolean => ERA_TROOPS[era].includes(troop);
