import { advance } from "./advance.ts";
import type { BackgroundId } from "./background.ts";
import type { BaseState } from "./base-state.ts";
import { CRATE_EVERY_MS, CRATES, DAILY_GIFTS, MAX_PARCELS, WELCOME_PARCEL, type ParcelFrom } from "./data/gifts.ts";
import type { World } from "./liberation.ts";
import { grantReward, type Reward } from "./reward.ts";

/** A gift someone sent, waiting to be opened. */
export interface Parcel {
  readonly id: string;
  readonly from: ParcelFrom;
  /** Who sent it, for a neighbour's: the number of the camp's name, and its alliance. */
  readonly camp?: number;
  readonly ally?: number;
  /** The member's name, for one from the alliance. */
  readonly who?: string;
  /** Epoch ms. */
  readonly at: number;
  readonly reward: Reward;
}

/** What a base remembers of its gifts. */
export interface GiftLedger {
  /** The last day (missionDay) whose gift was taken, and how many were ever taken. */
  readonly day: number;
  readonly days: number;
  /** When the last crate was opened (epoch ms), and how many ever were. */
  readonly crateAt: number;
  readonly crates: number;
  readonly parcels: readonly Parcel[];
}

const WELCOME: Parcel = { id: "welcome", from: "welcome", at: 0, reward: WELCOME_PARCEL };

/** The ledger, or a new one with the welcome parcel in it for a base that never had any gift. */
export const giftsOf = (s: Pick<BaseState, "gifts">): GiftLedger => s.gifts ?? { day: -1, days: 0, crateAt: 0, crates: 0, parcels: [WELCOME] };

const at = <T>(list: readonly T[], i: number): T => list[((i % list.length) + list.length) % list.length]!;

export interface GiftsView {
  /** Today's gift: its place in the week (0 to 6) and whether it can still be taken. */
  readonly daily: { readonly index: number; readonly ready: boolean; readonly reward: Reward };
  readonly crate: { readonly readyAt: number; readonly reward: Reward };
  readonly parcels: readonly Parcel[];
}

/** The gifts as they stand on `day`. A day already taken, or one before it (the clock went back), is not ready. */
export const giftsView = (s: Pick<BaseState, "gifts">, day: number): GiftsView => {
  const g = giftsOf(s);
  const ready = day > g.day;
  return {
    daily: { index: (ready ? g.days : Math.max(0, g.days - 1)) % DAILY_GIFTS.length, ready, reward: at(DAILY_GIFTS, ready ? g.days : g.days - 1) },
    crate: { readyAt: g.crateAt === 0 ? 0 : g.crateAt + CRATE_EVERY_MS, reward: at(CRATES, g.crates) },
    parcels: g.parcels,
  };
};

/** How many gifts wait to be opened at `now`. */
export const giftsWaiting = (s: Pick<BaseState, "gifts">, day: number, now: number): number => {
  const v = giftsView(s, day);
  return (v.daily.ready ? 1 : 0) + (now >= v.crate.readyAt ? 1 : 0) + v.parcels.length;
};

/** Puts a parcel with the player's gifts. One already there (by id) changes nothing, so a retry sends it once. */
export const addParcel = (s: BaseState, parcel: Parcel): BaseState => {
  const g = giftsOf(s);
  if (g.parcels.some((p) => p.id === parcel.id)) return s;
  return { ...s, gifts: { ...g, parcels: [...g.parcels, parcel].slice(-MAX_PARCELS) } };
};

export const GIFT_BLOCK_REASONS = ["gift_taken", "crate_not_ready", "no_parcel"] as const;
export type GiftBlockReason = (typeof GIFT_BLOCK_REASONS)[number];

/** Which gift: today's, the crate, or a parcel by its id. */
export type GiftPick = { readonly gift: "daily" } | { readonly gift: "crate" } | { readonly gift: "parcel"; readonly id: string };

export type GiftResult =
  | { readonly ok: true; readonly state: BaseState; readonly reward: Reward }
  | { readonly ok: false; readonly reason: GiftBlockReason; readonly state: BaseState };

/** Opens a gift: what is in it goes to the stores and the bag. */
export const openGift = (state: BaseState, pick: GiftPick, input: { readonly day: number; readonly now: number; readonly world: World; readonly background: BackgroundId }): GiftResult => {
  const s = advance(state, input.now, input.world);
  const g = giftsOf(s);
  const v = giftsView(s, input.day);
  const give = (reward: Reward, gifts: GiftLedger): GiftResult => ({ ok: true, state: grantReward({ ...s, gifts }, reward, input.now, input.world, input.background), reward });
  if (pick.gift === "daily") {
    return v.daily.ready ? give(v.daily.reward, { ...g, day: input.day, days: g.days + 1 }) : { ok: false, reason: "gift_taken", state: s };
  }
  if (pick.gift === "crate") {
    // Counted from the latest time we trust, so a clock put back cannot fill a crate early.
    const now = Math.max(input.now, s.lastUpdated);
    return input.now >= v.crate.readyAt ? give(v.crate.reward, { ...g, crateAt: now, crates: g.crates + 1 }) : { ok: false, reason: "crate_not_ready", state: s };
  }
  const parcel = g.parcels.find((p) => p.id === pick.id);
  if (parcel === undefined) return { ok: false, reason: "no_parcel", state: s };
  return give(parcel.reward, { ...g, parcels: g.parcels.filter((p) => p.id !== parcel.id) });
};
