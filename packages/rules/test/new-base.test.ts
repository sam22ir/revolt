import { describe, expect, test } from "vitest";
import { BUILDING_IDS, createBaseState, createNewBaseState, DEVELOPED_LEVELS, DEVELOPED_RESOURCES, DEVELOPED_TROOPS, NEW_BASE_LEVELS, NEW_BASE_RESOURCES, NEW_BASE_TROOPS, NO_WORLD, startUpgrade, ZERO_RESOURCES, ZERO_TROOPS } from "../src/index.ts";
import { T0 } from "./helpers.ts";

describe("the new-base start (GDD 4.11)", () => {
  test("every building is a plot at level 0, the stores are empty, there are no troops", () => {
    const b = createNewBaseState(T0);
    for (const id of BUILDING_IDS) expect(b.levels[id]).toBe(0);
    expect(b.resources).toEqual(ZERO_RESOURCES);
    expect(b.troops).toEqual(ZERO_TROOPS);
    expect(b.queue).toBeNull();
    expect(NEW_BASE_LEVELS.hq).toBe(0);
    expect(NEW_BASE_RESOURCES).toEqual(ZERO_RESOURCES);
    expect(NEW_BASE_TROOPS).toEqual(ZERO_TROOPS);
  });

  test("the developed start is still there, unchanged, for tests and imports", () => {
    const b = createBaseState(T0);
    expect(b.levels).toEqual(DEVELOPED_LEVELS);
    expect(b.resources).toEqual(DEVELOPED_RESOURCES);
    expect(b.troops).toEqual(DEVELOPED_TROOPS);
    expect(DEVELOPED_LEVELS.hq).toBe(1);
  });

  test("a new base can only start its HQ first, with the HQ's first-build cost", () => {
    const b = createNewBaseState(T0);
    const poor = startUpgrade(b, "farm", T0, NO_WORLD);
    expect(poor).toMatchObject({ ok: false, reason: "hq_gate" });
    const hq = startUpgrade({ ...b, resources: { food: 0, materiel: 50, funds: 50, support: 0, water: 0, fuel: 0 } }, "hq", T0, NO_WORLD);
    expect(hq.ok).toBe(true);
  });
});
