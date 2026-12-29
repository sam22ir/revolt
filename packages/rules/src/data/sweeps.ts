import type { Resources } from "../resources.ts";

/**
 * Army sweeps of the colonial era: the army searches the mountains for the camp. Like the modern era's raids they are a pure
 * function of the account, the clock and the base, settled lazily when a base is read. Every number is tuned in test/sweep.test.ts.
 */
const HOUR_MS = 3_600_000;

/** One sweep chance per window. */
export const SWEEP_WINDOW_MS = 24 * HOUR_MS;
/** Share of windows that bring one, in percent. */
export const SWEEP_CHANCE_PERCENT = 60;
/** A sweep arrives somewhere in the window, but never in its first hours. */
export const SWEEP_EARLIEST_MS = 6 * HOUR_MS;
/** How long before it arrives the lookouts see it; every watchtower level above 1 sees further. */
export const SWEEP_WARNING_MS = 2 * HOUR_MS;
export const SWEEP_WARNING_PER_TOWER_MS = 20 * 60_000;
/** Camps below this command post level are too small to be looked for. */
export const SWEEP_MIN_HQ = 3;
/** The first sweep comes no sooner than this after the camp reaches that level. */
export const SWEEP_FIRST_CALM_MS = 12 * HOUR_MS;
/** Quiet after a sweep that found the camp and won. */
export const SWEEP_LOSS_CALM_MS = 24 * HOUR_MS;
/** Quiet after the camp has moved: they search the old place. */
export const SWEEP_MOVED_CALM_MS = 72 * HOUR_MS;

/** Soldiers in a sweep, by command post level. A camp that keeps a full barracks' worth of fighters home can beat them. */
export const sweepForce = (hqLevel: number): number => (hqLevel < SWEEP_MIN_HQ ? 0 : Math.round(20 * (hqLevel - 2) ** 1.25 + 10));

/** Fighting among their own rocks, the defenders take this share of the damage. */
export const SWEEP_COVER = 0.8;
/** Share of the unsafe stores a lost fight costs (see `raidableStores`), and the share left behind when hiding. */
export const SWEEP_LOSS_SHARE = 1;
export const SWEEP_HIDE_SHARE = 0.4;
/** Supplies and popular support taken from a beaten sweep, per command post level. */
export const SWEEP_WIN_SUPPLIES = 150;
export const SWEEP_WIN_SUPPORT = 15;

/** What carrying the whole camp to another place costs, per command post level. */
export const SWEEP_MOVE_COST: Resources = { food: 120, materiel: 0, funds: 120, support: 0, water: 0, fuel: 0 };
