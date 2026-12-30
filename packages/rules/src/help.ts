import { HELP_REDUCTION_MS, HELP_SHARE } from "./data/alliance.ts";
import { runningJob, shortenJob, type RunningJob } from "./jobs.ts";

/** The jobs a friend's hand can shorten: the first and second builders' upgrades, the barracks' batch, and the infirmary's. */
export const HELP_KINDS = ["upgrade", "upgrade2", "training", "healing"] as const;
export type HelpKind = (typeof HELP_KINDS)[number];

export const isHelpKind = (v: unknown): v is HelpKind => HELP_KINDS.some((k) => k === v);

export type HelpableJob = RunningJob;

/** Whether a job of this kind is an upgrade, by either team. */
export const isUpgradeKind = (kind: HelpKind): boolean => kind === "upgrade" || kind === "upgrade2";

export const helpableJob = runningJob;
export const reduceJob = shortenJob;

/** How much one help takes off a job that ran for `job` in all: a share of a long one, never less than a minute. `more` is the helped player's messengers. */
export const helpMs = (job: RunningJob, more = 0): number => Math.floor(Math.max(HELP_REDUCTION_MS, (job.endsAt - job.startedAt) * HELP_SHARE) * (1 + Math.max(0, more)));
