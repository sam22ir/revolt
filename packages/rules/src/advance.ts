import type { BaseState, MarchOutcome, MarchState } from "./base-state.ts";
import { MARCH_RESCUE_GRACE_MS } from "./data/map.ts";
import type { World } from "./liberation.ts";
import { accrue, storageCapFor } from "./production.ts";
import { mapResources } from "./resources.ts";
import { addTroops } from "./troops.ts";
import { bringGear } from "./gear.ts";
import { climb } from "./ladder.ts";
import { targetGone } from "./npc-battle.ts";

type Event =
  | { readonly at: number; readonly kind: "upgrade" }
  | { readonly at: number; readonly kind: "upgrade2" }
  | { readonly at: number; readonly kind: "training" }
  | { readonly at: number; readonly kind: "healing" }
  | { readonly at: number; readonly kind: "study" }
  | { readonly at: number; readonly kind: "landed" }
  | { readonly at: number; readonly kind: "return"; readonly id: string; readonly outcome: MarchOutcome };

/** The earliest event due by `now`. Ties go upgrade (first team, then second), training, healing, study, then marches in order. */
const nextEvent = (s: BaseState, now: number): Event | null => {
  const events: Event[] = [];
  if (s.queue !== null) events.push({ at: s.queue.endsAt, kind: "upgrade" });
  if (s.queue2) events.push({ at: s.queue2.endsAt, kind: "upgrade2" });
  if (s.training !== null) events.push({ at: s.training.endsAt, kind: "training" });
  if (s.healing !== null) events.push({ at: s.healing.endsAt, kind: "healing" });
  if (s.study !== null) events.push({ at: s.study.endsAt, kind: "study" });
  if (s.expedition?.homeAt !== undefined) events.push({ at: s.expedition.homeAt, kind: "landed" });
  for (const m of s.marches) {
    if (m.outcome !== null) events.push({ at: m.returnAt, kind: "return", id: m.id, outcome: m.outcome });
    // Safety net: a march the map server never resolved comes home unharmed, without loot.
    else events.push({ at: m.returnAt + MARCH_RESCUE_GRACE_MS, kind: "return", id: m.id, outcome: targetGone(m.troops) });
  }
  let best: Event | null = null;
  for (const e of events) if (e.at <= now && (best === null || e.at < best.at)) best = e;
  return best;
};

/** A victory with a hero leading counts for the story. Runs once per march, because the march is removed as it returns. */
const rewardHeroes = (s: BaseState, march: MarchState | undefined, outcome: MarchOutcome): BaseState => {
  if (march?.heroes === undefined || outcome.result !== "victory") return s;
  return { ...s, story: { ...s.story, victories: s.story.victories + 1 } };
};

const apply = (s: BaseState, e: Event): BaseState => {
  if (e.kind === "upgrade" && s.queue !== null) {
    return { ...s, levels: { ...s.levels, [s.queue.building]: s.queue.toLevel }, queue: null };
  }
  if (e.kind === "upgrade2" && s.queue2) {
    return { ...s, levels: { ...s.levels, [s.queue2.building]: s.queue2.toLevel }, queue2: null };
  }
  if (e.kind === "training" && s.training !== null) {
    const { troop, count } = s.training;
    return { ...s, troops: { ...s.troops, [troop]: s.troops[troop] + count }, training: null };
  }
  if (e.kind === "healing" && s.healing !== null) {
    return { ...s, troops: addTroops(s.troops, s.healing.troops), healing: null };
  }
  if (e.kind === "study" && s.study !== null) {
    const lesson = s.study.lesson;
    return { ...s, lessons: s.lessons.includes(lesson) ? s.lessons : [...s.lessons, lesson], study: null };
  }
  if (e.kind === "landed" && s.expedition !== undefined) {
    const { expedition, ...rest } = s;
    return { ...rest, troops: addTroops(s.troops, expedition.troops) };
  }
  if (e.kind === "return") {
    const march = s.marches.find((m) => m.id === e.id);
    // Those who left from the expedition camp come back to its tents; the wounded and the spoils go on to the camp at home.
    const tents = march?.expedition === true ? s.expedition : undefined;
    const cap = storageCapFor(s);
    // Loot fills storage up to the cap, and never lowers an amount already above it.
    const resources = mapResources((id) => Math.max(s.resources[id], Math.min(cap[id], s.resources[id] + e.outcome.loot[id])));
    const home: BaseState = {
      ...s,
      resources,
      ...(tents === undefined ? { troops: addTroops(s.troops, e.outcome.survivors) } : { expedition: { ...tents, troops: addTroops(tents.troops, e.outcome.survivors) } }),
      wounded: addTroops(s.wounded, e.outcome.wounded),
      marches: s.marches.filter((m) => m.id !== e.id),
    };
    return bringGear(climb(rewardHeroes(home, march, e.outcome), march, e.outcome), march, e.outcome);
  }
  return s;
};

/**
 * Brings the state up to `now`: settles production and resolves finished upgrades,
 * training and returning marches lazily, in time order. Production before an
 * upgrade's end uses the old level, after it the new one.
 */
export const advance = (state: BaseState, now: number, world: World): BaseState => {
  let s = state;
  for (let e = nextEvent(s, now); e !== null; e = nextEvent(s, now)) s = apply(accrue(s, e.at, world), e);
  return accrue(s, now, world);
};
