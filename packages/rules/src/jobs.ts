import type { BaseState } from "./base-state.ts";

/** Everything in the base that runs on a clock: the two teams' upgrades, the barracks' batch, the infirmary's, and the academy's study. */
export const JOB_KINDS = ["upgrade", "upgrade2", "training", "healing", "study"] as const;
export type JobKind = (typeof JOB_KINDS)[number];

export const isJobKind = (v: unknown): v is JobKind => JOB_KINDS.some((k) => k === v);

const FIELD = { upgrade: "queue", upgrade2: "queue2", training: "training", healing: "healing", study: "study" } as const;

export interface RunningJob {
  readonly startedAt: number;
  readonly endsAt: number;
}

/** The running job of this kind on an already-advanced state, or null (nothing running, or already finished by `now`). */
export const runningJob = (state: BaseState, kind: JobKind, now: number): RunningJob | null => {
  const job = state[FIELD[kind]] ?? null;
  return job === null || job.endsAt <= now ? null : { startedAt: job.startedAt, endsAt: job.endsAt };
};

/**
 * Moves a running job's end earlier by `ms`, never before `now`, the job's start, or the time already
 * settled (so time going backwards cannot undo anything). `state` must be advanced to `now`.
 */
export const shortenJob = (state: BaseState, kind: JobKind, ms: number, now: number): { state: BaseState; changed: boolean } => {
  const job = runningJob(state, kind, now);
  if (job === null || !(ms > 0)) return { state, changed: false };
  const floor = Math.max(now, state.lastUpdated, job.startedAt);
  const endsAt = Math.max(job.endsAt - ms, floor);
  if (endsAt >= job.endsAt) return { state, changed: false };
  return { state: { ...state, [FIELD[kind]]: { ...state[FIELD[kind]], endsAt } }, changed: true };
};
