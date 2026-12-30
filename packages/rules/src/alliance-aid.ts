import type { BackgroundId } from "./background.ts";
import { SAIL_MS } from "./data/lands.ts";
import { checkMarch, planMarch } from "./march.ts";
import type { BaseState, MapPoint, MarchState } from "./base-state.ts";
import { COMPANIONS_MAX, COMPANIONS_UP_TO, GUARD_STAY_MS, GUARDS_PER_CAMP, SEND_PER_LEVEL, TAKE_PER_LEVEL } from "./data/alliance-aid.ts";
import { MAX_PARCELS } from "./data/gifts.ts";
import { targetGone } from "./npc-battle.ts";
import { lessonBonus } from "./effects.ts";
import { addParcel, giftsOf } from "./gifts.ts";
import { RESOURCE_IDS } from "./resource-id.ts";
import { subtractResources, ZERO_RESOURCES, type Resources } from "./resources.ts";
import { addTroops, subtractTroops, ZERO_TROOPS, type Troops } from "./troops.ts";

/** Fighters a friend lent, standing guard in this camp from `from` to `until` (epoch ms). */
export interface Guard {
  readonly id: string;
  /** Who sent them. */
  readonly handle: string;
  readonly troops: Troops;
  readonly from: number;
  readonly until: number;
}

/** The resources a member can put in a parcel. Support is the people's own, water and fuel stay where they are. */
export const SENDABLE = ["food", "materiel", "funds"] as const;

export const FRIEND_BLOCK_REASONS = ["alliance_academy", "nothing_offered", "insufficient", "send_limit", "take_limit", "gifts_full", "guards_full", "no_camp", "own_camp"] as const;
export type FriendBlockReason = (typeof FRIEND_BLOCK_REASONS)[number];

export const sendLimit = (hqLevel: number): number => SEND_PER_LEVEL * Math.max(1, Math.floor(hqLevel));
export const takeLimit = (hqLevel: number): number => TAKE_PER_LEVEL * Math.max(1, Math.floor(hqLevel));

/** How many computer-run camps keep an alliance of `members` players company. */
export const companionCount = (members: number): number => (members <= 0 ? 0 : Math.min(COMPANIONS_MAX, Math.max(0, COMPANIONS_UP_TO - Math.floor(members))));

export type SendResult =
  | { readonly ok: true; readonly sender: BaseState; readonly receiver: BaseState; readonly total: number }
  | { readonly ok: false; readonly reason: FriendBlockReason };

/**
 * A parcel of resources from one member to another; both bases already advanced. `sentToday` and `takenToday` are what each has moved
 * since the day began. The parcel waits with the receiver's gifts, so nothing is lost to a full store.
 */
export const sendResources = (
  sender: BaseState,
  receiver: BaseState,
  offer: Partial<Resources>,
  p: { readonly id: string; readonly handle: string; readonly now: number; readonly sentToday: number; readonly takenToday: number },
): SendResult => {
  const give: Resources = { ...ZERO_RESOURCES, ...Object.fromEntries(SENDABLE.map((id) => [id, whole(offer[id])])) };
  const total = SENDABLE.reduce((n, id) => n + give[id], 0);
  if (total === 0) return { ok: false, reason: "nothing_offered" };
  if (!RESOURCE_IDS.every((id) => sender.resources[id] >= give[id])) return { ok: false, reason: "insufficient" };
  if (p.sentToday + total > sendLimit(sender.levels.hq)) return { ok: false, reason: "send_limit" };
  if (p.takenToday + total > takeLimit(receiver.levels.hq)) return { ok: false, reason: "take_limit" };
  if (giftsOf(receiver).parcels.length >= MAX_PARCELS) return { ok: false, reason: "gifts_full" };
  return {
    ok: true,
    total,
    sender: { ...sender, resources: subtractResources(sender.resources, give) },
    receiver: addParcel(receiver, { id: p.id, from: "member", who: p.handle, at: p.now, reward: { resources: Object.fromEntries(SENDABLE.filter((id) => give[id] > 0).map((id) => [id, give[id]])) } }),
  };
};

const whole = (v: number | undefined): number => (v !== undefined && Number.isFinite(v) && v > 0 ? Math.floor(v) : 0);

export const guardsAt = (s: Pick<BaseState, "guards">, at: number): Guard[] => (s.guards ?? []).filter((g) => g.from <= at && at < g.until);

/** The strength of the friends standing guard at `at`. */
export const guardTroops = (s: Pick<BaseState, "guards">, at: number): Troops => guardsAt(s, at).reduce((t, g) => addTroops(t, g.troops), ZERO_TROOPS);

export type GuardResult<R> = { readonly ok: true; readonly sender: BaseState; readonly receiver: BaseState; readonly march: MarchState } | { readonly ok: false; readonly reason: FriendBlockReason | R };

/**
 * Lends `troops` to a friend's camp: they walk there, stand guard for GUARD_STAY_MS, and walk home. They always come home whole: if the
 * army comes while they are there they fight beside the camp's own, and their hurt are cared for by the friend. `overseas` is the friend's
 * land when it is not the sender's: they sail first, and `from` is where they land.
 */
export const sendGuard = (
  sender: BaseState,
  receiver: BaseState,
  troops: Troops,
  p: { readonly id: string; readonly from: MapPoint; readonly to: MapPoint; readonly fromHandle: string; readonly toHandle: string; readonly now: number; readonly overseas?: BackgroundId },
): GuardResult<NonNullable<ReturnType<typeof checkMarch>>> => {
  const reason = checkMarch(sender, troops);
  if (reason !== null) return { ok: false, reason };
  const standing = (receiver.guards ?? []).filter((g) => g.until > p.now);
  if (standing.length >= GUARDS_PER_CAMP) return { ok: false, reason: "guards_full" };
  const arriveAt = planMarch(p.from, p.to, troops, p.now, lessonBonus(sender, "march_speed")).arriveAt + (p.overseas === undefined ? 0 : SAIL_MS);
  const until = arriveAt + GUARD_STAY_MS;
  const march: MarchState = {
    id: p.id,
    target: { npcId: `camp:${p.toHandle}`, level: 0, x: p.to.x, y: p.to.y },
    from: { x: p.from.x, y: p.from.y },
    troops,
    departAt: p.now,
    arriveAt,
    returnAt: until + (arriveAt - p.now),
    guard: { handle: p.toHandle, until },
    ...(p.overseas === undefined ? {} : { land: p.overseas }),
    // Decided when they leave: whole and home at `returnAt`.
    outcome: targetGone(troops),
  };
  return {
    ok: true,
    march,
    sender: { ...sender, troops: subtractTroops(sender.troops, troops), marches: [...sender.marches, march] },
    receiver: { ...receiver, guards: [...standing, { id: p.id, handle: p.fromHandle, troops, from: arriveAt, until }] },
  };
};

/**
 * A member's workers set out for home at `finishedAt`, when the building is done: the way they came, as long as it took. `base` is
 * already advanced to `now`; whoever is home by then is simply home.
 */
export const walkHome = (
  base: BaseState,
  p: { readonly id: string; readonly building: string; readonly site: MapPoint; readonly from: MapPoint; readonly troops: Troops; readonly departAt: number; readonly arriveAt: number; readonly finishedAt: number; readonly now: number; readonly overseas?: BackgroundId },
): BaseState => {
  const returnAt = p.finishedAt + (p.arriveAt - p.departAt) + (p.overseas === undefined ? 0 : SAIL_MS);
  if (returnAt <= p.now) return { ...base, troops: addTroops(base.troops, p.troops) };
  const march: MarchState = {
    id: p.id,
    target: { npcId: `site:${p.building}`, level: 0, x: p.site.x, y: p.site.y },
    from: { x: p.from.x, y: p.from.y },
    troops: p.troops,
    departAt: p.departAt,
    arriveAt: p.arriveAt,
    returnAt,
    work: { building: p.building },
    ...(p.overseas === undefined ? {} : { land: p.overseas }),
    outcome: targetGone(p.troops),
  };
  return { ...base, marches: [...base.marches, march] };
};
