import {
  advance,
  companionCount,
  samePerks,
  BUILDING_IDS,
  canPerform,
  claimChapter,
  ERA_BUILDINGS,
  eraTrainsTroop,
  HERO_IDS,
  isHelpKind,
  upgradeJobs,
  type HelpKind,
  levelUpHero,
  GUIDE_NEXT_STEPS,
  isGuideLootId,
  missionTick,
  type GuideIntent,
  type MissionTick,
  parseHeroLoadout,
  parseTroops,
  recruitHero,
  seededRng,
  startHealing,
  startStudy,
  startTraining,
  startUpgrade,
  TROOP_IDS,
  type BaseState,
  type BuildingId,
  type HeroId,
  type HeroLoadout,
  type TroopId,
  type Troops,
  type World,
  answerTale,
  isSweepChoice,
  isTactic,
  isBackgroundId,
  type BackgroundId,
  missionDay,
  orderSweep,
  type SweepChoice,
  type Tactic,
  isJobKind,
  openGift,
  parseItemCounts,
  useItems,
  type GiftPick,
  type ItemCounts,
  type JobKind,
  isGearSlot,
  mergeGear,
  parseGearId,
  takeOffGear,
  wearGear,
  type GearId,
  type GearSlot,
} from "@revolt/rules";
import type { Account } from "../db/accounts.ts";
import { loadPerks } from "../db/alliance-together.ts";
import { memberCount } from "../db/alliances.ts";
import { loadBase, saveBase } from "../db/bases.ts";
import { loadWorld } from "../db/liberations.ts";
import { serverTimeline } from "../era.ts";
import { writeTicks } from "../db/missions.ts";
import { speedUpIntent } from "./speedup.ts";
import { guideIntent } from "./guide.ts";
import { syncSnapshot } from "./live-support.ts";
import { HttpError, json, readJson } from "../http.ts";
import { authenticateMember, type Ctx } from "./context.ts";
import { noteLand } from "./lands.ts";
import { viewerOf } from "./viewer.ts";
import { marchOrder } from "./march-orders.ts";
import { zoneAttackRefusal } from "./alliance-zones.ts";

export type Intent =
  | { readonly type: "upgrade"; readonly building: BuildingId }
  | { readonly type: "train"; readonly troop: TroopId; readonly count: number }
  | { readonly type: "march"; readonly target: string; readonly troops: Troops; readonly heroes: HeroLoadout | null; readonly tactic: Tactic | null; readonly tents: boolean }
  | { readonly type: "sweep_order"; readonly choice: SweepChoice }
  | { readonly type: "tale_answer"; readonly option: string }
  | { readonly type: "rally_start"; readonly target: string; readonly troops: Troops; readonly gather: number }
  | { readonly type: "rally_join"; readonly rally: string; readonly troops: Troops }
  | { readonly type: "harvest_start"; readonly site: string; readonly troops: Troops }
  | { readonly type: "march_recall" | "march_hasten"; readonly march: string }
  | { readonly type: "open_gifts"; readonly picks: readonly GiftPick[] }
  | { readonly type: "aid"; readonly village: string; readonly troops: Troops }
  | { readonly type: "heal" }
  | { readonly type: "study"; readonly lesson: string }
  | { readonly type: "recruit" }
  | { readonly type: "hero_level"; readonly hero: HeroId }
  | { readonly type: "gear_wear"; readonly hero: HeroId; readonly piece: GearId }
  | { readonly type: "gear_off"; readonly hero: HeroId; readonly slot: GearSlot }
  | { readonly type: "gear_merge"; readonly piece: GearId }
  | { readonly type: "story_claim" }
  | { readonly type: "speedup"; readonly job: HelpKind; readonly tokens: number }
  | { readonly type: "use_items"; readonly job: JobKind; readonly items: ItemCounts }
  | { readonly type: "open_gift"; readonly pick: GiftPick }
  | GuideIntent;

const MAX_TARGET_ID = 64;

/** More than can ever wait at once: the day's, the crates, and a full list of parcels. */
const MAX_GIFTS_AT_ONCE = 40;

const giftPick = (v: unknown): GiftPick | null => {
  if (typeof v !== "object" || v === null) return null;
  const { gift, id } = v as { gift?: unknown; id?: unknown };
  if (gift === "daily" || gift === "crate") return { gift };
  return gift === "parcel" && typeof id === "string" && id.length > 0 && id.length <= MAX_TARGET_ID ? { gift, id } : null;
};

/** Only the intent's name, target and counts are read; any other numbers a client sends are ignored. */
export const parseIntent = (body: Record<string, unknown>): Intent => {
  const { type } = body;
  if (type === "upgrade" && BUILDING_IDS.some((id) => id === body.building)) return { type, building: body.building as BuildingId };
  if (type === "recruit" || type === "heal") return { type };
  if (type === "study" && typeof body.lesson === "string" && body.lesson.length > 0 && body.lesson.length <= MAX_TARGET_ID) return { type, lesson: body.lesson };
  if (type === "hero_level" && HERO_IDS.some((id) => id === body.hero)) return { type, hero: body.hero as HeroId };
  if (type === "gear_wear" && HERO_IDS.some((id) => id === body.hero) && parseGearId(body.piece) !== null) return { type, hero: body.hero as HeroId, piece: body.piece as GearId };
  if (type === "gear_off" && HERO_IDS.some((id) => id === body.hero) && isGearSlot(body.slot)) return { type, hero: body.hero as HeroId, slot: body.slot };
  if (type === "gear_merge" && parseGearId(body.piece) !== null) return { type, piece: body.piece as GearId };
  if (type === "train" && TROOP_IDS.some((id) => id === body.troop) && typeof body.count === "number") {
    return { type, troop: body.troop as TroopId, count: body.count };
  }
  if (type === "story_claim") return { type };
  if (type === "sweep_order" && isSweepChoice(body.choice)) return { type, choice: body.choice };
  if (type === "tale_answer" && typeof body.option === "string" && body.option.length > 0 && body.option.length <= MAX_TARGET_ID) return { type, option: body.option };
  if (type === "guide_loot" && isGuideLootId(body.item)) return { type, item: body.item };
  if (type === "guide_next" && (GUIDE_NEXT_STEPS as readonly unknown[]).includes(body.step)) return { type, step: body.step as (typeof GUIDE_NEXT_STEPS)[number] };
  if (type === "guide_skip") return { type };
  if (type === "speedup" && isHelpKind(body.job) && typeof body.tokens === "number") return { type, job: body.job, tokens: body.tokens };
  if (type === "use_items" && isJobKind(body.job)) {
    const items = parseItemCounts(body.items);
    if (items !== null) return { type, job: body.job, items };
  }
  if (type === "open_gift") {
    const pick = giftPick(body);
    if (pick !== null) return { type, pick };
  }
  if (type === "open_gifts" && Array.isArray(body.picks) && body.picks.length > 0 && body.picks.length <= MAX_GIFTS_AT_ONCE) {
    const picks = body.picks.map(giftPick);
    if (picks.every((p) => p !== null)) return { type, picks };
  }
  if (type === "march" && typeof body.target === "string" && body.target.length > 0 && body.target.length <= MAX_TARGET_ID) {
    const troops = parseTroops(body.troops);
    // Heroes are optional: absent or null means the march takes none; anything else must parse.
    const rawHeroes = body.heroes ?? null;
    const heroes = rawHeroes === null ? null : parseHeroLoadout(rawHeroes);
    // So is the tactic: older clients send none and fight as they always did.
    const tactic = body.tactic ?? null;
    if (troops !== null && (rawHeroes === null || heroes !== null) && (tactic === null || isTactic(tactic))) return { type, target: body.target, troops, heroes, tactic, tents: body.tents === true };
  }
  if (type === "rally_start" && typeof body.target === "string" && body.target.length > 0 && body.target.length <= MAX_TARGET_ID && typeof body.gather === "number") {
    const troops = parseTroops(body.troops);
    if (troops !== null) return { type, target: body.target, troops, gather: body.gather };
  }
  if (type === "rally_join" && typeof body.rally === "string" && body.rally.length > 0 && body.rally.length <= MAX_TARGET_ID) {
    const troops = parseTroops(body.troops);
    if (troops !== null) return { type, rally: body.rally, troops };
  }
  if (type === "harvest_start" && typeof body.site === "string" && body.site.length > 0 && body.site.length <= MAX_TARGET_ID) {
    const troops = parseTroops(body.troops);
    if (troops !== null) return { type, site: body.site, troops };
  }
  if (type === "aid" && typeof body.village === "string" && body.village.length > 0 && body.village.length <= MAX_TARGET_ID) {
    const troops = parseTroops(body.troops);
    if (troops !== null) return { type, village: body.village, troops };
  }
  // "harvest_recall" is what apps from before every march could be called back send.
  if ((type === "march_recall" || type === "march_hasten" || type === "harvest_recall") && typeof body.march === "string" && body.march.length > 0 && body.march.length <= MAX_TARGET_ID) {
    return { type: type === "harvest_recall" ? "march_recall" : type, march: body.march };
  }
  throw new HttpError("bad_request");
};

/** A base change the rules accepted may add `extra` fields to the answer (a recruit's draw). */
type BaseChange =
  | { readonly ok: true; readonly state: BaseState; readonly extra?: Readonly<Record<string, unknown>> }
  | { readonly ok: false; readonly reason: string; readonly state: BaseState };

const ATTEMPTS = 2;

/** Applies a base-only intent with the shared rules at server time and saves it (compare-and-set). */
const changeBase = async (
  ctx: Ctx,
  account: Account,
  apply: (s: BaseState, world: World) => BaseChange,
  /** Daily-mission counts for an accepted change, written after it is saved. */
  ticks: (next: BaseState) => (MissionTick | null)[] = () => [],
): Promise<Response> => {
  const accountId = account.id;
  const [world, perks, first] = await Promise.all([loadWorld(ctx.env.DB, account.server), loadPerks(ctx.env.DB, account.id), loadBase(ctx.env.DB, account.id)]);
  for (let i = 0; i < ATTEMPTS; i++) {
    const stored = i === 0 ? first : await loadBase(ctx.env.DB, account.id);
    if (stored === null) throw new HttpError("not_found");
    // The alliance may have changed since the base was last read: what it gives now is what counts.
    const result = apply(samePerks(stored.state.perks, perks) ? stored.state : { ...stored.state, perks }, world);
    if (!result.ok) return json({ ok: false, reason: result.reason, state: result.state, liberations: world.liberations, now: ctx.now });
    if (await saveBase(ctx.env.DB, accountId, result.state, stored.version, ctx.now)) {
      const next = result.state;
      ctx.later("snapshot", () => syncSnapshot(ctx, account, advance(next, ctx.now, world)));
      ctx.later("mission ticks", () => countTicks(ctx, account, ticks(next)));
      return json({ ok: true, state: result.state, liberations: world.liberations, now: ctx.now, ...(result.ok ? result.extra : undefined) });
    }
  }
  throw new HttpError("conflict");
};

/** Mission progress is secondary: a failed write must not fail the player's own request. */
const countTicks = async (ctx: Ctx, account: Account, ticks: (MissionTick | null)[]): Promise<void> => {
  try {
    await writeTicks(ctx.env.DB, account.id, ticks, ctx.now);
  } catch (e) {
    ctx.deps.crash.capture(e, { where: "mission_ticks" });
  }
};

/** A refusal the Worker decides itself (before the map is asked), with the player's current base state. */
const refusedIntent = async (ctx: Ctx, account: Account, reason: string): Promise<Response> => {
  const stored = await loadBase(ctx.env.DB, account.id);
  if (stored === null) throw new HttpError("not_found");
  const world = await loadWorld(ctx.env.DB, account.server);
  return json({ ok: false, reason, state: advance(stored.state, ctx.now, world), liberations: world.liberations, now: ctx.now });
};

/**
 * POST /v1/intent — validates the intent with the shared rules at server time and saves it.
 * A rule rejection (e.g. not enough resources) is a normal answer: `ok: false` with a reason.
 * Marches go to the server's map, which owns targets and timing.
 */
export const postIntent = async (ctx: Ctx): Promise<Response> => {
  const body = await readJson(ctx.req);
  const { account, membership } = await authenticateMember(ctx);
  const intent = parseIntent(body);
  const viewer = viewerOf(account, membership);
  switch (intent.type) {
    case "upgrade": {
      // A building of the modern era (the well, the oil depot) is refused until the server has made the jump.
      const era = (await serverTimeline(ctx.env, account.server, ctx.now)).era;
      return changeBase(
        ctx,
        account,
        (s, w) => (ERA_BUILDINGS[era].includes(intent.building) ? startUpgrade(s, intent.building, ctx.now, w) : { ok: false, reason: "not_in_era", state: advance(s, ctx.now, w) }),
        (next) => {
          const job = upgradeJobs(next).find((j) => j.building === intent.building);
          return [job === undefined ? null : missionTick(account.home, ctx.now, "upgrades_started", `upgrade:${job.building}:${job.toLevel}:${job.startedAt}`, 1)];
        },
      );
    }
    case "train": {
      // The era is the server's, not the base's: a modern type is refused until the server has made the jump.
      const era = (await serverTimeline(ctx.env, account.server, ctx.now)).era;
      return changeBase(
        ctx,
        account,
        (s, w) => (eraTrainsTroop(era, intent.troop) ? startTraining(s, intent.troop, intent.count, ctx.now, w) : { ok: false, reason: "not_in_era", state: advance(s, ctx.now, w) }),
        (next) => {
          const job = next.training;
          return [job === null ? null : missionTick(account.home, ctx.now, "troops_trained", `train:${job.troop}:${job.startedAt}`, job.count)];
        },
      );
    }
    case "study":
      return changeBase(ctx, account, (s, w) => startStudy(s, intent.lesson, ctx.now, w));
    case "heal":
      return changeBase(ctx, account, (s, w) => startHealing(s, ctx.now, w));
    case "recruit":
      // The server picks the seed, so the client never chooses the draw.
      return changeBase(ctx, account, (s, w) => {
        const r = recruitHero(s, ctx.now, seededRng(crypto.getRandomValues(new Uint32Array(1))[0]!), w, account.home);
        if (!r.ok) return r;
        const { heroId, rarity, duplicate, forced } = r.draw;
        return { ok: true, state: r.state, extra: { draw: { heroId, rarity, duplicate, forced } } };
      });
    case "hero_level":
      return changeBase(ctx, account, (s) => levelUpHero(s, intent.hero), (next) => [missionTick(account.home, ctx.now, "hero_levels", `hero:${intent.hero}:${next.heroes.owned[intent.hero]?.level ?? 0}`, 1)]);
    case "gear_wear":
      return changeBase(ctx, account, (s, w) => wearGear(advance(s, ctx.now, w), intent.hero, intent.piece));
    case "gear_off":
      return changeBase(ctx, account, (s, w) => takeOffGear(advance(s, ctx.now, w), intent.hero, intent.slot));
    case "gear_merge":
      return changeBase(ctx, account, (s, w) => mergeGear(advance(s, ctx.now, w), intent.piece));
    case "story_claim": {
      // Modern chapters wait for the server's jump.
      const era = (await serverTimeline(ctx.env, account.server, ctx.now)).era;
      return changeBase(ctx, account, (s, w) => claimChapter(s, ctx.now, w, account.home, era));
    }
    case "speedup":
      return speedUpIntent(ctx, account, intent.job, intent.tokens);
    case "use_items":
      return changeBase(ctx, account, (s, w) => {
        const r = useItems(s, intent.job, intent.items, ctx.now, w);
        return r.ok ? { ok: true, state: r.state, extra: { appliedMs: r.appliedMs, used: r.used } } : r;
      });
    case "open_gift": {
      const background = account.home;
      return changeBase(ctx, account, (s, w) => {
        const r = openGift(s, intent.pick, { day: missionDay(ctx.now, background), now: ctx.now, world: w, background });
        return r.ok ? { ok: true, state: r.state, extra: { reward: r.reward } } : r;
      });
    }
    case "open_gifts": {
      // All that wait, in one go. One that was taken meanwhile on another phone does not spoil the rest.
      const background = account.home;
      return changeBase(ctx, account, (s, w) => {
        const rewards: unknown[] = [];
        let state = s;
        let refused: BaseChange | null = null;
        for (const pick of intent.picks) {
          const r = openGift(state, pick, { day: missionDay(ctx.now, background), now: ctx.now, world: w, background });
          if (r.ok) {
            state = r.state;
            rewards.push(r.reward);
          } else refused ??= r;
        }
        return rewards.length === 0 && refused !== null ? refused : { ok: true, state, extra: { rewards } };
      });
    }
    case "guide_loot":
    case "guide_next":
    case "guide_skip":
      return guideIntent(ctx, account, intent);
    case "sweep_order": {
      const res = await changeBase(ctx, account, (s, w) => orderSweep(s, intent.choice, { now: ctx.now, world: w, accountId: account.id }));
      // The camp is paid for and packed: now it goes. If the map cannot be reached the order still stands, and the camp stays put.
      if (intent.choice === "move" && ((await res.clone().json()) as { ok?: boolean }).ok === true) {
        const move = async (): Promise<void> => noteLand(ctx, account, (await ctx.deps.map(ctx.env, account.server).moveBase(viewer, ctx.now)).land);
        await move().catch((e: unknown) => ctx.deps.crash.capture(e, { where: "move_base" }));
      }
      return res;
    }
    case "tale_answer": {
      const background = account.home;
      return changeBase(ctx, account, (s, w) => answerTale(s, intent.option, { accountId: account.id, day: missionDay(ctx.now, background), now: ctx.now, world: w, background }));
    }
    case "march": {
      const from = intent.tents ? { ...viewer, tents: true as const } : viewer;
      const r = await ctx.deps.map(ctx.env, account.server).sendMarch(from, intent.target, intent.troops, intent.heroes, ctx.now, intent.tactic);
      if ("error" in r) throw new HttpError(r.error);
      return json({ ...r, now: ctx.now });
    }
    case "rally_start": {
      if (membership === null) return refusedIntent(ctx, account, "not_member");
      if (!canPerform(membership.rank, "start_rally")) return refusedIntent(ctx, account, "no_permission");
      const map = ctx.deps.map(ctx.env, account.server);
      const [zone, perks, members] = await Promise.all([
        map.view(viewer, ctx.now).then((snap) => zoneAttackRefusal(ctx, account, membership, snap, intent.target)),
        loadPerks(ctx.env.DB, account.id),
        memberCount(ctx.env.DB, membership.allianceId),
      ]);
      if (zone !== null) return refusedIntent(ctx, account, zone);
      const force = perks.rally_force ?? 0;
      const companions = companionCount(members);
      const r = await map.startRally({ ...viewer, force, companions }, intent.target, intent.troops, intent.gather, ctx.now);
      if ("error" in r) throw new HttpError(r.error);
      return json({ ...r, now: ctx.now });
    }
    case "rally_join": {
      if (membership === null) return refusedIntent(ctx, account, "not_member");
      const r = await ctx.deps.map(ctx.env, account.server).joinRally(viewer, intent.rally, intent.troops, ctx.now);
      if ("error" in r) throw new HttpError(r.error);
      return json({ ...r, now: ctx.now });
    }
    case "harvest_start": {
      const r = await ctx.deps.map(ctx.env, account.server).startHarvest(viewer, intent.site, intent.troops, ctx.now);
      if ("error" in r) throw new HttpError(r.error);
      const sent = r.ok ? r.state.marches.at(-1) : undefined;
      if (sent !== undefined) ctx.later("mission ticks", () => countTicks(ctx, account, [missionTick(account.home, ctx.now, "harvests_started", `harvest:${sent.id}`, 1)]));
      return json({ ...r, now: ctx.now });
    }
    case "aid": {
      const r = await ctx.deps.map(ctx.env, account.server).sendAid(viewer, intent.village, intent.troops, ctx.now);
      if ("error" in r) throw new HttpError(r.error);
      const sent = r.ok ? r.state.marches.at(-1) : undefined;
      if (sent !== undefined) ctx.later("mission ticks", () => countTicks(ctx, account, [missionTick(account.home, ctx.now, "village_visits", `aid:${sent.id}`, 1)]));
      return json({ ...r, now: ctx.now });
    }
    case "march_recall":
      return marchOrder(ctx, account, membership, "recall", intent.march);
    case "march_hasten":
      return marchOrder(ctx, account, membership, "hasten", intent.march);
  }
};
