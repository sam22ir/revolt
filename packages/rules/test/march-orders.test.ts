import { expect, test } from "vitest";
import { addItems, createBaseState, crewLeaves, advance, hastenMarch, itemCount, legOf, leavesAt, MARCH_PLACES_FROM_HQ, marchesOut, marchPlaces, NO_WORLD, recallExpedition, sendCrew, startExpedition, startMarch, TENTS, turnMarch, ZERO_TROOPS, type BaseState, type MarchState } from "../src/index.ts";

const T0 = Date.UTC(2026, 0, 1);
const MIN = 60_000;
const men = (infantry: number) => ({ ...ZERO_TROOPS, infantry });
const base = (hq = 8): BaseState => {
  const s = createBaseState(T0);
  return addItems({ ...s, levels: { ...s.levels, hq }, troops: men(500), resources: { ...s.resources, food: 9000, funds: 9000 } }, { march_half: 3 });
};
const out = (s: BaseState, over: Partial<Omit<MarchState, "outcome">> = {}): BaseState => {
  const r = startMarch(s, { id: "m", target: { npcId: "n", level: 1, x: 50, y: 10 }, from: { x: 10, y: 10 }, troops: men(100), departAt: T0, arriveAt: T0 + 10 * MIN, returnAt: T0 + 20 * MIN, ...over }, T0, NO_WORLD);
  if (!r.ok) throw new Error(r.reason);
  return r.state;
};
/** How far along the way out (or back) a march is, as the map draws it. */
const along = (m: MarchState, now: number): number => {
  const [from, to] = legOf(m, now) === "out" ? [m.departAt, m.arriveAt] : [m.returnAt, leavesAt(m)];
  return (now - from) / (to - from);
};

test("march places grow with the command post, to four", () => {
  expect([1, 3, 4, 6, 7, 10].map(marchPlaces)).toEqual([2, 2, 3, 3, 4, 4]);
  expect(marchPlaces(0)).toBe(1);
  expect(MARCH_PLACES_FROM_HQ).toHaveLength(4);
});

test("the tents and the soldiers who build take a place like every march", () => {
  let s = base(1);
  const crew = sendCrew(s, men(40), { id: "c", building: "academy", site: { x: 12, y: 10 }, from: { x: 10, y: 10 }, now: T0, world: NO_WORLD });
  if (!crew.ok) throw new Error(crew.reason);
  s = out(crew.state);
  expect(marchesOut(s)).toBe(2);
  expect(sendCrew(s, men(1), { id: "d", building: "academy", site: { x: 12, y: 10 }, from: { x: 10, y: 10 }, now: T0, world: NO_WORLD })).toMatchObject({ ok: false, reason: "too_many_marches" });
  const tents = startExpedition(base(5), { x: 30, y: 10 }, men(60), T0, NO_WORLD, { x: 10, y: 10 }, "w");
  if (!tents.ok) throw new Error(tents.reason);
  expect(marchesOut(tents.state)).toBe(1);
  expect(tents.state.expedition, "they walk at a march's pace").toMatchObject({ sentAt: T0, arriveAt: T0 + Math.ceil((20 / 22) * MIN), march: "w" });
  const full = { ...tents.state, marches: [1, 2].map((i) => ({ ...out(base()).marches[0]!, id: `m${i}` })) };
  expect(startExpedition({ ...full, expedition: undefined, marches: [...full.marches, { ...full.marches[0]!, id: "m3" }] } as BaseState, { x: 30, y: 10 }, men(60), T0, NO_WORLD)).toMatchObject({ reason: "too_many_marches" });
  const back = recallExpedition(tents.state, tents.state.expedition!.arriveAt + MIN, NO_WORLD);
  expect(back.ok && back.state.expedition!.homeAt! - back.state.expedition!.sentAt).toBe(tents.state.expedition!.arriveAt - T0);
});

test("soldiers who built go home when it is done, and are home after the way back", () => {
  const sent = sendCrew(base(), men(40), { id: "c", building: "academy", site: { x: 32, y: 10 }, from: { x: 10, y: 10 }, now: T0, world: NO_WORLD });
  if (!sent.ok) throw new Error(sent.reason);
  expect(sent.state.troops.infantry).toBe(460);
  expect(advance(sent.state, T0 + 30 * 24 * 60 * MIN, NO_WORLD).marches, "they stay as long as it takes").toHaveLength(1);
  const done = crewLeaves(sent.state, "c", T0 + 9 * MIN);
  expect(done.marches[0]).toMatchObject({ leaveSiteAt: T0 + 9 * MIN, returnAt: T0 + 10 * MIN });
  expect(crewLeaves(done, "c", T0 + 99 * MIN)).toBe(done);
  expect(advance(done, T0 + 10 * MIN, NO_WORLD)).toMatchObject({ marches: [], troops: { infantry: 500 } });
});

test("hurry: half of the way ahead, one item, and nobody jumps on the map", () => {
  const s = out(base());
  const now = T0 + 4 * MIN;
  const r = hastenMarch(s, "m", now, NO_WORLD);
  if (!r.ok || r.march === null) throw new Error("refused");
  expect(r.march).toMatchObject({ arriveAt: now + 3 * MIN, returnAt: T0 + 17 * MIN });
  expect(along(r.march, now)).toBeCloseTo(along(s.marches[0]!, now));
  expect(itemCount(r.state, "march_half")).toBe(2);
  const home = hastenMarch({ ...s, marches: [{ ...s.marches[0]!, outcome: { result: "victory", survivors: men(90), wounded: men(0), lost: men(10), loot: s.resources } }] }, "m", T0 + 12 * MIN, NO_WORLD);
  if (!home.ok || home.march === null) throw new Error("refused");
  expect(home.march).toMatchObject({ arriveAt: T0 + 10 * MIN, returnAt: T0 + 16 * MIN });
  expect(along(home.march, T0 + 12 * MIN)).toBeCloseTo(0.8);
});

test("hurry: what stays at its goal stays as long as before", () => {
  const s = out(base(), { siteId: "farm:1", returnAt: T0 + 80 * MIN });
  const r = hastenMarch(s, "m", T0, NO_WORLD);
  if (!r.ok || r.march === null) throw new Error("refused");
  expect(r.march).toMatchObject({ arriveAt: T0 + 5 * MIN, leaveSiteAt: T0 + 65 * MIN, returnAt: T0 + 75 * MIN });
});

test("hurry: refusals", () => {
  const s = out(base());
  const no = (state: BaseState, id: string, at: number) => hastenMarch(state, id, at, NO_WORLD);
  expect(no(s, "x", T0)).toMatchObject({ reason: "no_such_march" });
  expect(no(s, TENTS, T0)).toMatchObject({ reason: "no_such_march" });
  expect(no({ ...s, items: {} }, "m", T0)).toMatchObject({ reason: "too_few_items" });
  expect(no(out(base(), { rallyId: "r" }), "m", T0)).toMatchObject({ reason: "march_fixed" });
  expect(no(out(base(), { siteId: "farm:1", returnAt: T0 + 80 * MIN }), "m", T0 + 20 * MIN)).toMatchObject({ reason: "not_moving" });
  const last = hastenMarch({ ...s, items: { march_half: 1, any_5: 2 } }, "m", T0, NO_WORLD);
  expect(last.ok && last.state.items).toEqual({ any_5: 2 });
});

test("hurry: the tents' way out and home", () => {
  const tents = startExpedition(base(), { x: 32, y: 10 }, men(60), T0, NO_WORLD, { x: 10, y: 10 });
  if (!tents.ok) throw new Error(tents.reason);
  const r = hastenMarch(tents.state, TENTS, T0 + MIN / 2, NO_WORLD);
  expect(r.ok && r.state.expedition).toMatchObject({ sentAt: T0 + MIN / 4, arriveAt: T0 + 0.75 * MIN });
  expect(hastenMarch(tents.state, TENTS, T0 + 5 * MIN, NO_WORLD)).toMatchObject({ reason: "not_moving" });
});

test("turn back: home after as long as they walked, whole, from where they are", () => {
  const s = out(base());
  const now = T0 + 4 * MIN;
  const r = turnMarch(s, "m", now, NO_WORLD);
  if (!r.ok) throw new Error(r.reason);
  expect(r.march).toMatchObject({ returnAt: T0 + 8 * MIN, turned: true, outcome: { result: "target_gone" } });
  expect(along(r.march, now)).toBeCloseTo(0.4);
  expect(advance(r.state, T0 + 8 * MIN, NO_WORLD)).toMatchObject({ marches: [], troops: { infantry: 500 } });
  expect(turnMarch(r.state, "m", now + 1, NO_WORLD)).toMatchObject({ reason: "already_leaving" });
  expect(turnMarch(s, "m", T0 + 11 * MIN, NO_WORLD)).toMatchObject({ reason: "already_leaving" });
  expect(turnMarch(out(base(), { rallyId: "r" }), "m", now, NO_WORLD)).toMatchObject({ reason: "march_fixed" });
});
