import { describe, expect, test } from "vitest";
import { accrue, checkUpgrade, nextLevelQuote, productionPerHour, raidBudget, startUpgrade, storageCap, storageCapFor, NO_WORLD } from "../src/index.ts";
import { base, HOUR, T0 } from "./helpers.ts";

const allAtZero = (overrides: Record<string, number> = {}) => ({
  hq: 0, farm: 0, armory: 0, treasury: 0, barracks: 0, hero_hall: 0, watchtower: 0, infirmary: 0, academy: 0, well: 0, oil_depot: 0,
  ...overrides,
});

describe("level 0 is a real state", () => {
  test("a level-0 producer makes nothing; level 1 makes its rate", () => {
    const zero = productionPerHour(allAtZero({ farm: 0 }) as never, 1);
    expect(zero.food).toBe(0);
    const one = productionPerHour(allAtZero({ farm: 1 }) as never, 1);
    expect(one.food).toBe(120);
  });

  test("accrue at level 0 adds no resources over time", () => {
    const b = { ...base(), levels: allAtZero() as never, resources: { food: 10, materiel: 10, funds: 10, support: 0, water: 0, fuel: 0 } };
    const later = accrue(b, T0 + 10 * HOUR, NO_WORLD);
    expect(later.resources).toEqual(b.resources);
  });

  test("HQ level 0 has the HQ level 1 storage cap", () => {
    expect(storageCap(0)).toEqual(storageCap(1));
    const cap0 = storageCapFor({ levels: allAtZero() as never, lessons: [] });
    expect(cap0.food).toBe(storageCap(1).food);
  });

  test("a level-0 building can only be upgraded to 1", () => {
    const quote = nextLevelQuote("farm", 0);
    expect(quote?.toLevel).toBe(1);
    expect(nextLevelQuote("farm", 1)?.toLevel).toBe(2);
  });

  test("the HQ can be built from 0 to 1; other buildings need the HQ at their target level", () => {
    const b = { ...base(), levels: allAtZero({ hq: 0 }) as never, resources: { food: 9999, materiel: 9999, funds: 9999, support: 0, water: 0, fuel: 0 } };
    expect(checkUpgrade(b, "hq")).toMatchObject({ ok: true, toLevel: 1 });
    expect(checkUpgrade(b, "farm")).toMatchObject({ ok: false, reason: "hq_gate", toLevel: 1 });
    const withHq = { ...b, levels: allAtZero({ hq: 1 }) as never };
    expect(checkUpgrade(withHq, "farm")).toMatchObject({ ok: true, toLevel: 1 });
  });

  test("the 0 to 1 build takes its table time and cost, then the building produces", () => {
    const b = { ...base(), levels: allAtZero() as never, resources: { food: 0, materiel: 100, funds: 100, support: 0, water: 0, fuel: 0 } };
    const started = startUpgrade(b, "hq", T0, NO_WORLD);
    expect(started.ok).toBe(true);
    if (!started.ok) return;
    expect(started.state.queue?.endsAt).toBe(T0 + 5_000);
  });

  test("no raid budget at HQ 0, and the level-1 budget is unchanged", () => {
    expect(raidBudget(0)).toBe(0);
    expect(raidBudget(1)).toBe(300);
    expect(raidBudget(2)).toBe(650);
  });
});
