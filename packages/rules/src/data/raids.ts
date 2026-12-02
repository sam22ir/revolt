/**
 * Ash Legion raids (modern era only). Raids are a pure function of the account, the clock and the base, so the server settles them
 * lazily when a base is read and everyone sees the same result. The numbers are tuned in test/raid.test.ts.
 */

/** One raid chance per window. Windows are aligned to the epoch, so they do not depend on the player. */
export const RAID_WINDOW_MS = 8 * 3_600_000;
/** Share of windows that bring a raid, in percent. */
export const RAID_CHANCE_PERCENT = 70;
/** A raid arrives somewhere in the window, but never in its first hour. */
export const RAID_EARLIEST_MS = 3_600_000;
/** How long before the arrival the player is warned (the countdown on the base). */
export const RAID_WARNING_MS = 30 * 60_000;
/** Only this many of the most recent windows are fought when a base was away for long; older raids are skipped, not replayed. */
export const RAID_CATCHUP_MAX = 2;
/** The newbie shield: no raids for this long after the modern era starts for the account (era start or account creation, whichever is later). */
export const RAID_NEWBIE_SHIELD_MS = 24 * 3_600_000;
/** After the Legion wins a raid, the base is left alone for this long. */
export const RAID_LOSS_SHIELD_MS = 3 * 3_600_000;
/** Bases below this HQ level are not raided. */
export const RAID_MIN_HQ = 2;

/** Resource worth of the Legion force, by HQ level: grows with the base. A defender who keeps an equal army at home fights an even battle. */
export const raidBudget = (hqLevel: number): number => (hqLevel < 1 ? 0 : 300 + 350 * (hqLevel - 1));

/** Shares of the budget spent on [infantry, sniper, tank], one mix per raid. */
export const RAID_MIXES: readonly (readonly [number, number, number])[] = [
  [0.7, 0.2, 0.1],
  [0.2, 0.6, 0.2],
  [0.2, 0.2, 0.6],
  [0.4, 0.3, 0.3],
];

/** Each watchtower level above 1 makes the Legion take this much more damage. */
export const WATCHTOWER_DEFENSE_PER_LEVEL = 0.04;

/** Share of the stores that is safe from a raid: a base share, plus the treasury's. */
export const RAID_SAFE_BASE = 0.3;
export const RAID_SAFE_PER_TREASURY_LEVEL = 0.05;
export const RAID_SAFE_MAX = 0.7;
/** The most of the unsafe stores one raid can carry off (further limited by what the surviving Legion can carry). */
export const RAID_LOOT_SHARE = 0.2;
/** Supplies taken from a defeated raid, as a share of the Legion's budget, per resource (food, materiel and funds). */
export const RAID_REWARD_SHARE = 0.25;
