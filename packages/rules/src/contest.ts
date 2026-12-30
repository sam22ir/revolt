import { CONTEST_LEAST, CONTEST_PRIZES } from "./data/contest.ts";
import type { Reward } from "./reward.ts";

export const contestClaimKey = (week: number): string => `contest:${week}`;

/** What a member gets for their alliance's place (1 is first), or null when it was not in the contest. */
export const contestPrize = (rank: number, points: number): Reward | null => (points < CONTEST_LEAST || rank < 1 ? null : CONTEST_PRIZES[Math.min(rank, CONTEST_PRIZES.length) - 1]!);

export const CONTEST_BLOCK_REASONS = ["not_member", "no_part_in_it", "no_prize", "already_claimed"] as const;
export type ContestBlockReason = (typeof CONTEST_BLOCK_REASONS)[number];
