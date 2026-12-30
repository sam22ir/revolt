import type { Reward } from "../reward.ts";
import { DAY_MS } from "./events.ts";

/**
 * A season (GDD §2.5): seven weeks that end the war once. The regions are freed first; then every alliance of the world attacks the capital
 * together; then come the days of freedom, the names are kept for good, and the next season begins. Every number is a placeholder.
 */
/** The first season starts on this Monday, 00:00 UTC. The seasons follow one another without a gap. */
export const SEASON_ANCHOR = Date.UTC(2027, 0, 4);
export const SEASON_MS = 49 * DAY_MS;
/** The capital can be attacked from here. */
export const CAPITAL_AFTER_MS = 35 * DAY_MS;
/** The attack ends here, fallen or not; the rest of the season is for its names and its rewards. */
export const CAPITAL_UNTIL_MS = 47 * DAY_MS;

/** The walls: so much for each player who fought in the first weeks, and never less than CAPITAL_LEAST. */
export const CAPITAL_PER_PLAYER = 900;
export const CAPITAL_LEAST = 4000;
/** Each region held takes this share off the walls, up to the cap: cut off from the country, the capital is weaker. */
export const CAPITAL_REGION_SHARE = 0.01;
export const CAPITAL_REGION_CAP = 0.3;
/** What a victory anywhere in the country does to the capital while it is attacked, for each point the target is worth. */
export const CAPITAL_FIELD_DAMAGE = 5;

/** An attack on the capital: the way there and back, the rest after it, what it costs in fighters, and its damage (this times the square root of its strength, so many hands count for more than one large army). */
export const ASSAULT_TRIP_MS = 20 * 60_000;
export const ASSAULT_REST_MS = 4 * 3_600_000;
export const ASSAULT_WOUNDED = 0.12;
export const ASSAULT_LOST = 0.03;
export const ASSAULT_DAMAGE = 10;
/** Points for the season that an attack earns, whatever its size. */
export const ASSAULT_POINTS = 12;

/** What a player's points in the season are worth when it ends: the highest step reached is paid. */
export const SEASON_STEPS: readonly { readonly points: number; readonly reward: Reward }[] = [
  { points: 50, reward: { resources: { food: 1500, materiel: 1500, funds: 1500 }, items: { any_15: 2 } } },
  { points: 300, reward: { resources: { food: 4000, materiel: 4000, funds: 4000 }, shards: 8, items: { any_60: 2, any_15: 2 } } },
  { points: 1000, reward: { resources: { food: 9000, materiel: 9000, funds: 9000, support: 200 }, shards: 20, items: { any_60: 5, any_15: 4 } } },
  { points: 2500, reward: { resources: { food: 15000, materiel: 15000, funds: 15000, support: 500 }, shards: 40, items: { any_60: 10, any_15: 6 } } },
];
/** Paid on top to everyone who attacked the capital, when it fell. */
export const SEASON_FALL_REWARD: Reward = { resources: { food: 3000, materiel: 3000, funds: 3000, support: 300 }, shards: 12, items: { any_60: 3 } };

/** Names kept of each season's best fighters and alliances. */
export const SEASON_NAMES = 10;
