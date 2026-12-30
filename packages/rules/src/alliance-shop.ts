import type { BaseState } from "./base-state.ts";
import type { BackgroundId } from "./background.ts";
import { DONATED_PER_SPARK, DONATION_SPARKS_PER_DAY, MAX_SPARKS, SHOP, type ShopOfferId } from "./data/alliance-shop.ts";
import type { World } from "./liberation.ts";
import { grantReward } from "./reward.ts";

/** A player's sparks, and what they earned by donating and bought on the day they last did. */
export interface SparkLedger {
  readonly have: number;
  readonly day: number;
  readonly donated: number;
  readonly bought: Readonly<Partial<Record<ShopOfferId, number>>>;
}

const EMPTY: SparkLedger = { have: 0, day: 0, donated: 0, bought: {} };

/** The ledger as it is on `day`: the counts start again with a new one. A day that seems to go back keeps the counts it had. */
export const sparksOn = (state: Pick<BaseState, "sparks">, day: number): SparkLedger => {
  const s = state.sparks ?? EMPTY;
  return day > s.day ? { ...s, day, donated: 0, bought: {} } : s;
};

export const addSparks = (state: BaseState, n: number, day: number): BaseState => {
  const s = sparksOn(state, day);
  return n <= 0 ? state : { ...state, sparks: { ...s, have: Math.min(MAX_SPARKS, s.have + Math.floor(n)) } };
};

/** The sparks for `total` resources donated to a building, up to the day's limit. */
export const donationSparks = (state: Pick<BaseState, "sparks">, total: number, day: number): number =>
  Math.min(Math.max(0, DONATION_SPARKS_PER_DAY - sparksOn(state, day).donated), Math.floor(Math.max(0, total) / DONATED_PER_SPARK));

export const sparksForDonation = (state: BaseState, total: number, day: number): BaseState => {
  const n = donationSparks(state, total, day);
  if (n === 0) return state;
  const s = addSparks(state, n, day);
  return { ...s, sparks: { ...sparksOn(s, day), donated: sparksOn(state, day).donated + n } };
};

export const SHOP_BLOCK_REASONS = ["shop_level", "sold_out", "too_few_sparks"] as const;
export type ShopBlockReason = (typeof SHOP_BLOCK_REASONS)[number];

export const checkShop = (state: Pick<BaseState, "sparks">, id: ShopOfferId, allianceLevel: number, day: number): ShopBlockReason | null => {
  const s = sparksOn(state, day);
  if (allianceLevel < SHOP[id].level) return "shop_level";
  if ((s.bought[id] ?? 0) >= SHOP[id].perDay) return "sold_out";
  return s.have < SHOP[id].price ? "too_few_sparks" : null;
};

/** Buys one of an offer from an already advanced base. */
export const buyFromShop = (
  state: BaseState,
  id: ShopOfferId,
  p: { readonly allianceLevel: number; readonly day: number; readonly now: number; readonly world: World; readonly background: BackgroundId },
): { readonly ok: true; readonly state: BaseState } | { readonly ok: false; readonly reason: ShopBlockReason } => {
  const reason = checkShop(state, id, p.allianceLevel, p.day);
  if (reason !== null) return { ok: false, reason };
  const s = sparksOn(state, p.day);
  const sparks: SparkLedger = { ...s, have: s.have - SHOP[id].price, bought: { ...s.bought, [id]: (s.bought[id] ?? 0) + 1 } };
  return { ok: true, state: { ...grantReward(state, SHOP[id].reward, p.now, p.world, p.background), sparks } };
};
