import { expect, test } from "vitest";
import { accrue, INTERNAL_TRUCK_BONUS, INTERNAL_TRUCK_CAP, internalTruckBonus, NO_WORLD, productionFor, ZERO_TROOPS } from "../src/index.ts";
import { base, HOUR, T0 } from "./helpers.ts";

const withTrucks = (truck: number) => base({ troops: { ...ZERO_TROOPS, truck } });

test("trucks at home raise output by their share each, up to the cap", () => {
  expect(internalTruckBonus(0)).toBe(0);
  expect(internalTruckBonus(3)).toBeCloseTo(3 * INTERNAL_TRUCK_BONUS, 12);
  expect(internalTruckBonus(INTERNAL_TRUCK_CAP)).toBeCloseTo(INTERNAL_TRUCK_CAP * INTERNAL_TRUCK_BONUS, 12);
  expect(internalTruckBonus(INTERNAL_TRUCK_CAP + 50)).toBe(internalTruckBonus(INTERNAL_TRUCK_CAP));
  expect(internalTruckBonus(-4)).toBe(0);
});

test("the bonus is small: the cap adds at most a fifth", () => {
  expect(INTERNAL_TRUCK_BONUS * INTERNAL_TRUCK_CAP).toBeLessThanOrEqual(0.2);
});

test("production rises with the trucks at home, but not popular support", () => {
  const none = productionFor(withTrucks(0), 1);
  const five = productionFor(withTrucks(5), 1);
  expect(five.food).toBeCloseTo(none.food * (1 + 5 * INTERNAL_TRUCK_BONUS), 9);
  expect(five.materiel).toBeCloseTo(none.materiel * (1 + 5 * INTERNAL_TRUCK_BONUS), 9);
  expect(five.support).toBe(none.support);
});

test("accrual over an hour pays the raised rate; time going backwards pays nothing", () => {
  const s = { ...withTrucks(10), resources: { food: 0, materiel: 0, funds: 0, support: 0, water: 0, fuel: 0 }, lastUpdated: T0 };
  const plain = accrue({ ...s, troops: ZERO_TROOPS }, T0 + HOUR, NO_WORLD);
  const hauled = accrue(s, T0 + HOUR, NO_WORLD);
  expect(hauled.resources.food).toBeCloseTo(plain.resources.food * 1.2, 6);
  expect(accrue(s, T0 - HOUR, NO_WORLD)).toBe(s);
});
