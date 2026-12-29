import { runningJob, shortenJob, type RunningJob } from "./jobs.ts";

/** The jobs an ally's hand or a bought token can shorten: the first and second builders' upgrades, and the barracks' batch. */
export const HELP_KINDS = ["upgrade", "upgrade2", "training"] as const;
export type HelpKind = (typeof HELP_KINDS)[number];

export const isHelpKind = (v: unknown): v is HelpKind => HELP_KINDS.some((k) => k === v);

export type HelpableJob = RunningJob;

/** Whether a job of this kind is an upgrade, by either team. */
export const isUpgradeKind = (kind: HelpKind): boolean => kind !== "training";

export const helpableJob = runningJob;
export const reduceJob = shortenJob;
