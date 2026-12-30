import { expect, test } from "vitest";
import {
  advance,
  createBaseState,
  EXPEDITION_MIN_HQ,
  expeditionCost,
  expeditionRoom,
  expeditionStands,
  isBaseState,
  NO_WORLD,
  playerPower,
  recallExpedition,
  EXPEDITION_TRIP_MS,
  settleMarch,
  startExpedition,
  startMarch,
  ZERO_RESOURCES,
  ZERO_TROOPS,
  type BaseState,
  type Troops,
} from "../src/index.ts";

const T0 = 1_750_000_000_000;
const foot = (infantry: number): Troops => ({ ...ZERO_TROOPS, infantry });
const camp = (over: Partial<BaseState> = {}): BaseState => {
  const s = createBaseState(T0);
  return { ...s, levels: { ...s.levels, hq: EXPEDITION_MIN_HQ, infirmary: 5 }, troops: foot(200), resources: { ...s.resources, food: 2000, funds: 2000 }, ...over };
};
const AT = { x: 10, y: 12 };
const sent = (s = camp()): BaseState => {
  const r = startExpedition(s, AT, foot(100), T0, NO_WORLD);
  if (!r.ok) throw new Error(r.reason);
  return r.state;
};
const march = (now: number) => ({ id: "m1", target: { npcId: "n1", level: 1, x: 12, y: 12 }, from: AT, troops: foot(40), departAt: now, arriveAt: now + 1000, returnAt: now + 2000, expedition: true as const });

test("they leave with the price paid; the tents stand once they are there", () => {
  const s = sent();
  expect(s.troops.infantry).toBe(100);
  expect(s.resources.food).toBeCloseTo(2000 - expeditionCost(EXPEDITION_MIN_HQ).food);
  expect(expeditionStands(s.expedition, T0 + EXPEDITION_TRIP_MS - 1)).toBe(false);
  expect(expeditionStands(s.expedition, T0 + EXPEDITION_TRIP_MS)).toBe(true);
  expect(isBaseState(JSON.parse(JSON.stringify(s)))).toBe(true);
  expect(playerPower(s), "nobody is lost on the way").toBe(playerPower(camp()));
});

test("each refusal has its reason", () => {
  const why = (s: BaseState, t: Troops) => {
    const r = startExpedition(s, AT, t, T0, NO_WORLD);
    return r.ok ? null : r.reason;
  };
  expect(why(camp({ levels: { ...camp().levels, hq: EXPEDITION_MIN_HQ - 1 } }), foot(10))).toBe("expedition_hq");
  expect(why(camp(), foot(0))).toBe("no_troops");
  expect(why(camp(), foot(201))).toBe("not_enough_troops");
  expect(why(camp({ troops: foot(999) }), foot(expeditionRoom(EXPEDITION_MIN_HQ) + 1))).toBe("too_many_fighters");
  expect(why(camp({ resources: ZERO_RESOURCES }), foot(10))).toBe("insufficient");
  expect(why(sent(), foot(10))).toBe("expedition_out");
});

test("fighters march from the tents and come back to them; wounded and spoils go to the camp", () => {
  const early = startMarch(sent(), march(T0 + 1), T0 + 1, NO_WORLD);
  expect(early).toMatchObject({ ok: false, reason: "no_expedition" });
  const now = T0 + EXPEDITION_TRIP_MS;
  const out = startMarch(sent(), march(now), now, NO_WORLD);
  if (!out.ok) throw new Error(out.reason);
  expect([out.state.troops.infantry, out.state.expedition?.troops.infantry]).toEqual([100, 60]);
  expect(recallExpedition(out.state, now, NO_WORLD)).toMatchObject({ ok: false, reason: "marches_out" });
  const fought = settleMarch(out.state, "m1", { result: "victory", survivors: foot(30), wounded: foot(6), lost: foot(4), loot: ZERO_RESOURCES }).state;
  const back = advance(fought, now + 2000, NO_WORLD);
  expect([back.troops.infantry, back.expedition?.troops.infantry, back.wounded.infantry]).toEqual([100, 90, 6]);
});

test("called home, they walk back once, however late the camp is looked at", () => {
  const now = T0 + EXPEDITION_TRIP_MS;
  expect(recallExpedition(camp(), now, NO_WORLD)).toMatchObject({ ok: false, reason: "no_expedition" });
  expect(recallExpedition(sent(), now - 1, NO_WORLD)).toMatchObject({ ok: false, reason: "on_the_way" });
  const r = recallExpedition(sent(), now, NO_WORLD);
  if (!r.ok) throw new Error(r.reason);
  expect(recallExpedition(r.state, now + 5, NO_WORLD)).toMatchObject({ ok: false, reason: "on_the_way" });
  expect(advance(r.state, now + EXPEDITION_TRIP_MS - 1, NO_WORLD).expedition).toBeDefined();
  expect(advance(r.state, now - 60_000, NO_WORLD).expedition, "time going backwards").toBeDefined();
  const home = advance(r.state, now + 400 * 24 * 3_600_000, NO_WORLD);
  expect([home.expedition, home.troops.infantry]).toEqual([undefined, 200]);
  expect(advance(home, now + 401 * 24 * 3_600_000, NO_WORLD).troops.infantry).toBe(200);
});
