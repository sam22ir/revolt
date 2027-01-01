import type { Reward } from "../reward.ts";

/**
 * Sparks and what they buy (GDD §4.7). A member earns sparks by giving to the alliance: nothing else gives them and money never does.
 * They stay with the player who changes alliance. Every number is a placeholder.
 */
export const SPARKS_PER_GIVE = 10;
/** One spark for this many resources donated to a building. */
export const DONATED_PER_SPARK = 40;
/** The most sparks donations give in a day; what is given to lessons comes on top. */
export const DONATION_SPARKS_PER_DAY = 60;
/** The most a player holds. */
export const MAX_SPARKS = 9999;

export interface ShopOffer {
  readonly price: number;
  /** How often one player buys it in a day. */
  readonly perDay: number;
  /** The alliance level that puts it on the shelf. */
  readonly level: number;
  readonly reward: Reward;
}

export const SHOP_OFFER_IDS = ["supplies", "quick_quarter", "quick_builders", "hero_letters", "quick_hour", "quick_march", "big_supplies", "long_night"] as const;
export type ShopOfferId = (typeof SHOP_OFFER_IDS)[number];
export const isShopOfferId = (v: unknown): v is ShopOfferId => SHOP_OFFER_IDS.some((id) => id === v);

export const SHOP: Readonly<Record<ShopOfferId, ShopOffer>> = {
  supplies: { price: 25, perDay: 3, level: 1, reward: { resources: { food: 500, materiel: 500, funds: 300 } } },
  quick_quarter: { price: 20, perDay: 3, level: 1, reward: { items: { any_15: 1 } } },
  quick_builders: { price: 60, perDay: 2, level: 2, reward: { items: { build_60: 1 } } },
  hero_letters: { price: 90, perDay: 1, level: 2, reward: { shards: 3 } },
  quick_hour: { price: 80, perDay: 2, level: 4, reward: { items: { any_60: 1 } } },
  quick_march: { price: 400, perDay: 1, level: 4, reward: { items: { march_half: 1 } } },
  big_supplies: { price: 100, perDay: 1, level: 6, reward: { resources: { food: 2500, materiel: 2500, funds: 1800 } } },
  long_night: { price: 400, perDay: 1, level: 8, reward: { items: { any_480: 1 } } },
};
