import { expect, test } from "vitest";
import { marchFuelCost, NO_WORLD, planMarch, startMarch, TROOP_IDS, TROOPS, ZERO_TROOPS, type MarchState, type Troops } from "../src/index.ts";
import { base, T0 } from "./helpers.ts";

const FROM = { x: 10, y: 10 };
const TO = { x: 16, y: 18 };
const march = (troops: Troops): Omit<MarchState, "outcome"> => ({ id: "m1", target: { npcId: "n1", level: 1, ...TO }, from: FROM, troops, ...planMarch(FROM, TO, troops, T0) });
const withFuel = (fuel: number, troops: Troops) => base({ troops, resources: { food: 0, materiel: 0, funds: 0, support: 0, water: 0, fuel } });

test("troops on foot burn no fuel", () => {
  expect(marchFuelCost({ ...ZERO_TROOPS, infantry: 50, sniper: 20 })).toBe(0);
  expect(marchFuelCost(ZERO_TROOPS)).toBe(0);
});

test("vehicles burn their rate each", () => {
  expect(marchFuelCost({ ...ZERO_TROOPS, tank: 3, truck: 4 })).toBe(3 * TROOPS.tank.fuelPerMarch + 4 * TROOPS.truck.fuelPerMarch);
});

test("a march with vehicles is refused without the fuel and spends it when it leaves", () => {
  const troops = { ...ZERO_TROOPS, infantry: 5, tank: 3 };
  const cost = marchFuelCost(troops);
  expect(cost).toBeGreaterThan(0);
  expect(startMarch(withFuel(cost - 1, troops), march(troops), T0, NO_WORLD)).toMatchObject({ ok: false, reason: "not_enough_fuel" });
  const r = startMarch(withFuel(cost + 7, troops), march(troops), T0, NO_WORLD);
  expect(r.ok).toBe(true);
  expect(r.state.resources.fuel).toBe(7);
});

test("infantry march without any fuel", () => {
  const troops = { ...ZERO_TROOPS, infantry: 5 };
  const r = startMarch(withFuel(0, troops), march(troops), T0, NO_WORLD);
  expect(r.ok).toBe(true);
});

test("balance: a march costs a small part of what a vehicle costs to build", () => {
  for (const id of TROOP_IDS) {
    const def = TROOPS[id];
    expect(def.fuelPerMarch).toBeGreaterThanOrEqual(0);
    if (def.fuelPerMarch > 0) expect(def.fuelPerMarch * 5).toBeLessThanOrEqual(def.cost.fuel);
    else expect(["infantry", "scout", "saboteur", "sniper"]).toContain(id);
  }
});
